import XCTest
@testable import PencilTimeCore

final class JournalTests: XCTestCase {
    func makeEntry(_ type: String, _ t: TimeInterval, _ dur: TimeInterval, _ r: Difficulty? = nil, ref: String = "", note: String = "") -> SolveEntry {
        SolveEntry(type: type, date: Date(timeIntervalSince1970: 1_800_000_000 + t), duration: dur, rating: r, ref: ref, note: note)
    }

    func testEditAndDelete() {
        var engine = SolveEngine(data: JournalData(entries: [makeEntry("Sudoku", 0, 100)]), clock: ManualTimeSource())
        var e = engine.data.entries[0]
        e.duration = 95; e.rating = .easy; e.note = "  typo fixed "; e.type = "Kakuro"
        engine.update(e)
        XCTAssertEqual(engine.data.entries[0].duration, 95)
        XCTAssertEqual(engine.data.entries[0].rating, .easy)
        XCTAssertEqual(engine.data.entries[0].note, "typo fixed")
        XCTAssertTrue(engine.data.types.contains("Kakuro"))
        engine.delete(id: e.id)
        XCTAssertTrue(engine.data.entries.isEmpty)
    }

    func testNewestFirstAndFilter() {
        let engine = SolveEngine(data: JournalData(entries: [
            makeEntry("Sudoku", 10, 1), makeEntry("Murdoku", 30, 1), makeEntry("Sudoku", 20, 1),
        ]), clock: ManualTimeSource())
        XCTAssertEqual(engine.sortedEntries.map(\.date.timeIntervalSince1970), [1_800_000_030, 1_800_000_020, 1_800_000_010])
        XCTAssertEqual(engine.entries(ofType: "Sudoku").count, 2)
    }

    func testPersistenceRoundTrip() throws {
        let store = JournalStore(url: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("j.json"))
        let clock = ManualTimeSource()
        var engine = SolveEngine(clock: clock)
        engine.addType("Nonogram")
        engine.start(ref: "N #1"); clock.advance(42); engine.finish(); engine.toggleRating(.tricky); engine.save()
        engine.start(); clock.advance(7)
        try store.save(engine.data)
        let loaded = store.load()
        XCTAssertEqual(loaded, engine.data)
        XCTAssertEqual(loaded.entries[0].rating, .tricky)
        XCTAssertEqual(loaded.lastType, "Nonogram")
        XCTAssertNotNil(loaded.active)
    }

    func testCorruptFileIsBackedUpNotLost() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("journal.json")
        try Data("not json".utf8).write(to: url)
        XCTAssertEqual(JournalStore(url: url).load(), JournalData())
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        XCTAssertTrue(files.contains { $0.contains("unreadable") })
    }

    // MARK: Stats

    func testStatsFilterByTypeAndDifficulty() {
        let entries = [
            makeEntry("Murdoku", 1, 600, .tricky), makeEntry("Murdoku", 2, 900, .tricky),
            makeEntry("Murdoku", 3, 120, .breezy), makeEntry("Crossword", 4, 300, .tricky),
            makeEntry("Murdoku", 5, 700),
        ]
        let s = PatternStats(entries: entries, type: "Murdoku", difficulty: .rated(.tricky))
        XCTAssertEqual(s.count, 2)
        XCTAssertEqual(s.median, 750)
        XCTAssertEqual(s.fastest, 600)
        XCTAssertEqual(PatternStats(entries: entries, type: "Murdoku", difficulty: .unrated).count, 1)
        let all = PatternStats(entries: entries, type: nil, difficulty: .all)
        XCTAssertEqual(all.count, 5)
        XCTAssertEqual(all.unratedCount, 1)
        XCTAssertEqual(all.byDifficulty.map(\.count), [1, 3])
    }

    func testNoTrendClaimFromOneOrTwoSolves() {
        let two = PatternStats(entries: [makeEntry("S", 1, 500), makeEntry("S", 2, 100)], type: nil, difficulty: .all)
        XCTAssertEqual(two.trend, .needMore(remaining: 4))
        XCTAssertFalse(two.summary.lowercased().contains("faster"))
        XCTAssertTrue(two.summary.contains("Log 4 more"))
    }

    func testTrendComparesRecentWithEarlier() {
        let entries = (0..<10).map { makeEntry("S", Double($0), $0 < 5 ? 600 : 300) }
        let s = PatternStats(entries: entries, type: nil, difficulty: .all)
        XCTAssertEqual(s.trend, .faster(recent: 300, earlier: 600, recentCount: 5, earlierCount: 5))
        XCTAssertTrue(s.summary.contains("faster"))
        let steady = PatternStats(entries: (0..<6).map { makeEntry("S", Double($0), 300 + Double($0)) }, type: nil, difficulty: .all)
        if case .steady = steady.trend {} else { XCTFail("expected steady, got \(steady.trend)") }
        XCTAssertEqual(s.recent.count, 10)
        XCTAssertEqual(s.recent.first?.duration, 600) // oldest first
    }

    func testFormatting() {
        XCTAssertEqual(formatDuration(0), "00:00")
        XCTAssertEqual(formatDuration(247.9), "04:07")
        XCTAssertEqual(formatDuration(3723), "1:02:03")
        XCTAssertEqual(spokenDuration(3723), "1 hour, 2 minutes, 3 seconds")
        XCTAssertEqual(spokenDuration(0), "0 seconds")
    }
}
