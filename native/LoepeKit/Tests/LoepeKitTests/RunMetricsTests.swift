import XCTest
@testable import LoepeKit

final class RunMetricsTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000)
    private func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    func testZoneFiveStartsAtTheTopBoundary() {
        let zones = HeartZones(boundaries: [126, 139, 152, 165])
        XCTAssertEqual([90, 126, 151, 164, 165, 190].map(zones.zone), [1, 2, 3, 4, 5, 5])
        XCTAssertEqual(zones.count, 5)
    }

    func testCountsTimeInEachZoneAndIgnoresPauses() {
        var metrics = RunMetrics()
        metrics.addHeartRate(120, at: t0)
        for second in 0...10 { metrics.tick(now: at(Double(second))) }
        metrics.addHeartRate(170, at: at(10))
        for second in 11...15 { metrics.tick(now: at(Double(second))) }
        metrics.pause()
        metrics.addHeartRate(170, at: at(100))
        metrics.tick(now: at(100))
        metrics.tick(now: at(101))
        XCTAssertEqual(metrics.secondsInZone, [1: 10, 5: 6])
        XCTAssertEqual(metrics.activeSeconds, 16)
        XCTAssertEqual(metrics.averageHeartRate ?? 0, (1200 + 1020) / 16, accuracy: 0.01)
    }

    func testOldHeartRateIsNotShown() {
        var metrics = RunMetrics()
        metrics.addHeartRate(150, at: t0)
        XCTAssertEqual(metrics.heartRate(now: at(20)), 150)
        XCTAssertNil(metrics.heartRate(now: at(21)))
    }

    func testPaceFollowsTheLastHalfMinute() {
        var metrics = RunMetrics()
        XCTAssertNil(metrics.pace(now: t0))
        // 2,5 m/s i ett minutt, så 4 m/s i ett minutt.
        var total = 0.0
        metrics.tick(now: t0)
        for step in 1...24 {
            total += step <= 12 ? 12.5 : 20
            metrics.setDistance(total, at: at(Double(step) * 5))
            metrics.tick(now: at(Double(step) * 5))
        }
        XCTAssertEqual(metrics.pace(now: at(120)) ?? 0, 250, accuracy: 0.01)
        XCTAssertEqual(metrics.averagePace ?? 0, 120 / 390 * 1000, accuracy: 0.01)
        XCTAssertNil(metrics.pace(now: at(141)))
    }
}
