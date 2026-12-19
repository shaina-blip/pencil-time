import XCTest
@testable import PencilTimeCore

final class TimerTests: XCTestCase {
    var clock: ManualTimeSource!
    var engine: SolveEngine!

    override func setUp() {
        clock = ManualTimeSource()
        engine = SolveEngine(clock: clock)
    }

    func testStartPauseResumeCountsOnlyActiveTime() {
        XCTAssertEqual(engine.phase, .ready)
        engine.primaryAction() // Start
        XCTAssertEqual(engine.phase, .running)
        clock.advance(60)
        XCTAssertEqual(engine.elapsed, 60)
        engine.primaryAction() // Pause
        XCTAssertEqual(engine.phase, .paused)
        clock.advance(600) // paused time doesn't count
        XCTAssertEqual(engine.elapsed, 60)
        engine.primaryAction() // Resume
        clock.advance(30)
        XCTAssertEqual(engine.elapsed, 90)
        engine.finish()
        XCTAssertEqual(engine.phase, .reviewing)
        clock.advance(1000) // time on the save screen doesn't count
        XCTAssertEqual(engine.elapsed, 90)
    }

    func testLockBackgroundAndRelaunchRecoverElapsedTime() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = JournalStore(url: dir.appendingPathComponent("journal.json"))
        engine.start()
        clock.advance(45)
        engine.pause()
        engine.resume()
        clock.advance(15)
        try store.save(engine.data) // app is backgrounded / killed here

        clock.advance(3600) // an hour passes with the screen locked
        let relaunched = SolveEngine(data: store.load(), clock: clock)
        XCTAssertEqual(relaunched.phase, .running)
        XCTAssertEqual(relaunched.elapsed, 45 + 15 + 3600)
    }

    func testRelaunchWhilePausedKeepsPausedTime() throws {
        let store = JournalStore(url: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json"))
        engine.start(); clock.advance(100); engine.pause()
        try store.save(engine.data)
        clock.advance(86_400)
        let relaunched = SolveEngine(data: store.load(), clock: clock)
        XCTAssertEqual(relaunched.phase, .paused)
        XCTAssertEqual(relaunched.elapsed, 100)
    }

    func testClockGoingBackwardsNeverLosesBankedTime() {
        engine.start(); clock.advance(50); engine.pause(); engine.resume()
        clock.advance(-500)
        XCTAssertEqual(engine.elapsed, 50)
    }

    func testTypeIsFixedDuringASolve() {
        engine.selectType("Sudoku")
        engine.start()
        engine.selectType("Crossword")
        XCTAssertEqual(engine.currentType, "Sudoku")
        engine.finish()
        let saved = engine.save()
        XCTAssertEqual(saved?.type, "Sudoku")
        XCTAssertEqual(engine.data.lastType, "Sudoku") // remembered for next time
    }

    func testResetDiscardsOnlyTheUnsavedSolve() {
        engine.start(); clock.advance(10); engine.finish(); engine.save()
        engine.start(); clock.advance(99)
        engine.resetActive()
        XCTAssertEqual(engine.phase, .ready)
        XCTAssertEqual(engine.elapsed, 0)
        XCTAssertEqual(engine.data.entries.count, 1)
        XCTAssertEqual(engine.data.entries[0].duration, 10)
    }

    func testBackFromSaveScreenReturnsToPausedTimer() {
        engine.start(); clock.advance(20); engine.finish()
        engine.backToTimer()
        XCTAssertEqual(engine.phase, .paused)
        clock.advance(5)
        XCTAssertEqual(engine.elapsed, 20)
        engine.resume(); clock.advance(5)
        XCTAssertEqual(engine.elapsed, 25)
    }

    func testRatingIsOptionalAndIndependentOfTime() {
        engine.start(); clock.advance(30); engine.finish()
        XCTAssertNil(engine.save()?.rating)

        engine.start(); clock.advance(30); engine.finish()
        engine.toggleRating(.brutal)
        XCTAssertEqual(engine.data.active?.rating, .brutal)
        engine.toggleRating(.brutal) // tap again clears it
        XCTAssertNil(engine.data.active?.rating)
        engine.toggleRating(.breezy)
        let e = engine.save()
        XCTAssertEqual(e?.rating, .breezy)
        XCTAssertEqual(e?.duration, 30)
    }

    func testSaveRequiresFinish() {
        engine.start()
        XCTAssertNil(engine.save())
        XCTAssertEqual(engine.data.entries.count, 0)
    }

    func testCustomTypesAreDeduplicatedCaseInsensitively() {
        XCTAssertEqual(engine.addType("  Nonogram "), "Nonogram")
        XCTAssertEqual(engine.addType("nonogram"), "Nonogram")
        XCTAssertEqual(engine.data.types.filter { $0 == "Nonogram" }.count, 1)
        XCTAssertEqual(engine.data.lastType, "Nonogram")
        XCTAssertNil(engine.addType("   "))
    }
}
