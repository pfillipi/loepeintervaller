import XCTest
@testable import LoepeKit

final class WorkoutTests: XCTestCase {
    func testPresetMatchesTheWebVersion() {
        let plan = [Block].preset.segments()
        XCTAssertEqual(plan.count, 62)
        XCTAssertEqual(plan.totalDuration, 3_530)
        XCTAssertEqual(plan.first?.zone, .walk)
        XCTAssertEqual(plan.first?.duration, 240)
    }

    func testLastRecoveryReplacesTheFinalRest() {
        let block = Block(run: 60, rest: 30, reps: 2, last: 90, workZone: .run, restZone: .walk)
        XCTAssertEqual([block].segments().map(\.duration), [60, 30, 60, 90])
        XCTAssertEqual(block.duration, 240)
    }

    func testReadsAndWritesTheWebFormat() throws {
        let json = #"[{"run":60,"rest":30,"reps":5,"last":null,"z":"y","rz":"b"}]"#
        let blocks = try JSONDecoder().decode([Block].self, from: Data(json.utf8))
        XCTAssertEqual(blocks[0].workZone, .run)
        XCTAssertNil(blocks[0].last)
        let again = try JSONDecoder().decode([Block].self, from: JSONEncoder().encode(blocks))
        XCTAssertEqual(again.segments(), blocks.segments())
    }

    func testFormatsTimeRoundedUp() {
        XCTAssertEqual(formatTime(59.2), "1:00")
        XCTAssertEqual(formatTime(4.01), "0:05")
        XCTAssertEqual(formatTime(-3), "0:00")
    }
}

final class IntervalEngineTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000)
    private let plan = [Block(run: 20, rest: 10, reps: 2, workZone: .run, restZone: .walk)].segments()
    private func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    func testCountsDownThenRunsEveryStepAndFinishes() {
        var engine = IntervalEngine()
        var events = engine.start(plan, countdown: 10, now: t0)
        for step in 1...800 { events += engine.tick(now: at(Double(step) / 10)) }
        let beeps: [IntervalEngine.Event] = [.countdown(3), .countdown(2), .countdown(1)]
        XCTAssertEqual(events, [.preparing] + beeps
            + (0...3).flatMap { [.segmentStarted($0)] + beeps } + [.finished])
        XCTAssertFalse(engine.isRunning)
        XCTAssertEqual(engine.elapsed, 60)
    }

    func testThreeSecondCountdownBeepsFromTheStart() {
        var engine = IntervalEngine()
        XCTAssertEqual(engine.start(plan, countdown: 3, now: t0), [.preparing])
        XCTAssertEqual(engine.phaseDuration, 3)
        var events: [IntervalEngine.Event] = []
        for step in 0...30 { events += engine.tick(now: at(Double(step) / 10)) }
        XCTAssertEqual(events, [.countdown(3), .countdown(2), .countdown(1), .segmentStarted(0)])
        XCTAssertEqual(engine.endsAt, at(23))
    }

    func testPauseKeepsTheRemainingTime() {
        var engine = IntervalEngine()
        _ = engine.start(plan, countdown: 0, now: t0)
        engine.pause(now: at(5))
        XCTAssertEqual(engine.tick(now: at(100)), [])
        XCTAssertEqual(engine.remaining, 15)
        engine.resume(now: at(200))
        XCTAssertEqual(engine.endsAt, at(215))
    }

    func testCatchesUpWithOneCueAfterBeingSuspended() {
        var engine = IntervalEngine()
        _ = engine.start(plan, countdown: 0, now: t0)
        XCTAssertEqual(engine.tick(now: at(35)), [.segmentStarted(2)])
        XCTAssertEqual(engine.remaining, 15)
        XCTAssertEqual(engine.tick(now: at(500)), [.finished])
    }

    func testSkipAndBack() {
        var engine = IntervalEngine()
        _ = engine.start(plan, countdown: 10, now: t0)
        XCTAssertEqual(engine.back(now: t0), [])
        XCTAssertEqual(engine.skip(now: at(1)), [.segmentStarted(0)])
        XCTAssertEqual(engine.skip(now: at(2)), [.segmentStarted(1)])
        XCTAssertEqual(engine.back(now: at(3)), [.segmentStarted(0)])
        XCTAssertEqual(engine.endsAt, at(23))
        for _ in 0..<3 { _ = engine.skip(now: at(4)) }
        XCTAssertEqual(engine.skip(now: at(5)), [.finished])
        XCTAssertEqual(engine.skip(now: at(6)), [])
    }

    func testSkipWhilePausedStaysPaused() {
        var engine = IntervalEngine()
        _ = engine.start(plan, countdown: 0, now: t0)
        engine.pause(now: at(5))
        _ = engine.skip(now: at(8))
        XCTAssertFalse(engine.isRunning)
        engine.resume(now: at(20))
        XCTAssertEqual(engine.endsAt, at(30))
    }

    func testEmptyProgramDoesNotStart() {
        var engine = IntervalEngine()
        XCTAssertEqual(engine.start([], countdown: 10, now: t0), [])
        XCTAssertEqual(engine.phase, .idle)
    }

    func testCanStartAgainAfterFinishing() {
        var engine = IntervalEngine()
        _ = engine.start(plan, countdown: 0, now: t0)
        _ = engine.tick(now: at(500))
        XCTAssertEqual(engine.start(plan, countdown: 0, now: at(600)), [.segmentStarted(0)])
    }
}

final class PresentationTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000)

    func testLanguageFallsBackToNorwegian() {
        XCTAssertEqual(Language.preferred(from: ["pt-BR"]), .pt)
        XCTAssertEqual(Language.preferred(from: ["nn-NO"]), .nb)
        XCTAssertEqual(Language.preferred(from: ["de-DE"]), .nb)
    }

    func testSpokenCues() {
        let plan = [
            Block(run: 90, rest: 30, reps: 2, workZone: .run, restZone: .walk),
            Block(run: 60, rest: 0, reps: 1, workZone: .fastRun, restZone: .walk),
        ].segments()
        let nb = Language.nb.strings
        XCTAssertEqual(nb.spokenCue(at: 0, in: plan), "Blokk 1. Løp, 1 minutt og 30 sekunder")
        XCTAssertEqual(nb.spokenCue(at: 1, in: plan), "Gange")
        XCTAssertEqual(nb.spokenCue(at: 3, in: plan), "Gange. Neste: raskt løp 1 minutt")
    }

    func testActivityState() throws {
        var engine = IntervalEngine()
        XCTAssertNil(WorkoutActivityState(engine: engine, language: .nb))
        _ = engine.start(Array([Block].preset.dropFirst()).segments(), countdown: 0, now: t0)
        let state = try XCTUnwrap(WorkoutActivityState(engine: engine, language: .nb))
        XCTAssertEqual(state.title, "Rask gange")
        XCTAssertEqual(state.detail, "Blokk 1 av 7 · rep 1 av 5")
        XCTAssertEqual(state.next, "Neste: gange 1:00")
        XCTAssertEqual(state.startsAt, t0)
        XCTAssertEqual(state.endsAt, t0.addingTimeInterval(120))
        engine.pause(now: t0.addingTimeInterval(20))
        let paused = try XCTUnwrap(WorkoutActivityState(engine: engine, language: .nb))
        XCTAssertTrue(paused.isPaused)
        XCTAssertEqual(paused.remaining, 100)
    }
}
