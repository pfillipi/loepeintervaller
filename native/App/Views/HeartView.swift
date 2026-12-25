import LoepeKit
import SwiftUI

/// Side to: puls og pulssone.
struct HeartView: View {
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let t = workout.strings
        let metrics = workout.metrics
        let bpm = workout.heartRate
        let zone = bpm.map(metrics.zones.zone)
        let color = zone.map { Self.color(zone: $0, of: metrics.zones.count) } ?? Color(white: 0.2)

        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 28) {
                    HStack(alignment: .top) {
                        Image(systemName: "figure.run")
                            .font(.system(size: 52, weight: .bold))
                            .accessibilityHidden(true)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 0) {
                            HStack(spacing: 8) {
                                Text(bpm.map { String(Int($0.rounded())) } ?? "–")
                                    .font(.system(size: 76, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                Image(systemName: "heart.fill")
                                    .font(.title)
                                    .symbolEffect(.pulse, isActive: bpm != nil)
                                    .accessibilityHidden(true)
                            }
                            Text(t.pulse).font(.subheadline.weight(.semibold))
                        }
                        .accessibilityElement(children: .combine)
                    }

                    VStack(spacing: 10) {
                        Text(zone.map(t.heartZone) ?? t.waitingForPulse)
                            .font(zone == nil ? .headline : .largeTitle.weight(.heavy))
                            .multilineTextAlignment(.center)
                        HStack(spacing: 5) {
                            ForEach(1...metrics.zones.count, id: \.self) { number in
                                Capsule()
                                    .fill(.white.opacity(number == zone ? 1 : 0.3))
                                    .frame(height: 8)
                            }
                        }
                        .accessibilityHidden(true)
                    }

                    HStack(alignment: .bottom) {
                        value(zone.map { formatElapsed(metrics.secondsInZone[$0] ?? 0) }, t.timeInZone, .leading)
                        Spacer()
                        value(metrics.averageHeartRate.map { String(Int($0.rounded())) }, t.averagePulse, .trailing)
                    }
                }
                .foregroundStyle(.white)
                .padding(24)
                .background(color, in: RoundedRectangle(cornerRadius: 28))
                .animation(.easeInOut, value: zone)

                Controls()
            }
            .padding()
            .padding(.bottom, 40)
        }
    }

    private func value(_ text: String?, _ label: String, _ alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(text ?? "–")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(label).font(.subheadline.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }

    /// Blå er lavest og rød er høyest, også når brukeren har flere eller færre enn fem soner.
    private static func color(zone: Int, of count: Int) -> Color {
        let colors: [UInt32] = [0x1A6FD6, 0x0B8577, 0x3A8A2E, 0xC25A00, 0xC8202B]
        let index = count > 1 ? (zone - 1) * (colors.count - 1) / (count - 1) : 0
        let hex = colors[min(max(index, 0), colors.count - 1)]
        return Color(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

/// Side én: tempo og distanse.
struct PaceRow: View {
    @Environment(WorkoutController.self) private var workout

    var body: some View {
        let t = workout.strings
        HStack(alignment: .top) {
            value(workout.pace.map(formatTime), t.paceNow)
            Divider()
            value(workout.metrics.averagePace.map(formatTime), t.averagePace)
            Divider()
            value((workout.metrics.distance / 1000).formatted(
                .number.precision(.fractionLength(2)).locale(Locale(identifier: workout.settings.language.rawValue))),
                t.distance)
        }
        .padding(.vertical)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private func value(_ text: String?, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(text ?? "–")
                .font(.system(.title, design: .rounded, weight: .bold))
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
