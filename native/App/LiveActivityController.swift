import ActivityKit
import Foundation
import LoepeKit

/// Viser økten på låst skjerm og i Dynamic Island.
@MainActor
final class LiveActivityController {
    private var activity: Activity<WorkoutAttributes>?
    /// Holder oppdateringene i rekkefølge.
    private var queue: Task<Void, Never>?

    init() {
        // Rydd bort en økt som ble hengende igjen hvis appen ble avsluttet.
        let leftovers = Activity<WorkoutAttributes>.activities
        enqueue {
            for activity in leftovers { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }

    func start(_ state: WorkoutActivityState) {
        end(nil)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            activity = try Activity.request(attributes: WorkoutAttributes(), content: content(state))
        } catch {
            print("Kunne ikke starte Live Activity: \(error)")
        }
    }

    func update(_ state: WorkoutActivityState) {
        guard let activity else { return }
        let content = content(state)
        enqueue { await activity.update(content) }
    }

    /// Med `state` blir resultatet stående et minutt på låst skjerm.
    func end(_ state: WorkoutActivityState?) {
        guard let activity else { return }
        self.activity = nil
        let content = state.map { ActivityContent(state: $0, staleDate: nil) }
        let policy: ActivityUIDismissalPolicy = state == nil ? .immediate : .after(Date.now.addingTimeInterval(60))
        enqueue { await activity.end(content, dismissalPolicy: policy) }
    }

    /// Kommer det ingen oppdatering etter at steget er over, er appen stoppet,
    /// og visningen ber om at den åpnes igjen.
    private func content(_ state: WorkoutActivityState) -> ActivityContent<WorkoutActivityState> {
        ActivityContent(state: state, staleDate: state.isPaused ? nil : state.endsAt.addingTimeInterval(5))
    }

    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
        queue = Task { [queue] in
            await queue?.value
            await work()
        }
    }
}
