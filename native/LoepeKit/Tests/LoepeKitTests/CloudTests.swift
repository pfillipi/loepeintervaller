import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import LoepeKit

private extension NSLock {
    func locked<T>(_ body: () -> T) -> T {
        lock()
        defer { unlock() }
        return body()
    }
}

private final class Server: @unchecked Sendable {
    private let lock = NSLock()
    private var log: [URLRequest] = []
    private var saved: [CloudSession?] = []
    var reply: (URLRequest) -> (String, Int) = { _ in ("[]", 200) }

    var requests: [URLRequest] { lock.locked { log } }
    var sessions: [CloudSession?] { lock.locked { saved } }

    func client(_ session: CloudSession?) -> CloudClient {
        CloudClient(url: URL(string: "https://sone.example")!, key: "public", session: session) { request in
            self.lock.locked { self.log.append(request) }
            try await Task.sleep(nanoseconds: 5_000_000)
            let (text, status) = self.reply(request)
            return (Data(text.utf8), status)
        } onSession: { new in self.lock.locked { self.saved.append(new) } }
    }
}

private let user = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
private func session(expiresIn: Double) -> CloudSession {
    CloudSession(accessToken: "old", refreshToken: "r1", expiresAt: Date().addingTimeInterval(expiresIn), userID: user, email: "a@b.no")
}
private let sessionReply = """
{"access_token":"new","refresh_token":"r2","expires_in":3600,"user":{"id":"\(user.uuidString.lowercased())","email":"a@b.no"}}
"""
private func makeRun(_ start: Double, heart: Bool = false) -> RunRecord {
    var metrics = RunMetrics()
    let t0 = Date(timeIntervalSince1970: start)
    if heart { metrics.addHeartRate(150, at: t0) }
    metrics.tick(now: t0)
    metrics.tick(now: t0.addingTimeInterval(10))
    return RunRecord(
        startedAt: t0, endedAt: t0.addingTimeInterval(10.7), completed: true,
        program: [Block(run: 10, rest: 0, reps: 1, workZone: .run, restZone: .walk)], metrics: metrics)
}

final class CloudClientTests: XCTestCase {
    func testSignsInWithACode() async throws {
        let server = Server()
        let client = server.client(nil)
        server.reply = { _ in ("{}", 200) }
        try await client.sendCode(to: "a@b.no", createAccount: false)
        let body = try JSONSerialization.jsonObject(with: server.requests[0].httpBody!) as! [String: Any]
        XCTAssertEqual(body["create_user"] as? Bool, false)
        XCTAssertNil(server.requests[0].value(forHTTPHeaderField: "Authorization"))
        server.reply = { _ in (sessionReply, 200) }
        let new = try await client.signIn(email: "a@b.no", code: "123456")
        XCTAssertEqual(new.userID, user)
        XCTAssertEqual(server.sessions, [new])
    }

    func testExplainsKnownErrors() async {
        let server = Server()
        for (reply, expected) in [
            (#"{"code":422,"error_code":"otp_disabled","msg":"x"}"#, CloudError.noAccount),
            (#"{"code":403,"error_code":"otp_expired","msg":"x"}"#, .wrongCode),
        ] {
            server.reply = { _ in (reply, 422) }
            do {
                try await server.client(nil).sendCode(to: "a@b.no", createAccount: false)
                XCTFail("Skulle feilet")
            } catch { XCTAssertEqual(error as? CloudError, expected) }
        }
    }

    func testSimultaneousCallsRefreshOnce() async throws {
        let server = Server()
        server.reply = { $0.url!.path.hasSuffix("token") ? (sessionReply, 200) : ("[]", 200) }
        let client = server.client(session(expiresIn: 0))
        async let a = client.runs()
        async let b = client.profile()
        _ = try await (a, b)
        XCTAssertEqual(server.requests.filter { $0.url!.path.hasSuffix("token") }.count, 1)
        XCTAssertEqual(Set(server.requests.compactMap { $0.value(forHTTPHeaderField: "Authorization") }), ["Bearer new"])
    }

    func testRejectedRefreshSignsOutButNetworkFailureDoesNot() async {
        let server = Server()
        server.reply = { _ in ("", 503) }
        let client = server.client(session(expiresIn: 0))
        _ = try? await client.runs()
        XCTAssertTrue(server.sessions.isEmpty)
        server.reply = { _ in (#"{"error_code":"refresh_token_not_found"}"#, 400) }
        do { _ = try await client.runs(); XCTFail("Skulle feilet") } catch { XCTAssertEqual(error as? CloudError, .signedOut) }
        XCTAssertEqual(server.sessions, [nil])
    }

    func testUploadSendsEveryFieldAndReadsPostgresDates() async throws {
        let server = Server()
        let client = server.client(session(expiresIn: 3600))
        let runs = [makeRun(1_000, heart: true), makeRun(2_000)]
        try await client.upload(runs)
        let rows = try JSONSerialization.jsonObject(with: server.requests[0].httpBody!) as! [[String: Any]]
        XCTAssertEqual(Set(rows[0].keys), Set(rows[1].keys))
        XCTAssertTrue(rows[1]["average_heart_rate"] is NSNull)
        let text = String(data: server.requests[0].httpBody!, encoding: .utf8)!
            .replacingOccurrences(of: #"(\d\d:\d\d:\d\d)Z"#, with: "$1.12+00:00", options: .regularExpression)
        server.reply = { _ in (text, 200) }
        let back = try await client.runs()
        XCTAssertEqual(back, runs)
        try await client.save(CloudProfile(heartConsentAt: nil))
        let profile = try JSONSerialization.jsonObject(with: server.requests.last!.httpBody!) as! [String: Any]
        XCTAssertTrue(profile["heart_consent_at"] is NSNull)
    }
}

final class RunHistoryTests: XCTestCase {
    private let other = UUID()

    func testRunsWithoutAccountFollowTheUserIn() {
        var history = RunHistory()
        let first = makeRun(1_000)
        history.add(first, owner: nil)
        XCTAssertTrue(history.toUpload(for: user).isEmpty)
        history.claim(for: user)
        XCTAssertEqual(history.toUpload(for: user), [first])
        history.didUpload([first.id])
        XCTAssertTrue(history.toUpload(for: user).isEmpty)
    }

    func testAccountsOnTheSamePhoneAreKeptApart() {
        var history = RunHistory()
        history.add(makeRun(1_000), owner: user)
        XCTAssertTrue(history.runs(for: other).isEmpty)
        XCTAssertTrue(history.runs(for: nil).isEmpty)
        history.claim(for: other)
        XCTAssertTrue(history.toUpload(for: other).isEmpty)
        // Ikke synkronisert ennå, så turen må overleve utlogging.
        history.signOut(user)
        XCTAssertEqual(history.runs(for: user).count, 1)
    }

    func testMerge() {
        var history = RunHistory()
        let kept = makeRun(1_000, heart: true), gone = makeRun(2_000), waiting = makeRun(3_000), removed = makeRun(4_000), new = makeRun(5_000)
        for item in [kept, gone, waiting, removed] { history.add(item, owner: user) }
        history.didUpload([kept.id, gone.id, removed.id])
        history.delete(removed.id)
        XCTAssertEqual(history.toDelete(for: user), [removed.id])
        history.merge([kept.withoutHeartData, removed, new], for: user)
        XCTAssertEqual(history.runs(for: user), [new, waiting, kept])
        history.didDelete([removed.id])
        XCTAssertTrue(history.toDelete(for: user).isEmpty)
    }

    func testDeletedAccountLeavesRunsOnThePhone() {
        var history = RunHistory()
        history.add(makeRun(1_000), owner: user)
        history.accountDeleted(user)
        XCTAssertEqual(history.runs(for: nil).count, 1)
    }
}
