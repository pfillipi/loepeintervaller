import LoepeKit
import SwiftUI

struct WorkoutView: View {
    @Environment(WorkoutController.self) private var workout
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case program, history, settings
        var id: String { rawValue }
    }

    var body: some View {
        let t = workout.strings
        NavigationStack {
            TabView {
                ScrollView {
                    VStack(spacing: 16) {
                        TimerPanel()
                        PaceRow()
                        Controls()
                        WorkoutChart(plan: workout.plan, phase: workout.engine.phase, strings: t)
                    }
                    .padding()
                    // Plass til prikkene som viser siden.
                    .padding(.bottom, 40)
                }
                HeartView()
            }
            .tabViewStyle(.page)
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .background(Color(.systemGroupedBackground))
            .navigationTitle(t.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(t.program, systemImage: "list.bullet") { sheet = .program }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(t.history, systemImage: "clock.arrow.circlepath") { sheet = .history }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(t.settings, systemImage: "gearshape") { sheet = .settings }
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .program: ProgramView()
                case .history: HistoryView()
                case .settings: SettingsView()
                }
            }
        }
    }
}

private struct TimerPanel: View {
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let t = workout.strings
        let engine = workout.engine
        let plan = workout.plan
        let total = Double(plan.totalDuration)
        // Samme tekster som i Live Activity, så de to alltid er enige.
        let state = WorkoutActivityState(engine: engine, language: workout.settings.language)
        let isIdle = state == nil
        let background = isIdle ? Color(red: 0.16, green: 0.19, blue: 0.23) : state!.zone.color
        let foreground = isIdle ? Color.white : state!.zone.textColor
        let seconds = isIdle ? Double(plan.first?.duration ?? 0) : engine.remaining

        VStack(spacing: 10) {
            Text(state?.title ?? t.ready)
                .font(.title.weight(.heavy))
                .textCase(.uppercase)
                .multilineTextAlignment(.center)
            Text(formatTime(seconds))
                .font(.system(size: 120, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .contentTransition(.identity)
            Text(state?.isPaused == true ? t.paused : state?.detail ?? "")
                .font(.headline)
            Text(state?.next ?? t.total(formatTime(total), blocks: workout.blocks.count))
                .font(.title3.weight(.semibold))
            if !isIdle {
                ProgressView(value: min(engine.elapsed, total), total: max(total, 1))
                    .tint(foreground)
                    .padding(.top, 6)
                Text(t.left(formatTime(total - engine.elapsed), of: formatTime(total)))
                    .font(.subheadline)
                    .monospacedDigit()
            }
        }
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .background(background, in: RoundedRectangle(cornerRadius: 28))
        .accessibilityElement(children: .combine)
    }
}

struct Controls: View {
    @Environment(WorkoutController.self) private var workout
    @State private var isEnding = false

    var body: some View {
        let t = workout.strings
        let engine = workout.engine
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: workout.back) {
                    Label(t.back, systemImage: "backward.end.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .disabled(engine.currentSegment == nil)

                Button(action: workout.toggle) {
                    Label(mainLabel, systemImage: engine.isRunning ? "pause.fill" : "play.fill")
                        .font(.title3.bold())
                        .labelStyle(.titleAndIcon)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(workout.plan.isEmpty)
                .layoutPriority(1)

                Button(action: workout.skip) {
                    Label(t.skip, systemImage: "forward.end.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .disabled(!engine.isActive)
            }
            .labelStyle(.iconOnly)

            Button(t.reset, role: .destructive) {
                if engine.isActive { isEnding = true } else { workout.reset(save: true) }
            }
            .frame(minHeight: 44)
            .disabled(engine.phase == .idle)
            .confirmationDialog(t.endTitle, isPresented: $isEnding, titleVisibility: .visible) {
                Button(t.saveToHealth) { workout.reset(save: true) }
                Button(t.discard, role: .destructive) { workout.reset(save: false) }
                Button(t.cancel, role: .cancel) {}
            }
        }
    }

    private var mainLabel: String {
        let t = workout.strings
        if workout.engine.isRunning { return t.pause }
        return workout.engine.isActive ? t.resume : t.start
    }
}

/// Hele økten: høyden viser intensitet, bredden viser tid.
private struct WorkoutChart: View {
    let plan: [Segment]
    let phase: IntervalEngine.Phase
    let strings: Strings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(strings.chartTitle).font(.headline)
            Canvas { context, size in
                let total = Double(max(plan.totalDuration, 1))
                var x = 0.0
                for (index, segment) in plan.enumerated() {
                    let width = size.width * Double(segment.duration) / total
                    let height = size.height * Double(segment.zone.level) / 5
                    let bar = CGRect(x: x, y: size.height - height, width: max(width - 1, 1), height: height)
                    x += width
                    context.opacity = isDone(index) ? 0.3 : 1
                    let path = Path(roundedRect: bar, cornerRadius: 2)
                    context.fill(path, with: .color(segment.zone.color))
                    // Hvile er nesten hvit og trenger en kant på lys bakgrunn.
                    if segment.zone == .rest {
                        context.stroke(path, with: .color(.secondary), lineWidth: 0.5)
                    }
                    if phase == .segment(index) {
                        context.stroke(path, with: .color(.primary), lineWidth: 2)
                    }
                }
            }
            .frame(height: 110)
            .accessibilityHidden(true)
            Text(strings.chartHint).font(.footnote).foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private func isDone(_ index: Int) -> Bool {
        switch phase {
        case .segment(let current): index < current
        case .finished: true
        case .idle, .preparing: false
        }
    }
}
