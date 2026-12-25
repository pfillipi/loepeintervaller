import HealthKit
import LoepeKit

/// Løpeturen som treningsøkt i Helse: puls, distanse og lagring.
///
/// Økten er også det som lar appen oppdatere Dynamic Island når skjermen er låst.
/// Lyd i bakgrunnen holder appen i gang, men er ikke nok for iOS alene.
@MainActor
final class WorkoutRecorder: NSObject {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    /// Økter som er stoppet, men ikke lagret eller forkastet ennå.
    private var ending: [ObjectIdentifier: (builder: HKLiveWorkoutBuilder, save: Bool, date: Date)] = [:]

    var onHeartRate: ((Double, Date) -> Void)?
    /// Hele distansen i meter.
    var onDistance: ((Double, Date) -> Void)?
    var onZones: ((HeartZones) -> Void)?

    private static let collected: Set<HKQuantityType> = [
        HKQuantityType(.heartRate), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.activeEnergyBurned),
    ]
    private static let bpm = HKUnit.count().unitDivided(by: .minute())

    private let toShare: Set<HKSampleType> = [
        .workoutType(), HKQuantityType(.distanceWalkingRunning), HKQuantityType(.activeEnergyBurned),
    ]
    private let toRead: Set<HKObjectType> = Set(collected)

    override init() {
        super.init()
        guard HKHealthStore.isHealthDataAvailable() else { return }
        // Avslutt en økt som ble hengende igjen hvis appen krasjet.
        store.recoverActiveWorkoutSession { session, _ in session?.end() }
    }

    var isActive: Bool { session != nil }

    var isDenied: Bool { store.authorizationStatus(for: .workoutType()) == .sharingDenied }

    /// Viser spørsmålet bare når det er noe nytt å spørre om.
    func requestAccess() async {
        guard HKHealthStore.isHealthDataAvailable(),
              let status = try? await store.statusForAuthorizationRequest(toShare: toShare, read: toRead),
              status == .shouldRequest
        else { return }
        try? await store.requestAuthorization(toShare: toShare, read: toRead)
    }

    func start() {
        guard session == nil, store.authorizationStatus(for: .workoutType()) == .sharingAuthorized else { return }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .running
        configuration.locationType = .indoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configuration)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder
            let start = Date()
            session.startActivity(with: start)
            Task {
                do { try await builder.beginCollection(at: start) } catch { print("Kunne ikke samle data: \(error)") }
                await loadZones(from: builder)
            }
        } catch {
            print("Kunne ikke starte treningsøkten: \(error)")
        }
    }

    func pause() { session?.pause() }
    func resume() { session?.resume() }

    func finish(save: Bool, at date: Date = Date()) {
        guard let session, let builder else { return }
        self.session = nil
        self.builder = nil
        ending[ObjectIdentifier(session)] = (builder, save, date)
        session.stopActivity(with: date)
    }

    /// Sonene brukeren ser på Apple Watch, fra iOS 27.
    private func loadZones(from builder: HKLiveWorkoutBuilder) async {
        guard #available(iOS 27.0, *),
              let configuration = try? await builder.zoneConfiguration(for: HKQuantityType(.heartRate))
        else { return }
        let boundaries = configuration.zones.dropFirst().compactMap { $0.minimum?.doubleValue(for: Self.bpm) }
        if boundaries.count == configuration.zones.count - 1 { onZones?(HeartZones(boundaries: boundaries)) }
    }

    private func changed(_ session: HKWorkoutSession, to state: HKWorkoutSessionState) {
        let id = ObjectIdentifier(session)
        if state == .stopped, let item = ending.removeValue(forKey: id) {
            Task {
                do {
                    try await item.builder.endCollection(at: item.date)
                    if item.save { _ = try await item.builder.finishWorkout() } else { item.builder.discardWorkout() }
                } catch {
                    print("Kunne ikke lagre økten: \(error)")
                }
                session.end()
            }
        } else if state == .ended, let current = self.session, ObjectIdentifier(current) == id {
            // iOS avsluttet økten. Lyden holder timeren i gang.
            self.session = nil
            builder = nil
        }
    }
}

extension WorkoutRecorder: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState, date: Date
    ) {
        Task { @MainActor in self.changed(workoutSession, to: toState) }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in self.changed(workoutSession, to: .ended) }
    }
}

extension WorkoutRecorder: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        let heartRateType = HKQuantityType(.heartRate)
        if collectedTypes.contains(heartRateType),
           let statistics = workoutBuilder.statistics(for: heartRateType),
           let value = statistics.mostRecentQuantity() {
            let bpm = value.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            let date = statistics.mostRecentQuantityDateInterval()?.end ?? Date()
            Task { @MainActor in self.onHeartRate?(bpm, date) }
        }
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        if collectedTypes.contains(distanceType),
           let statistics = workoutBuilder.statistics(for: distanceType),
           let value = statistics.sumQuantity() {
            let meters = value.doubleValue(for: .meter())
            let date = statistics.mostRecentQuantityDateInterval()?.end ?? Date()
            Task { @MainActor in self.onDistance?(meters, date) }
        }
    }

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
}
