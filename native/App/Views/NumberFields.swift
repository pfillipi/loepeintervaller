import SwiftUI

/// Tid i minutter og sekunder som kan skrives inn. 90 sekunder blir til 1 min 30 s.
struct TimeField: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    /// Tiden da redigeringen startte, så det andre feltet står stille mens man skriver.
    @State private var base = 0

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 10) {
                NumberField(label: label, value: value / 60, unit: "min", onBegin: begin) {
                    set($0.map { $0 * 60 + base % 60 })
                } onEnd: { clamp() }
                NumberField(label: label, value: value % 60, unit: "s", onBegin: begin) {
                    set($0.map { base / 60 * 60 + $0 })
                } onEnd: { clamp() }
            }
        }
    }

    private func begin() { base = value }
    private func set(_ new: Int?) { value = min(new ?? base, range.upperBound) }
    private func clamp() { value = max(value, range.lowerBound) }
}

/// Et helt tall som kan skrives inn eller justeres med pluss og minus.
struct CountField: View {
    let label: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    @State private var base = 0

    var body: some View {
        LabeledContent(label) {
            HStack(spacing: 10) {
                NumberField(label: label, value: value, unit: nil, onBegin: { base = value }) {
                    value = min($0 ?? base, range.upperBound)
                } onEnd: { value = max(value, range.lowerBound) }
                Stepper(label, value: $value, in: range).labelsHidden()
            }
        }
    }
}

/// Feltet tømmes når man trykker på det. Skriver man ingenting, beholdes tallet.
private struct NumberField: View {
    let label: String
    let value: Int
    let unit: String?
    let onBegin: () -> Void
    let onType: (Int?) -> Void
    let onEnd: () -> Void

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            TextField(label, text: $text, prompt: Text(String(value)))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .monospacedDigit()
                .foregroundStyle(.primary)
                .focused($isFocused)
                .frame(width: 46, height: 36)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel([label, unit].compactMap { $0 }.joined(separator: ", "))
            if let unit { Text(unit).foregroundStyle(.secondary) }
        }
        .onAppear { text = String(value) }
        .onDisappear { if isFocused { onEnd() } }
        .onChange(of: value) { _, new in if !isFocused { text = String(new) } }
        .onChange(of: isFocused) { _, focused in
            if focused {
                onBegin()
                text = ""
            } else {
                onEnd()
                text = String(value)
            }
        }
        .onChange(of: text) { _, new in
            guard isFocused else { return }
            let digits = String(new.filter { ("0"..."9").contains($0) }.prefix(3))
            if digits == new { onType(Int(digits)) } else { text = digits }
        }
    }
}

extension View {
    /// Talltastaturet har ingen egen tast for å lukke det.
    func numberKeyboard(closeLabel: String) -> some View {
        scrollDismissesKeyboard(.immediately)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(closeLabel) {
                        UIApplication.shared.sendAction(
                            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
    }
}

/// Nedtellingen før økten starter. Vises både i programmet og i innstillingene.
struct CountdownRows: View {
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        @Bindable var workout = workout
        let t = workout.strings
        Toggle(t.countdown, isOn: $workout.settings.countdown)
        if workout.settings.countdown {
            TimeField(label: t.duration, value: $workout.settings.countdownSeconds, range: 1...600)
        }
    }
}
