import Foundation

/// Selve timeren. Den kjenner verken skjerm, lyd eller klokke: tiden sendes inn,
/// og hendelsene som skal høres eller vises kommer ut. Derfor kan den testes
/// uten å vente, og brukes både på iPhone og Apple Watch.
public struct IntervalEngine: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case idle
        case preparing
        case segment(Int)
        case finished
    }

    public enum Event: Equatable, Sendable {
        case preparing
        case segmentStarted(Int)
        /// 3, 2, 1 før neste steg.
        case countdown(Int)
        case finished
    }

    public private(set) var plan: [Segment] = []
    public private(set) var phase: Phase = .idle
    public private(set) var isRunning = false
    /// Sekunder igjen av steget, fra siste `tick`.
    public private(set) var remaining: Double = 0
    /// Når steget slutter. Gjelder bare mens timeren går.
    public private(set) var endsAt = Date.distantPast
    private var countdownDuration = 0
    private var lastCountdown: Int?

    public init() {}

    public var isActive: Bool { phase != .idle && phase != .finished }

    public var currentSegment: Segment? {
        if case .segment(let index) = phase { return plan[index] }
        return nil
    }

    public var nextSegment: Segment? {
        switch phase {
        case .preparing: return plan.first
        case .segment(let index) where index + 1 < plan.count: return plan[index + 1]
        default: return nil
        }
    }

    /// Hele lengden på steget som pågår.
    public var phaseDuration: Int {
        phase == .preparing ? countdownDuration : currentSegment?.duration ?? 0
    }

    /// Sekunder gjennomført av hele økten.
    public var elapsed: Double {
        switch phase {
        case .idle, .preparing: return 0
        case .finished: return Double(plan.totalDuration)
        case .segment(let index):
            let before = Array(plan[..<index]).totalDuration
            return Double(before + plan[index].duration) - max(0, remaining)
        }
    }

    /// `countdown` er sekunder å gjøre seg klar på. 0 starter med en gang.
    public mutating func start(_ plan: [Segment], countdown: Int, now: Date) -> [Event] {
        guard !isActive, !plan.isEmpty else { return [] }
        self.plan = plan
        isRunning = true
        if countdown > 0 {
            countdownDuration = countdown
            enter(.preparing, duration: countdown, from: now)
            return [.preparing]
        }
        return go(to: 0, now: now)
    }

    public mutating func pause(now: Date) {
        guard isRunning else { return }
        remaining = max(0, endsAt.timeIntervalSince(now))
        isRunning = false
    }

    public mutating func resume(now: Date) {
        guard isActive, !isRunning else { return }
        endsAt = now.addingTimeInterval(remaining)
        isRunning = true
    }

    public mutating func skip(now: Date) -> [Event] {
        switch phase {
        case .preparing: return go(to: 0, now: now)
        case .segment(let index): return go(to: index + 1, now: now)
        case .idle, .finished: return []
        }
    }

    public mutating func back(now: Date) -> [Event] {
        guard case .segment(let index) = phase else { return [] }
        return go(to: max(0, index - 1), now: now)
    }

    public mutating func reset() { self = IntervalEngine() }

    /// Kalles flere ganger i sekundet. Har appen vært stoppet en stund, hopper den
    /// til riktig steg og varsler bare om det steget som gjelder nå.
    public mutating func tick(now: Date) -> [Event] {
        guard isRunning else { return [] }
        var events: [Event] = []
        remaining = endsAt.timeIntervalSince(now)
        while remaining <= 0 {
            let next: Int
            if case .segment(let index) = phase { next = index + 1 } else { next = 0 }
            guard next < plan.count else { return finish() }
            enter(.segment(next), duration: plan[next].duration, from: endsAt)
            remaining = endsAt.timeIntervalSince(now)
            events = [.segmentStarted(next)]
        }
        let second = Int(remaining.rounded(.up))
        if (1...3).contains(second), second != lastCountdown {
            lastCountdown = second
            events.append(.countdown(second))
        }
        return events
    }

    private mutating func go(to index: Int, now: Date) -> [Event] {
        guard index < plan.count else { return finish() }
        enter(.segment(index), duration: plan[index].duration, from: now)
        return [.segmentStarted(index)]
    }

    private mutating func enter(_ phase: Phase, duration: Int, from start: Date) {
        self.phase = phase
        remaining = Double(duration)
        endsAt = start.addingTimeInterval(remaining)
        lastCountdown = nil
    }

    private mutating func finish() -> [Event] {
        phase = .finished
        remaining = 0
        isRunning = false
        return [.finished]
    }
}
