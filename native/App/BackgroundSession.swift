import HealthKit

/// Holder appen i gang når skjermen er låst, som en treningsøkt i iOS.
///
/// Lyd i bakgrunnen er ikke nok: iOS lar ikke en app som bare lever av lyd
/// oppdatere Live Activity. Krever iOS 26. Økten lagres ikke i Helse.
@MainActor
final class BackgroundSession: NSObject {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    /// Kalles hvis iOS avslutter økten.
    var onFailure: (() -> Void)?

    override init() {
        super.init()
        guard #available(iOS 26.0, *), isSupported else { return }
        // Avslutt en økt som ble hengende igjen hvis appen krasjet.
        store.recoverActiveWorkoutSession { session, _ in session?.end() }
    }

    var isDenied: Bool {
        isSupported && store.authorizationStatus(for: .workoutType()) == .sharingDenied
    }

    private var isSupported: Bool {
        if #available(iOS 26.0, *) { return HKHealthStore.isHealthDataAvailable() }
        return false
    }

    /// Spør brukeren første gang. Gjør ingenting senere.
    func requestAccess() async {
        guard isSupported, store.authorizationStatus(for: .workoutType()) == .notDetermined else { return }
        try? await store.requestAuthorization(toShare: [.workoutType()], read: [])
    }

    /// `false` hvis økten ikke kunne startes, og lyden må holde appen i gang i stedet.
    func start() -> Bool {
        if session != nil { return true }
        guard #available(iOS 26.0, *), isSupported,
              store.authorizationStatus(for: .workoutType()) == .sharingAuthorized
        else { return false }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .indoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            session.delegate = self
            session.startActivity(with: Date())
            self.session = session
            return true
        } catch {
            print("Kunne ikke starte treningsøkten: \(error)")
            return false
        }
    }

    func stop() {
        session?.end()
        session = nil
    }

    private func lost(_ ended: ObjectIdentifier) {
        guard let session, ObjectIdentifier(session) == ended else { return }
        self.session = nil
        onFailure?()
    }
}

extension BackgroundSession: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState, date: Date
    ) {
        guard toState == .ended else { return }
        let id = ObjectIdentifier(workoutSession)
        Task { @MainActor in self.lost(id) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let id = ObjectIdentifier(workoutSession)
        Task { @MainActor in self.lost(id) }
    }
}
