import ActivityKit
import LoepeKit
import SwiftUI
import WidgetKit

@main
struct LoepeintervallerWidgets: WidgetBundle {
    var body: some Widget { WorkoutLiveActivity() }
}

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutAttributes.self) { context in
            LockScreenView(state: context.state, isStale: context.isStale)
                .activityBackgroundTint(context.state.zone.color)
                .activitySystemActionForegroundColor(context.state.zone.textColor)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(state.title)
                        .font(.title3.bold())
                        .foregroundStyle(state.zone.color)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(state: state)
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .frame(maxWidth: 110, alignment: .trailing)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        StepProgress(state: state).tint(state.zone.color)
                        Footer(state: state, isStale: context.isStale)
                    }
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                PhaseIcon(state: state)
            } compactTrailing: {
                Countdown(state: state)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(state.zone.color)
                    .frame(width: 46)
            } minimal: {
                // Vises når en annen app, for eksempel musikken, deler øya.
                Countdown(state: state)
                    .font(.system(size: 13, weight: .bold))
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(state.zone.color)
            }
            .keylineTint(state.zone.color)
        }
    }
}

private struct LockScreenView: View {
    let state: WorkoutActivityState
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title).font(.title2.weight(.heavy))
                    if !state.detail.isEmpty { Text(state.detail).font(.subheadline) }
                }
                Spacer()
                Countdown(state: state)
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .frame(maxWidth: 150, alignment: .trailing)
            }
            StepProgress(state: state).tint(state.zone.textColor)
            Footer(state: state, isStale: isStale)
        }
        .foregroundStyle(state.zone.textColor)
        .padding()
    }
}

/// Nedtellingen. iOS oppdaterer tallene selv.
private struct Countdown: View {
    let state: WorkoutActivityState

    var body: some View {
        Group {
            if state.kind == .finished {
                Image(systemName: "checkmark")
            } else if state.isPaused {
                Text(formatTime(state.remaining))
            } else {
                Text(timerInterval: state.startsAt...state.endsAt, countsDown: true)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
    }
}

private struct StepProgress: View {
    let state: WorkoutActivityState

    var body: some View {
        let duration = max(state.endsAt.timeIntervalSince(state.startsAt), 1)
        if state.kind == .finished {
            ProgressView(value: 1)
        } else if state.isPaused {
            ProgressView(value: min(max(state.remaining / duration, 0), 1))
        } else {
            ProgressView(timerInterval: state.startsAt...state.endsAt, countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
        }
    }
}

private struct Footer: View {
    let state: WorkoutActivityState
    let isStale: Bool

    var body: some View {
        let t = state.language.strings
        Text(isStale && state.kind != .finished ? t.openApp : state.isPaused ? t.paused : state.next)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
    }
}

private struct PhaseIcon: View {
    let state: WorkoutActivityState

    var body: some View {
        Image(systemName: name).foregroundStyle(state.zone.color)
    }

    private var name: String {
        if state.kind == .finished { return "flag.checkered" }
        if state.isPaused { return "pause.fill" }
        switch state.zone {
        case .fastRun, .run: return "figure.run"
        case .fastWalk, .walk: return "figure.walk"
        case .rest: return "figure.stand"
        }
    }
}
