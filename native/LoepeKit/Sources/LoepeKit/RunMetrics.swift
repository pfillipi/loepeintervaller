import Foundation

/// Pulssoner. Grensene er laveste puls i sone 2, 3, 4 og så videre.
public struct HeartZones: Equatable, Sendable {
    public let boundaries: [Double]

    public init(boundaries: [Double]) { self.boundaries = boundaries.sorted() }

    /// Brukes bare når Helse ikke har egne soner for brukeren.
    public static let fallback = HeartZones(boundaries: [126, 139, 152, 165])

    public var count: Int { boundaries.count + 1 }

    /// Sone 1 er den laveste.
    public func zone(for bpm: Double) -> Int { boundaries.filter { bpm >= $0 }.count + 1 }
}

/// Tall fra løpeturen: tempo, distanse og tid i hver pulssone.
public struct RunMetrics: Equatable, Sendable {
    private struct DistanceSample: Equatable, Sendable { let date: Date; let meters: Double }

    /// Tempoet nå er snittet av denne perioden, så det ikke hopper.
    static let paceWindow = 30.0
    /// Eldre målinger vises ikke som om de gjelder nå.
    static let maxAge = 20.0

    public var zones = HeartZones.fallback
    public private(set) var distance = 0.0
    public private(set) var activeSeconds = 0.0
    public private(set) var secondsInZone: [Int: Double] = [:]
    private var samples: [DistanceSample] = []
    private var latestHeartRate: (Double, Date)?
    private var heartRateSum = 0.0
    private var heartRateSeconds = 0.0
    private var lastTick: Date?

    public init() {}

    public mutating func addHeartRate(_ bpm: Double, at date: Date) {
        if let latestHeartRate, latestHeartRate.1 > date { return }
        latestHeartRate = (bpm, date)
    }

    /// `total` er hele distansen så langt, i meter.
    public mutating func setDistance(_ total: Double, at date: Date) {
        guard total > distance else { return }
        if samples.isEmpty { samples = [DistanceSample(date: date, meters: total)] }
        distance = total
        samples.append(DistanceSample(date: date, meters: total))
        // Behold én måling fra før perioden, så hele perioden er dekket.
        while samples.count > 2, date.timeIntervalSince(samples[1].date) >= Self.paceWindow {
            samples.removeFirst()
        }
    }

    /// Kalles mens økten går.
    public mutating func tick(now: Date) {
        defer { lastTick = now }
        guard let lastTick else { return }
        let seconds = max(0, now.timeIntervalSince(lastTick))
        activeSeconds += seconds
        if let bpm = heartRate(now: now) {
            secondsInZone[zones.zone(for: bpm), default: 0] += seconds
            heartRateSum += bpm * seconds
            heartRateSeconds += seconds
        }
    }

    /// Pausen skal ikke telle med når økten fortsetter.
    public mutating func pause() {
        lastTick = nil
        samples = []
    }

    public func heartRate(now: Date) -> Double? {
        guard let latestHeartRate, now.timeIntervalSince(latestHeartRate.1) <= Self.maxAge else { return nil }
        return latestHeartRate.0
    }

    public var averageHeartRate: Double? {
        heartRateSeconds > 0 ? heartRateSum / heartRateSeconds : nil
    }

    /// Sekunder per kilometer akkurat nå.
    public func pace(now: Date) -> Double? {
        guard let first = samples.first, let last = samples.last,
              now.timeIntervalSince(last.date) <= Self.maxAge else { return nil }
        return Self.pace(seconds: last.date.timeIntervalSince(first.date), meters: last.meters - first.meters)
    }

    /// Sekunder per kilometer for hele økten.
    public var averagePace: Double? { Self.pace(seconds: activeSeconds, meters: distance) }

    private static func pace(seconds: Double, meters: Double) -> Double? {
        guard meters >= 10, seconds > 0 else { return nil }
        let pace = seconds / meters * 1000
        return pace < 3600 ? pace : nil
    }

    public static func == (a: RunMetrics, b: RunMetrics) -> Bool {
        a.zones == b.zones && a.distance == b.distance && a.activeSeconds == b.activeSeconds
            && a.latestHeartRate?.0 == b.latestHeartRate?.0 && a.latestHeartRate?.1 == b.latestHeartRate?.1
            && a.secondsInZone == b.secondsInZone && a.samples == b.samples
    }
}
