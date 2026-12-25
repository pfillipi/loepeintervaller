import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum CloudError: Error, Equatable {
    case signedOut
    case noAccount
    case wrongCode
    case tooManyAttempts
    case server(status: Int, message: String)
}

public struct CloudSession: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
    public var userID: UUID
    public var email: String
}

/// Samtykkene brukeren har gitt.
public struct CloudProfile: Codable, Equatable, Sendable {
    public var heartConsentAt: Date?

    enum CodingKeys: String, CodingKey { case heartConsentAt = "heart_consent_at" }

    public init(heartConsentAt: Date?) { self.heartConsentAt = heartConsentAt }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(heartConsentAt, forKey: .heartConsentAt)
    }
}

/// De få kallene Sone trenger mot Supabase: innlogging med kode på e-post, og løpeturene.
public actor CloudClient {
    public typealias Send = @Sendable (URLRequest) async throws -> (Data, Int)

    private let url: URL
    private let key: String
    private let send: Send
    private let onSession: @Sendable (CloudSession?) -> Void
    private var session: CloudSession?
    private var refreshing: Task<CloudSession, Error>?
    static let pageSize = 500

    /// `onSession` lagrer innloggingen, og får `nil` når den ikke gjelder lenger.
    public init(
        url: URL, key: String, session: CloudSession?, send: @escaping Send = CloudClient.network,
        onSession: @escaping @Sendable (CloudSession?) -> Void
    ) {
        self.url = url
        self.key = key
        self.session = session
        self.send = send
        self.onSession = onSession
    }

    public static let network: Send = { request in
        try await withCheckedThrowingContinuation { continuation in
            URLSession.shared.dataTask(with: request) { data, response, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: (data ?? Data(), (response as? HTTPURLResponse)?.statusCode ?? 0))
                }
            }.resume()
        }
    }

    // MARK: Innlogging

    public func sendCode(to email: String, createAccount: Bool) async throws {
        struct Body: Encodable { let email: String; let create_user: Bool }
        try await call("POST", "auth/v1/otp", body: Body(email: email, create_user: createAccount))
    }

    public func signIn(email: String, code: String) async throws -> CloudSession {
        struct Body: Encodable { let type = "email"; let email: String; let token: String }
        let data = try await call("POST", "auth/v1/verify", body: Body(email: email, token: code))
        let session = try Self.session(from: data)
        store(session)
        return session
    }

    /// Logger ut denne telefonen, også uten nett.
    public func signOut() async {
        let token = session?.accessToken
        store(nil)
        if let token { _ = try? await call("POST", "auth/v1/logout", query: [("scope", "local")], token: token) }
    }

    // MARK: Data

    /// `nil` betyr at brukeren ikke har samtykket til lagring ennå.
    public func profile() async throws -> CloudProfile? {
        let data = try await authorized("GET", "rest/v1/profiles", query: [("select", "heart_consent_at")])
        return try Self.decoder.decode([CloudProfile].self, from: data).first
    }

    public func save(_ profile: CloudProfile) async throws {
        try await authorized(
            "POST", "rest/v1/profiles", query: [("on_conflict", "user_id")], body: ProfileRow(profile, user: try userID()),
            prefer: "resolution=merge-duplicates,return=minimal")
    }

    public func upload(_ runs: [RunRecord]) async throws {
        try await authorized(
            "POST", "rest/v1/runs", query: [("on_conflict", "id")], body: runs,
            prefer: "resolution=merge-duplicates,return=minimal")
    }

    public func delete(_ ids: [UUID]) async throws {
        let list = ids.map { $0.uuidString.lowercased() }.joined(separator: ",")
        try await authorized("DELETE", "rest/v1/runs", query: [("id", "in.(\(list))")], prefer: "return=minimal")
    }

    public func runs() async throws -> [RunRecord] {
        var all: [RunRecord] = []
        while true {
            let data = try await authorized("GET", "rest/v1/runs", query: [
                ("select", "*"), ("order", "started_at.desc,id"),
                ("limit", String(Self.pageSize)), ("offset", String(all.count)),
            ])
            let page = try Self.decoder.decode([RunRecord].self, from: data)
            all += page
            if page.count < Self.pageSize { return all }
        }
    }

    public func deleteAccount() async throws {
        try await authorized("POST", "rest/v1/rpc/delete_account", body: [String: String]())
        store(nil)
    }

    // MARK: Intern

    private struct ProfileRow: Encodable {
        let user_id: UUID
        let heart_consent_at: Date?

        init(_ profile: CloudProfile, user: UUID) {
            user_id = user
            heart_consent_at = profile.heartConsentAt
        }

        func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: Keys.self)
            try values.encode(user_id, forKey: .user_id)
            try values.encode(heart_consent_at, forKey: .heart_consent_at)
        }

        enum Keys: String, CodingKey { case user_id, heart_consent_at }
    }

    private func userID() throws -> UUID {
        guard let session else { throw CloudError.signedOut }
        return session.userID
    }

    private func store(_ new: CloudSession?) {
        session = new
        onSession(new)
    }

    private func validToken() async throws -> String {
        guard let session else { throw CloudError.signedOut }
        if session.expiresAt.timeIntervalSinceNow > 60 { return session.accessToken }
        // Fornyelsen kan bare brukes én gang, så samtidige kall må dele den.
        if let refreshing { return try await refreshing.value.accessToken }
        let task = Task { try await refresh(session) }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value.accessToken
    }

    private func refresh(_ old: CloudSession) async throws -> CloudSession {
        struct Body: Encodable { let refresh_token: String }
        do {
            let data = try await call(
                "POST", "auth/v1/token", query: [("grant_type", "refresh_token")], body: Body(refresh_token: old.refreshToken))
            let new = try Self.session(from: data)
            // Brukeren kan ha logget ut mens vi ventet.
            guard session?.refreshToken == old.refreshToken else { throw CloudError.signedOut }
            store(new)
            return new
        } catch CloudError.server(let status, _) where (400..<404).contains(status) {
            if session?.refreshToken == old.refreshToken { store(nil) }
            throw CloudError.signedOut
        }
    }

    @discardableResult
    private func authorized(
        _ method: String, _ path: String, query: [(String, String)] = [],
        body: (any Encodable)? = nil, prefer: String? = nil
    ) async throws -> Data {
        try await call(method, path, query: query, body: body, prefer: prefer, token: try await validToken())
    }

    @discardableResult
    private func call(
        _ method: String, _ path: String, query: [(String, String)] = [],
        body: (any Encodable)? = nil, prefer: String? = nil, token: String? = nil
    ) async throws -> Data {
        var components = URLComponents(url: url.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        var request = URLRequest(url: components.url!, timeoutInterval: 30)
        request.httpMethod = method
        request.setValue(key, forHTTPHeaderField: "apikey")
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try Self.encoder.encode(body)
        }
        let (data, status) = try await send(request)
        guard (200..<300).contains(status) else { throw Self.error(from: data, status: status) }
        return data
    }

    private static func error(from data: Data, status: Int) -> CloudError {
        struct Reply: Decodable { let error_code: String?; let msg: String?; let message: String? }
        let reply = try? JSONDecoder().decode(Reply.self, from: data)
        switch reply?.error_code {
        case "otp_disabled", "user_not_found", "signup_disabled": return .noAccount
        case "otp_expired": return .wrongCode
        default: break
        }
        if status == 429 { return .tooManyAttempts }
        return .server(status: status, message: reply?.msg ?? reply?.message ?? "")
    }

    private static func session(from data: Data) throws -> CloudSession {
        struct User: Decodable { let id: UUID; let email: String? }
        struct Reply: Decodable { let access_token: String; let refresh_token: String; let expires_in: Double; let user: User }
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        return CloudSession(
            accessToken: reply.access_token, refreshToken: reply.refresh_token,
            expiresAt: Date().addingTimeInterval(reply.expires_in), userID: reply.user.id, email: reply.user.email ?? "")
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            // Postgres kan legge til desimaler på sekundene. Vi trenger dem ikke.
            let whole = text.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
            guard let date = ISO8601DateFormatter().date(from: whole) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Ugyldig dato: \(text)"))
            }
            return date
        }
        return decoder
    }()
}
