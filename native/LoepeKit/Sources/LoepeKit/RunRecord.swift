import Foundation

/// En ferdig løpetur, slik den lagres på iPhone og i kontoen.
public struct RunRecord: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let startedAt: Date
    public let endedAt: Date
    public let activeSeconds: Double
    /// Meter.
    public let distance: Double
    /// Om hele programmet ble gjennomført.
    public let completed: Bool
    public let program: [Block]
    public private(set) var averageHeartRate: Double?
    /// Sekunder i hver pulssone, med sonenummer som nøkkel.
    public private(set) var secondsInZone: [String: Double]?
    public private(set) var zoneBoundaries: [Double]?

    enum CodingKeys: String, CodingKey {
        case id
        case startedAt = "started_at"
        case endedAt = "ended_at"
        case activeSeconds = "active_seconds"
        case distance = "distance_meters"
        case completed, program
        case averageHeartRate = "average_heart_rate"
        case secondsInZone = "seconds_in_zone"
        case zoneBoundaries = "zone_boundaries"
    }

    public init(id: UUID = UUID(), startedAt: Date, endedAt: Date, completed: Bool, program: [Block], metrics: RunMetrics) {
        self.id = id
        // Hele sekunder, så datoen er lik etter en tur innom databasen.
        self.startedAt = Date(timeIntervalSince1970: startedAt.timeIntervalSince1970.rounded(.down))
        self.endedAt = max(self.startedAt, Date(timeIntervalSince1970: endedAt.timeIntervalSince1970.rounded(.down)))
        activeSeconds = metrics.activeSeconds
        distance = metrics.distance
        self.completed = completed
        self.program = program
        if let average = metrics.averageHeartRate {
            averageHeartRate = average
            secondsInZone = Dictionary(uniqueKeysWithValues: metrics.secondsInZone.map { (String($0), $1) })
            zoneBoundaries = metrics.zones.boundaries
        }
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(startedAt, forKey: .startedAt)
        try values.encode(endedAt, forKey: .endedAt)
        try values.encode(activeSeconds, forKey: .activeSeconds)
        try values.encode(distance, forKey: .distance)
        try values.encode(completed, forKey: .completed)
        try values.encode(program, forKey: .program)
        // Skriv null, ikke utelat: databasen krever de samme feltene i alle radene.
        try values.encode(averageHeartRate, forKey: .averageHeartRate)
        try values.encode(secondsInZone, forKey: .secondsInZone)
        try values.encode(zoneBoundaries, forKey: .zoneBoundaries)
    }

    /// Sekunder per kilometer.
    public var averagePace: Double? { distance >= 10 ? activeSeconds / distance * 1000 : nil }

    public var hasHeartData: Bool { averageHeartRate != nil }

    public var withoutHeartData: RunRecord {
        var copy = self
        copy.averageHeartRate = nil
        copy.secondsInZone = nil
        copy.zoneBoundaries = nil
        return copy
    }

    public static func == (a: RunRecord, b: RunRecord) -> Bool {
        a.id == b.id && a.startedAt == b.startedAt && a.endedAt == b.endedAt && a.activeSeconds == b.activeSeconds
            && a.distance == b.distance && a.completed == b.completed
            && a.program.segments() == b.program.segments() && a.averageHeartRate == b.averageHeartRate
            && a.secondsInZone == b.secondsInZone && a.zoneBoundaries == b.zoneBoundaries
    }
}

/// Løpeturene på denne iPhonen, og hva som gjenstår å sende til kontoen.
public struct RunHistory: Codable, Sendable {
    struct Entry: Codable, Sendable {
        var run: RunRecord
        /// Kontoen turen hører til. `nil` er en tur løpt uten å være logget inn.
        var owner: UUID?
        var isSynced = false
    }

    var entries: [Entry] = []
    /// Slettet her, men ikke i kontoen ennå.
    var deleted: [UUID: UUID] = [:]

    public init() {}

    /// Nyeste først. Turer fra en annen konto på samme telefon vises ikke.
    public func runs(for user: UUID?) -> [RunRecord] {
        entries.filter { $0.owner == nil || $0.owner == user }.map(\.run).sorted { $0.startedAt > $1.startedAt }
    }

    public mutating func add(_ run: RunRecord, owner: UUID?) {
        entries.append(Entry(run: run, owner: owner))
    }

    public mutating func delete(_ id: UUID) {
        guard let index = entries.firstIndex(where: { $0.run.id == id }) else { return }
        if let owner = entries.remove(at: index).owner { deleted[id] = owner }
    }

    /// Turer løpt uten konto følger med når man logger inn.
    public mutating func claim(for user: UUID) {
        for index in entries.indices where entries[index].owner == nil { entries[index].owner = user }
    }

    public func toUpload(for user: UUID) -> [RunRecord] {
        entries.filter { $0.owner == user && !$0.isSynced }.map(\.run)
    }

    public func toDelete(for user: UUID) -> [UUID] { deleted.filter { $0.value == user }.map(\.key) }

    public mutating func didUpload(_ ids: [UUID]) {
        for index in entries.indices where ids.contains(entries[index].run.id) { entries[index].isSynced = true }
    }

    public mutating func didDelete(_ ids: [UUID]) { for id in ids { deleted[id] = nil } }

    /// Send alt på nytt, for eksempel når brukeren har sagt ja til å lagre puls.
    public mutating func uploadAgain(for user: UUID) {
        for index in entries.indices where entries[index].owner == user { entries[index].isSynced = false }
    }

    /// Kontoen bestemmer hvilke synkroniserte turer som finnes. Puls som bare ligger her, beholdes.
    public mutating func merge(_ remote: [RunRecord], for user: UUID) {
        let ids = Set(remote.map(\.id))
        entries.removeAll { $0.owner == user && $0.isSynced && !ids.contains($0.run.id) }
        for run in remote where deleted[run.id] == nil {
            if let index = entries.firstIndex(where: { $0.run.id == run.id }) {
                if run.hasHeartData { entries[index].run = run }
            } else {
                entries.append(Entry(run: run, owner: user, isSynced: true))
            }
        }
    }

    /// Ved utlogging fjernes det som ligger trygt i kontoen.
    public mutating func signOut(_ user: UUID) { entries.removeAll { $0.owner == user && $0.isSynced } }

    /// Når kontoen er slettet, blir turene liggende bare på denne iPhonen.
    public mutating func accountDeleted(_ user: UUID) {
        deleted = deleted.filter { $0.value != user }
        for index in entries.indices where entries[index].owner == user {
            entries[index].owner = nil
            entries[index].isSynced = false
        }
    }
}
