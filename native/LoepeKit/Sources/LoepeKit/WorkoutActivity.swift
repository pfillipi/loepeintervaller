import Foundation

/// Det Live Activity trenger for å tegne ett steg. iOS teller ned selv mellom
/// `startsAt` og `endsAt`, så appen sender bare en oppdatering når noe endrer seg.
public struct WorkoutActivityState: Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case preparing, segment, finished
    }

    public var kind: Kind
    public var zone: Zone
    public var isPaused: Bool
    public var startsAt: Date
    public var endsAt: Date
    public var remaining: Double
    public var detail: String
    public var next: String
    public var language: Language

    /// `nil` når det ikke er noen økt å vise.
    public init?(engine: IntervalEngine, language: Language) {
        let strings = language.strings
        switch engine.phase {
        case .idle:
            return nil
        case .preparing:
            kind = .preparing
            zone = .rest
            detail = ""
        case .segment:
            guard let segment = engine.currentSegment else { return nil }
            kind = .segment
            zone = segment.zone
            let blocks = Set(engine.plan.map(\.block)).sorted()
            let number = (blocks.firstIndex(of: segment.block) ?? 0) + 1
            detail = strings.block(number, of: blocks.count)
            if segment.reps > 1 {
                detail += " · " + strings.rep(segment.rep, of: segment.reps)
            }
        case .finished:
            kind = .finished
            zone = .fastWalk
            detail = strings.sessionDone
        }
        if let segment = engine.nextSegment {
            next = strings.next(segment.zone, segment.duration)
        } else {
            next = engine.phase == .finished ? "" : strings.last
        }
        isPaused = engine.isActive && !engine.isRunning
        remaining = engine.remaining
        endsAt = engine.endsAt
        startsAt = engine.endsAt.addingTimeInterval(-Double(engine.phaseDuration))
        self.language = language
    }

    public var title: String {
        switch kind {
        case .preparing: language.strings.getReady
        case .segment: language.strings.zone(zone)
        case .finished: language.strings.finished
        }
    }
}

#if os(iOS)
import ActivityKit

public struct WorkoutAttributes: ActivityAttributes {
    public typealias ContentState = WorkoutActivityState
    public init() {}
}
#endif
