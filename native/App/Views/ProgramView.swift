import LoepeKit
import SwiftUI

struct ProgramView: View {
    @Environment(WorkoutController.self) private var workout
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var workout = workout
        let t = workout.strings
        NavigationStack {
            List {
                ForEach($workout.blocks) { $block in
                    NavigationLink {
                        BlockEditor(block: $block)
                    } label: {
                        BlockRow(block: block, strings: t)
                    }
                }
                .onDelete { workout.blocks.remove(atOffsets: $0) }
                .onMove { workout.blocks.move(fromOffsets: $0, toOffset: $1) }

                Section {
                    Button(t.addBlock, systemImage: "plus") {
                        workout.blocks.append(
                            Block(run: 60, rest: 30, reps: 5, workZone: .run, restZone: .walk))
                    }
                    Button(t.loadPreset, systemImage: "arrow.counterclockwise") {
                        workout.blocks = .preset
                    }
                }
            }
            .navigationTitle(t.program)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) { Button(t.close) { dismiss() } }
            }
            .environment(\.locale, Locale(identifier: workout.settings.language.rawValue))
        }
    }
}

private struct BlockRow: View {
    let block: Block
    let strings: Strings

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 4)
                .fill(block.workZone.color)
                .stroke(.secondary.opacity(0.4), lineWidth: 0.5)
                .frame(width: 10, height: 40)
            VStack(alignment: .leading) {
                Text("\(block.reps) × \(strings.zone(block.workZone)) \(formatTime(Double(block.run)))")
                    .font(.headline)
                if block.rest > 0 {
                    Text("\(strings.zone(block.restZone)) \(formatTime(Double(block.rest)))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(formatTime(Double(block.duration))).monospacedDigit().foregroundStyle(.secondary)
        }
    }
}

private struct BlockEditor: View {
    @Environment(WorkoutController.self) private var workout
    @Binding var block: Block

    var body: some View {
        let t = workout.strings
        Form {
            Section(t.work) {
                time(t.work, $block.run, in: 5...3600)
                zones(t.workPace, $block.workZone)
                Stepper(value: $block.reps, in: 1...50) {
                    LabeledContent(t.reps, value: "\(block.reps)")
                }
            }
            Section(t.recovery) {
                time(t.recovery, $block.rest, in: 0...3600)
                zones(t.recoveryPace, $block.restZone)
                Toggle(t.ownLastRecovery, isOn: Binding(
                    get: { block.last != nil },
                    set: { block.last = $0 ? max(block.rest, 60) : nil }))
                if block.last != nil {
                    time(t.lastRecovery, Binding(
                        get: { block.last ?? block.rest },
                        set: { block.last = $0 }), in: 0...3600)
                }
            }
        }
        .navigationTitle(formatTime(Double(block.duration)))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func time(_ label: String, _ value: Binding<Int>, in range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range, step: 5) {
            LabeledContent(label, value: formatTime(Double(value.wrappedValue)))
                .monospacedDigit()
        }
    }

    private func zones(_ label: String, _ selection: Binding<Zone>) -> some View {
        Picker(label, selection: selection) {
            ForEach(Zone.allCases, id: \.self) { Text(workout.strings.zone($0)).tag($0) }
        }
    }
}
