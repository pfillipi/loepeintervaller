import LoepeKit
import SwiftUI

struct SettingsView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var workout = workout
        let t = workout.strings
        NavigationStack {
            Form {
                if account.isAvailable {
                    Section {
                        NavigationLink { AccountView() } label: {
                            LabeledContent(t.account, value: account.status == .signedIn ? account.email : t.signIn)
                        }
                    }
                }
                Section {
                    Toggle(t.beeps, isOn: $workout.settings.beeps)
                    Toggle(t.voice, isOn: $workout.settings.voice)
                    CountdownRows()
                } footer: {
                    if workout.isBackgroundDenied { Text(t.backgroundDenied) }
                }
                Section {
                    Picker(t.languageLabel, selection: $workout.settings.language) {
                        ForEach(Language.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Picker(t.appearance, selection: $workout.settings.theme) {
                        Text(t.themeAuto).tag(AppSettings.Theme.auto)
                        Text(t.themeLight).tag(AppSettings.Theme.light)
                        Text(t.themeDark).tag(AppSettings.Theme.dark)
                    }
                }
            }
            .numberKeyboard(closeLabel: t.close)
            .navigationTitle(t.settings)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(t.close) { dismiss() } }
            }
        }
    }
}
