import XCTest
@testable import PencilTimeCore

final class NextPuzzleTests: XCTestCase {
    func testNumbering() {
        XCTAssertEqual(PuzzleNumber.next(after: "Color Murdoku #12"), "Color Murdoku #13")
        XCTAssertEqual(PuzzleNumber.next(after: "Color Murdoku, #12"), "Color Murdoku, #13")
        XCTAssertEqual(PuzzleNumber.next(after: "Book 2 # 9"), "Book 2 # 10")
        XCTAssertEqual(PuzzleNumber.next(after: "Logic book puzzle 41"), "Logic book puzzle 42")
        XCTAssertEqual(PuzzleNumber.next(after: "Vol 3 No. 7"), "Vol 3 No. 8")
        XCTAssertEqual(PuzzleNumber.next(after: "#007"), "#008")
        XCTAssertEqual(PuzzleNumber.next(after: "99"), "100")
        // Ambiguous: don't invent a number.
        XCTAssertNil(PuzzleNumber.next(after: ""))
        XCTAssertNil(PuzzleNumber.next(after: "Color Murdoku"))
        XCTAssertNil(PuzzleNumber.next(after: "Volume 2"))
        XCTAssertNil(PuzzleNumber.next(after: "#12 (hard)"))
    }

    func testRepeatedNextPuzzleCarriesBookAndTypeButNotRatingOrNote() {
        let clock = ManualTimeSource()
        var engine = SolveEngine(clock: clock)
        engine.selectType("Murdoku")
        engine.start(ref: "Color Murdoku #12")
        clock.advance(300); engine.finish()
        engine.toggleRating(.tricky); engine.setNote("the alibi clue")
        engine.save()

        for expected in ["Color Murdoku #13", "Color Murdoku #14", "Color Murdoku #15"] {
            XCTAssertEqual(engine.nextRef, expected)
            clock.advance(60)
            XCTAssertTrue(engine.startNext())
            XCTAssertEqual(engine.data.active?.ref, expected)
            XCTAssertEqual(engine.data.active?.type, "Murdoku")
            XCTAssertNil(engine.data.active?.rating)
            XCTAssertEqual(engine.data.active?.note, "")
            clock.advance(200); engine.finish(); engine.save()
        }
        XCTAssertEqual(engine.sortedEntries.map(\.ref),
                       ["Color Murdoku #15", "Color Murdoku #14", "Color Murdoku #13", "Color Murdoku #12"])
    }

    func testNoNextPuzzleWithoutAnUnambiguousNumberOrWhileSolving() {
        let clock = ManualTimeSource()
        var engine = SolveEngine(clock: clock)
        XCTAssertNil(engine.nextRef) // empty journal
        engine.start(ref: "Weekend crossword"); clock.advance(5); engine.finish(); engine.save()
        XCTAssertNil(engine.nextRef)
        XCTAssertFalse(engine.startNext())
        XCTAssertEqual(engine.phase, .ready)

        engine.start(ref: "Times #5"); clock.advance(5); engine.finish(); engine.save()
        XCTAssertEqual(engine.nextRef, "Times #6")
        engine.start()
        XCTAssertNil(engine.nextRef) // not offered mid-solve
    }

    func testNextPuzzleFollowsTheSelectedType() {
        let clock = ManualTimeSource()
        var engine = SolveEngine(clock: clock)
        engine.selectType("Sudoku"); engine.start(ref: "Sudoku book #3"); clock.advance(5); engine.finish(); engine.save()
        clock.advance(5)
        engine.selectType("Murdoku"); engine.start(ref: "Murdoku #8"); clock.advance(5); engine.finish(); engine.save()
        engine.selectType("Sudoku")
        XCTAssertEqual(engine.nextRef, "Sudoku book #4")
        engine.selectType("Crossword")
        XCTAssertNil(engine.nextRef)
    }
}
