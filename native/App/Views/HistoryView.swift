import LoepeKit
import SwiftUI

struct HistoryView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let t = workout.strings
        let runs = account.runs
        NavigationStack {
            List {
                ForEach(runs) { run in
                    NavigationLink { RunView(run: run) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(run.startedAt, format: .dateTime.weekday(.wide).day().month().hour().minute())
                                .font(.headline)
                            Text(summary(run)).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }
                .onDelete { offsets in account.delete(offsets.map { runs[$0].id }) }
            }
            .overlay { if runs.isEmpty { ContentUnavailableView(t.noRuns, systemImage: "figure.run") } }
            .refreshable { account.sync() }
            .navigationTitle(t.history)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(t.close) { dismiss() } }
            }
        }
        .environment(\.locale, Locale(identifier: workout.settings.language.rawValue))
    }

    private func summary(_ run: RunRecord) -> String {
        var parts = [formatElapsed(run.activeSeconds)]
        if run.distance >= 10 { parts.append(kilometers(run.distance, workout.settings.language)) }
        if let bpm = run.averageHeartRate { parts.append("♥ \(Int(bpm.rounded()))") }
        return parts.joined(separator: " · ")
    }
}

private struct RunView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(AccountController.self) private var account
    @Environment(\.dismiss) private var dismiss
    let run: RunRecord

    var body: some View {
        let t = workout.strings
        List {
            Section {
                LabeledContent(t.time, value: formatElapsed(run.activeSeconds))
                LabeledContent(t.distanceLabel, value: kilometers(run.distance, workout.settings.language))
                if let pace = run.averagePace { LabeledContent(t.averagePaceLabel, value: "\(formatTime(pace)) min/km") }
                if let bpm = run.averageHeartRate {
                    LabeledContent(t.averagePulseLabel, value: "\(Int(bpm.rounded())) \(t.pulse)")
                }
            }
            if let seconds = run.secondsInZone, let boundaries = run.zoneBoundaries {
                let longest = max(seconds.values.max() ?? 1, 1)
                Section(t.timeInZones) {
                    ForEach(1...(boundaries.count + 1), id: \.self) { zone in
                        let value = seconds[String(zone)] ?? 0
                        VStack(alignment: .leading, spacing: 4) {
                            LabeledContent(t.heartZone(zone), value: formatElapsed(value))
                            ProgressView(value: value, total: longest)
                                .tint(heartZoneColor(zone, of: boundaries.count + 1))
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            Section(t.program) {
                ForEach(run.program) { BlockRow(block: $0, strings: t) }
            }
            Section {
                Button(t.deleteRun, role: .destructive) {
                    account.delete([run.id])
                    dismiss()
                }
            }
        }
        .monospacedDigit()
        .navigationTitle(Text(run.startedAt, format: .dateTime.day().month().year()))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private func kilometers(_ meters: Double, _ language: Language) -> String {
    let number = (meters / 1000).formatted(
        .number.precision(.fractionLength(2)).locale(Locale(identifier: language.rawValue)))
    return "\(number) km"
}
