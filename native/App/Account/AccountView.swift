import LoepeKit
import SwiftUI

struct AccountView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account

    var body: some View {
        let t = workout.strings
        Form {
            switch account.status {
            case .signedOut where account.pendingEmail != nil: CodeForm()
            case .signedOut: EmailForm()
            case .needsConsent: ConsentForm()
            case .signedIn: SignedInForm()
            }
            if let error = account.error {
                Section { Text(t.message(for: error)).foregroundStyle(.red) }
            }
            Section { NavigationLink(t.privacy) { PrivacyView() } }
        }
        .disabled(account.isBusy)
        .overlay { if account.isBusy { ProgressView() } }
        .navigationTitle(t.account)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { account.clearError() }
    }
}

private struct EmailForm: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @State private var email = ""
    @State private var isNew = false

    var body: some View {
        let t = workout.strings
        Section {
            Picker(t.account, selection: $isNew) {
                Text(t.signIn).tag(false)
                Text(t.signUp).tag(true)
            }
            .pickerStyle(.segmented)
            .onChange(of: isNew) { account.clearError() }
            TextField(t.email, text: $email)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button(t.sendCode) { Task { await account.sendCode(to: email, createAccount: isNew) } }
                .disabled(!email.contains("@"))
        } footer: {
            Text(t.accountInfo)
        }
    }
}

private struct CodeForm: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @State private var code = ""

    var body: some View {
        let t = workout.strings
        Section {
            TextField(t.code, text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .font(.title2.monospacedDigit())
            Button(t.confirm) { Task { await account.confirm(code: code) } }
                .disabled(code.filter(\.isNumber).count < 6)
            Button(t.otherEmail) { account.cancelCode() }
        } footer: {
            Text(t.codeSent(to: account.pendingEmail ?? ""))
        }
    }
}

private struct ConsentForm: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @State private var runs = false
    @State private var heartRate = false

    var body: some View {
        let t = workout.strings
        Section {
            Toggle(t.consentRuns, isOn: $runs)
            Toggle(t.consentHeart, isOn: $heartRate)
        } header: {
            Text(t.consentTitle)
        } footer: {
            Text(t.consentFooter)
        }
        Section {
            Button(t.acceptAndContinue) { Task { await account.acceptConsent(heartRate: heartRate) } }
                .disabled(!runs)
            Button(t.signOut) { Task { await account.signOut() } }
            DeleteAccountButton()
        }
    }
}

private struct SignedInForm: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account

    var body: some View {
        let t = workout.strings
        Section {
            LabeledContent(t.email, value: account.email)
            Button(t.syncNow) { account.sync() }
        } footer: {
            Text(account.waitingCount > 0 ? t.waitingToSync(account.waitingCount) : t.allSynced)
        }
        Section {
            Toggle(t.heartInAccount, isOn: Binding(
                get: { account.storesHeartRate },
                set: { on in Task { await account.setStoresHeartRate(on) } }))
        } footer: {
            Text(t.heartInAccountFooter)
        }
        Section {
            Button(t.signOut) { Task { await account.signOut() } }
            DeleteAccountButton()
        }
    }
}

private struct DeleteAccountButton: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @State private var isConfirming = false

    var body: some View {
        let t = workout.strings
        Button(t.deleteAccount, role: .destructive) { isConfirming = true }
            .alert(t.deleteAccount, isPresented: $isConfirming) {
                Button(t.deleteAccount, role: .destructive) { Task { await account.deleteAccount() } }
                Button(t.cancel, role: .cancel) {}
            } message: {
                Text(t.deleteAccountInfo)
            }
    }
}

private struct PrivacyView: View {
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        ScrollView {
            Text(text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .navigationTitle(workout.strings.privacy)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var text: AttributedString {
        guard let url = Bundle.main.url(forResource: "Personvern", withExtension: "md"),
              let markdown = try? String(contentsOf: url, encoding: .utf8)
        else { return "" }
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: markdown, options: options)) ?? AttributedString(markdown)
    }
}
