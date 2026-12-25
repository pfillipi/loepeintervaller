import Foundation

/// En blokk i programmet: arbeid og restitusjon, gjentatt et antall ganger. Tider i sekunder.
public struct Block: Codable, Equatable, Identifiable, Sendable {
    public var id = UUID()
    public var run: Int
    public var rest: Int
    public var reps: Int
    /// Restitusjon etter siste repetisjon. `nil` betyr samme som `rest`.
    public var last: Int?
    public var workZone: Zone
    public var restZone: Zone

    enum CodingKeys: String, CodingKey {
        case run, rest, reps, last
        case workZone = "z"
        case restZone = "rz"
    }

    public init(run: Int, rest: Int, reps: Int, last: Int? = nil, workZone: Zone, restZone: Zone) {
        self.run = run
        self.rest = rest
        self.reps = reps
        self.last = last
        self.workZone = workZone
        self.restZone = restZone
    }

    public var duration: Int { [self].segments().totalDuration }
}

/// Ett steg i økten.
public struct Segment: Equatable, Sendable {
    public let isWork: Bool
    public let duration: Int
    public let block: Int
    public let rep: Int
    public let reps: Int
    public let zone: Zone
}

extension Array where Element == Block {
    /// Bretter ut blokkene til en flat liste med steg. Steg på 0 sekunder utelates.
    public func segments() -> [Segment] {
        var result: [Segment] = []
        for (index, block) in enumerated() {
            let reps = Swift.max(1, block.reps)
            for rep in 1...reps {
                if block.run > 0 {
                    result.append(Segment(
                        isWork: true, duration: block.run, block: index,
                        rep: rep, reps: reps, zone: block.workZone))
                }
                let rest = rep == reps ? (block.last ?? block.rest) : block.rest
                if rest > 0 {
                    result.append(Segment(
                        isWork: false, duration: rest, block: index,
                        rep: rep, reps: reps, zone: block.restZone))
                }
            }
        }
        return result
    }

    /// Standardøkten, lik `PRESET` i `src/data.ts`.
    public static var preset: [Block] {
        [
            Block(run: 240, rest: 0, reps: 1, workZone: .walk, restZone: .walk),
            Block(run: 120, rest: 60, reps: 5, workZone: .fastWalk, restZone: .walk),
            Block(run: 90, rest: 45, reps: 5, workZone: .fastWalk, restZone: .walk),
            Block(run: 60, rest: 30, reps: 5, last: 60, workZone: .run, restZone: .walk),
            Block(run: 60, rest: 20, reps: 5, last: 60, workZone: .run, restZone: .walk),
            Block(run: 45, rest: 10, reps: 5, last: 60, workZone: .fastRun, restZone: .walk),
            Block(run: 30, rest: 5, reps: 5, last: 60, workZone: .fastRun, restZone: .walk),
            Block(run: 240, rest: 0, reps: 1, workZone: .rest, restZone: .rest),
        ]
    }
}

extension Array where Element == Segment {
    public var totalDuration: Int { reduce(0) { $0 + $1.duration } }
}

/// `m:ss` for tid som telles oppover.
public func formatElapsed(_ seconds: Double) -> String { formatTime(max(0, seconds).rounded(.down)) }

/// `m:ss`, rundet opp slik at tallet når 0:00 akkurat når steget er over.
public func formatTime(_ seconds: Double) -> String {
    let whole = max(0, Int(seconds.rounded(.up)))
    let rest = whole % 60
    return "\(whole / 60):\(rest < 10 ? "0" : "")\(rest)"
}
