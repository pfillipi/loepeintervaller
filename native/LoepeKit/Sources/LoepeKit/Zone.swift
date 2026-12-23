/// Intensitetsnivå. Råverdiene er de samme som i `src/data.ts`, så økter kan deles som JSON.
public enum Zone: String, Codable, CaseIterable, Hashable, Sendable {
    case fastRun = "r"
    case run = "y"
    case fastWalk = "g"
    case walk = "b"
    case rest = "w"

    /// 1 (hvile) til 5 (raskt løp).
    public var level: Int {
        switch self {
        case .fastRun: 5
        case .run: 4
        case .fastWalk: 3
        case .walk: 2
        case .rest: 1
        }
    }

    public var hex: UInt32 {
        switch self {
        case .fastRun: 0xF2332B
        case .run: 0xF7D533
        case .fastWalk: 0x3CB043
        case .walk: 0x1F9CF0
        case .rest: 0xF4F6F8
        }
    }

    /// Om teksten oppå fargen skal være mørk.
    public var usesDarkText: Bool { self == .run || self == .rest }
}
