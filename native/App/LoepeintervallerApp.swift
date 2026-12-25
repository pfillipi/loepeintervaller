import LoepeKit
import SwiftUI

@main
struct LoepeintervallerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var workout = WorkoutController()
    @State private var account = AccountController()

    var body: some Scene {
        WindowGroup {
            WorkoutView()
                .environment(workout)
                .environment(account)
                .onAppear { workout.onRun = { [account] in account.add($0) } }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active { account.sync() }
                }
                .preferredColorScheme(workout.settings.theme.colorScheme)
        }
    }
}
