import LoepeKit
import SwiftUI

@main
struct LoepeintervallerApp: App {
    @State private var workout = WorkoutController()

    var body: some Scene {
        WindowGroup {
            WorkoutView()
                .environment(workout)
                .preferredColorScheme(workout.settings.theme.colorScheme)
        }
    }
}
