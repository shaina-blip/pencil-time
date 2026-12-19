import XCTest
@testable import PencilTimeCore

final class CSVTests: XCTestCase {
    /// Exactly what the Pencil Time website exports (quoted fields, CRLF, ISO dates).
    let websiteExport = "\"Puzzle type\",\"Date\",\"Seconds\",\"Difficulty (1–5)\",\"Book / puzzle #\",\"Note\"\r\n"
        + "\"Murdoku\",\"2026-11-02T19:04:05.123Z\",\"754\",\"4\",\"Color Murdoku, #12\",\"the \"\"butler\"\" clue, finally\"\r\n"
        + "\"Crossword\",\"2026-11-01T08:00:00.000Z\",\"1260\",\"\",\"\",\"'=not a formula\"\r\n"
        + "\"Nonogram\",\"2026-10-30T21:15:00.000Z\",\"95\",\"1\",\"\",\"two\nlines\"\r\n"

    func testImportsWebsiteExportPreservingUnrated() throws {
        let (entries, errors) = try PencilTimeCSV.parse(websiteExport)
        XCTAssertEqual(errors, [])
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0].type, "Murdoku")
        XCTAssertEqual(entries[0].duration, 754)
        XCTAssertEqual(entries[0].rating, .tricky)
        XCTAssertEqual(entries[0].ref, "Color Murdoku, #12")
        XCTAssertEqual(entries[0].note, "the \"butler\" clue, finally")
        XCTAssertEqual(entries[0].date.timeIntervalSince1970, 1793646245.123, accuracy: 0.001)
        XCTAssertNil(entries[1].rating) // unrated stays unrated
        XCTAssertEqual(entries[1].note, "=not a formula")
        XCTAssertEqual(entries[2].note, "two\nlines")
    }

    func testExportRoundTripsAndGuardsFormulas() throws {
        let original = [
            SolveEntry(type: "Sudoku", date: Date(timeIntervalSince1970: 1_800_000_000.5), duration: 61.4, rating: nil, ref: "#3", note: "+1 to this, \"nice\""),
            SolveEntry(type: "Murdoku", date: Date(timeIntervalSince1970: 1_800_000_100), duration: 300, rating: .brutal, ref: "", note: ""),
        ]
        let csv = PencilTimeCSV.export(original)
        XCTAssertTrue(csv.hasPrefix("\"Puzzle type\",\"Date\",\"Seconds\""))
        XCTAssertTrue(csv.contains("\"'+1 to this, \"\"nice\"\"\""))
        XCTAssertTrue(csv.contains("\"61\""))
        let (back, errors) = try PencilTimeCSV.parse(csv)
        XCTAssertEqual(errors, [])
        XCTAssertEqual(back.map(\.type), ["Sudoku", "Murdoku"])
        XCTAssertEqual(back.map(\.rating), [nil, .brutal])
        XCTAssertEqual(back[0].note, "+1 to this, \"nice\"")
        XCTAssertEqual(back[0].ref, "#3")
    }

    func testDuplicateImportsAreSkipped() {
        var engine = SolveEngine(clock: ManualTimeSource())
        let first = engine.previewImport(csv: websiteExport)
        XCTAssertEqual(first.newEntries.count, 3)
        XCTAssertEqual(first.duplicateCount, 0)
        XCTAssertEqual(first.newTypes, ["Nonogram"])
        XCTAssertEqual(engine.applyImport(first), 3)
        XCTAssertTrue(engine.data.types.contains("Nonogram"))

        let again = engine.previewImport(csv: websiteExport)
        XCTAssertEqual(again.newEntries.count, 0)
        XCTAssertEqual(again.duplicateCount, 3)
        // Applying a stale preview twice is still harmless.
        XCTAssertEqual(engine.applyImport(first), 0)
        XCTAssertEqual(engine.data.entries.count, 3)

        // Our own export re-imported is recognised as duplicates too, even after editing a note.
        engine.data.entries[0].note = "edited"
        let ownExport = PencilTimeCSV.export(engine.data.entries)
        XCTAssertEqual(engine.previewImport(csv: ownExport).duplicateCount, 3)
    }

    func testDuplicateRowsWithinOneFile() {
        let row = "\"Sudoku\",\"2026-11-02T19:04:05.000Z\",\"60\",\"\",\"\",\"\""
        let csv = PencilTimeCSV.header.joined(separator: ",") + "\n" + row + "\n" + row + "\n"
        let p = SolveEngine(clock: ManualTimeSource()).previewImport(csv: csv)
        XCTAssertEqual(p.newEntries.count, 1)
        XCTAssertEqual(p.duplicateCount, 1)
    }

    func testBadRowsAreReportedNotImported() {
        let csv = "\u{FEFF}Puzzle type,Date,Seconds,Difficulty (1–5),Book / puzzle #,Note\n"
            + "Sudoku,yesterday,60,,,\n"
            + ",2026-11-02T19:04:05Z,60,,,\n"
            + "Sudoku,2026-11-02T19:04:05Z,abc,,,\n"
            + "Sudoku,2026-11-02T19:04:05Z,60,9,,\n"
            + "Sudoku,2026-11-02T19:04:05Z,60,2,,ok\n"
        let p = SolveEngine(clock: ManualTimeSource()).previewImport(csv: csv)
        XCTAssertEqual(p.newEntries.count, 1)
        XCTAssertEqual(p.errors.map(\.line), [2, 3, 4, 5])
        XCTAssertNil(p.failure)
    }

    func testRejectsNonPencilTimeFiles() {
        let p = SolveEngine(clock: ManualTimeSource()).previewImport(csv: "name,email\nA,b\n")
        XCTAssertNotNil(p.failure)
        XCTAssertTrue(p.newEntries.isEmpty)
        XCTAssertNotNil(SolveEngine(clock: ManualTimeSource()).previewImport(csv: "").failure)
    }
}
