import Foundation
import LoepeKit
import Observation

/// Løpeturene på telefonen, og kontoen de kan synkroniseres med.
@MainActor
@Observable
final class AccountController {
    enum Status: Equatable {
        case signedOut
        /// Logget inn, men har ikke sagt ja til lagring ennå.
        case needsConsent
        case signedIn
    }

    private(set) var status = Status.signedOut
    private(set) var email = ""
    /// E-posten vi venter på en kode for.
    private(set) var pendingEmail: String?
    private(set) var storesHeartRate = false
    private(set) var isBusy = false
    private(set) var error: Error?
    private var history: RunHistory { didSet { save() } }
    private var userID: UUID?

    @ObservationIgnored private var client: CloudClient?
    @ObservationIgnored private var syncing: Task<Void, Never>?
    @ObservationIgnored private var needsAnotherSync = false
    @ObservationIgnored private var isDeletingAccount = false

    private static let consentKey = "sone.consent.v1"
    private static let file = URL.applicationSupportDirectory.appending(path: "runs.json")

    init() {
        if let data = try? Data(contentsOf: Self.file), let saved = try? JSONDecoder().decode(RunHistory.self, from: data) {
            history = saved
        } else {
            history = RunHistory()
            // Kan filen ikke leses, tas den vare på i stedet for å bli skrevet over.
            let copy = URL.applicationSupportDirectory.appending(path: "runs-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: Self.file, to: copy)
        }
        guard SupabaseConfig.isReady, let url = URL(string: SupabaseConfig.url) else { return }
        let session = SessionKeychain.load()
        client = CloudClient(url: url, key: SupabaseConfig.publishableKey, session: session) { [weak self] new in
            SessionKeychain.save(new)
            if new == nil { Task { @MainActor in self?.sessionExpired() } }
        }
        if let session {
            userID = session.userID
            email = session.email
            // Uten nett ved oppstart vet vi fortsatt at brukeren har samtykket.
            status = UserDefaults.standard.bool(forKey: Self.consentKey) ? .signedIn : .needsConsent
        }
    }

    var isAvailable: Bool { client != nil }
    var runs: [RunRecord] { history.runs(for: userID) }
    var waitingCount: Int { userID.map { history.toUpload(for: $0).count + history.toDelete(for: $0).count } ?? 0 }

    // MARK: Løpeturer

    func add(_ run: RunRecord) {
        // Før samtykket hører turen bare til telefonen.
        history.add(run, owner: status == .signedIn ? userID : nil)
        sync()
    }

    func delete(_ ids: [UUID]) {
        for id in ids { history.delete(id) }
        sync()
    }

    // MARK: Innlogging

    func sendCode(to address: String, createAccount: Bool) async {
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        await perform { client in
            try await client.sendCode(to: address, createAccount: createAccount)
            self.pendingEmail = address
        }
    }

    func confirm(code: String) async {
        guard let pendingEmail else { return }
        await perform { client in
            let session = try await client.signIn(email: pendingEmail, code: code.filter(\.isNumber))
            self.pendingEmail = nil
            self.userID = session.userID
            self.email = session.email
            self.status = .needsConsent
            // Har kontoen samtykket før, for eksempel på en annen telefon, spør vi ikke igjen.
            if let profile = try await client.profile() { self.accepted(profile) }
        }
    }

    func cancelCode() {
        pendingEmail = nil
        error = nil
    }

    func acceptConsent(heartRate: Bool) async {
        await perform { client in
            let profile = CloudProfile(heartConsentAt: heartRate ? Date() : nil)
            try await client.save(profile)
            self.accepted(profile)
        }
    }

    func setStoresHeartRate(_ on: Bool) async {
        await perform { client in
            // En synkronisering som er i gang, kan ellers sende puls etter at samtykket er trukket.
            await self.syncing?.value
            try await client.save(CloudProfile(heartConsentAt: on ? Date() : nil))
            self.storesHeartRate = on
            if on, let userID = self.userID { self.history.uploadAgain(for: userID) }
        }
        sync()
    }

    func signOut() async {
        await syncing?.value
        await client?.signOut()
        sessionEnded()
    }

    func deleteAccount() async {
        await perform { client in
            await self.syncing?.value
            let user = self.userID
            self.isDeletingAccount = true
            defer { self.isDeletingAccount = false }
            try await client.deleteAccount()
            if let user { self.history.accountDeleted(user) }
            self.sessionEnded()
        }
    }

    func clearError() { error = nil }

    private func accepted(_ profile: CloudProfile) {
        guard let userID else { return }
        storesHeartRate = profile.heartConsentAt != nil
        UserDefaults.standard.set(true, forKey: Self.consentKey)
        status = .signedIn
        history.claim(for: userID)
        sync()
    }

    private func sessionExpired() {
        // Når kontoen slettes, må turene bli lokale først. Ellers ryddes de bort.
        if !isDeletingAccount { sessionEnded() }
    }

    private func sessionEnded() {
        guard let user = userID else { return }
        history.signOut(user)
        userID = nil
        email = ""
        storesHeartRate = false
        status = .signedOut
        UserDefaults.standard.removeObject(forKey: Self.consentKey)
    }

    private func perform(_ work: @escaping (CloudClient) async throws -> Void) async {
        guard let client, !isBusy else { return }
        isBusy = true
        error = nil
        do { try await work(client) } catch { self.error = error }
        isBusy = false
    }

    // MARK: Synkronisering

    func sync() {
        guard let client, let user = userID, status != .signedOut else { return }
        if syncing != nil {
            needsAnotherSync = true
            return
        }
        syncing = Task {
            do { try await run(client, for: user) } catch { print("Synkronisering feilet: \(error)") }
            syncing = nil
            if needsAnotherSync {
                needsAnotherSync = false
                sync()
            }
        }
    }

    private func run(_ client: CloudClient, for user: UUID) async throws {
        guard let profile = try await client.profile() else {
            if userID == user { status = .needsConsent }
            return
        }
        guard userID == user else { return }
        storesHeartRate = profile.heartConsentAt != nil
        if status == .needsConsent { accepted(profile) }

        let deleted = history.toDelete(for: user)
        for ids in deleted.chunks(of: 100) {
            try await client.delete(ids)
            history.didDelete(ids)
        }
        for runs in history.toUpload(for: user).chunks(of: 100) {
            // Databasen fjerner også puls uten samtykke. Den skal ikke sendes i det hele tatt.
            try await client.upload(storesHeartRate ? runs : runs.map(\.withoutHeartData))
            history.didUpload(runs.map(\.id))
        }
        let remote = try await client.runs()
        if userID == user { history.merge(remote, for: user) }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            // Kan skrives med låst skjerm, men ikke leses før telefonen er låst opp etter omstart.
            try JSONEncoder().encode(history).write(
                to: Self.file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            print("Kunne ikke lagre løpeturene: \(error)")
        }
    }
}

private extension Array {
    func chunks(of size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
