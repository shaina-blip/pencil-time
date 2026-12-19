import Foundation

/// CSV in the same format as the Pencil Time website's "Export CSV":
/// `Puzzle type, Date (ISO 8601), Seconds, Difficulty (1–5), Book / puzzle #, Note`.
public enum PencilTimeCSV {
    public static let header = ["Puzzle type", "Date", "Seconds", "Difficulty (1–5)", "Book / puzzle #", "Note"]

    public static func export(_ entries: [SolveEntry]) -> String {
        var rows = [header]
        for e in entries {
            rows.append([
                e.type,
                isoFormatter.string(from: e.date),
                String(Int(e.duration.rounded())),
                e.rating.map { String($0.rawValue) } ?? "",
                e.ref,
                e.note,
            ])
        }
        return rows.map { $0.map(quote).joined(separator: ",") }.joined(separator: "\r\n")
    }

    /// Quotes a field and guards against spreadsheet formula injection
    /// (same rule as the website: a leading = + - @ gets an apostrophe).
    static func quote(_ value: String) -> String {
        var s = value
        if needsFormulaGuard(s) { s = "'" + s }
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func needsFormulaGuard(_ s: String) -> Bool {
        guard let first = s.first(where: { !$0.isWhitespace }) else { return false }
        return "=+-@".contains(first)
    }

    /// Undo `quote`'s formula guard on import.
    static func unguard(_ s: String) -> String {
        if s.hasPrefix("'"), needsFormulaGuard(String(s.dropFirst())) { return String(s.dropFirst()) }
        return s
    }

    // MARK: Parsing

    /// RFC 4180-style parser: quoted fields, escaped quotes, commas and newlines in quotes, CRLF.
    public static func rows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var chars = Array(text.unicodeScalars)
        if chars.first == "\u{FEFF}" { chars.removeFirst() }
        var i = 0
        func endField() { row.append(field); field = "" }
        func endRow() { endField(); rows.append(row); row = [] }
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count, chars[i + 1] == "\"" { field.unicodeScalars.append("\""); i += 1 }
                    else { inQuotes = false }
                } else {
                    field.unicodeScalars.append(c)
                }
            } else {
                switch c {
                case "\"": inQuotes = true
                case ",": endField()
                case "\r":
                    if i + 1 < chars.count, chars[i + 1] == "\n" { i += 1 }
                    endRow()
                case "\n": endRow()
                default: field.unicodeScalars.append(c)
                }
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        // Drop fully blank lines.
        return rows.filter { !($0.count == 1 && $0[0].trimmingCharacters(in: .whitespaces).isEmpty) }
    }

    public struct RowError: Equatable, Sendable {
        public var line: Int
        public var message: String
    }

    public enum ParseError: Error, Equatable {
        case empty
        case notPencilTime(String)
    }

    /// Parses Pencil Time CSV into entries plus per-row problems.
    public static func parse(_ text: String) throws -> (entries: [SolveEntry], errors: [RowError]) {
        let all = rows(text)
        guard let head = all.first else { throw ParseError.empty }
        let names = head.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func column(_ prefix: String) -> Int? { names.firstIndex { $0.hasPrefix(prefix) } }
        guard let typeCol = column("puzzle type"), let dateCol = column("date"), let secCol = column("seconds") else {
            throw ParseError.notPencilTime("This doesn’t look like a Pencil Time export. The first row needs “Puzzle type”, “Date” and “Seconds” columns.")
        }
        let ratingCol = column("difficulty"), refCol = column("book"), noteCol = column("note")

        var entries: [SolveEntry] = []
        var errors: [RowError] = []
        for (offset, row) in all.dropFirst().enumerated() {
            let line = offset + 2
            func value(_ col: Int?) -> String {
                guard let col, col < row.count else { return "" }
                return unguard(row[col]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let type = value(typeCol)
            guard !type.isEmpty else { errors.append(.init(line: line, message: "Missing puzzle type")); continue }
            guard let date = parseDate(value(dateCol)) else { errors.append(.init(line: line, message: "Unreadable date “\(value(dateCol))”")); continue }
            guard let seconds = Double(value(secCol)), seconds >= 0, seconds.isFinite else {
                errors.append(.init(line: line, message: "Unreadable seconds “\(value(secCol))”")); continue
            }
            let ratingText = value(ratingCol)
            var rating: Difficulty? = nil
            if !ratingText.isEmpty {
                guard let n = Int(ratingText), let d = Difficulty(rawValue: n) else {
                    errors.append(.init(line: line, message: "Difficulty must be 1–5 or blank, not “\(ratingText)”")); continue
                }
                rating = d
            }
            entries.append(SolveEntry(type: String(type.prefix(36)), date: date, duration: seconds,
                                      rating: rating, ref: String(value(refCol).prefix(100)),
                                      note: String(value(noteCol).prefix(240))))
        }
        return (entries, errors)
    }

    static var isoFormatter: ISO8601DateFormatter {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }

    static func parseDate(_ s: String) -> Date? {
        if let d = isoFormatter.date(from: s) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: s)
    }
}

extension SolveEntry {
    /// Two entries are the same solve if they share type, finish time (to the second)
    /// and duration (to the second). Rating, book # and note may have been edited since.
    var dedupeKey: String {
        "\(type.lowercased())|\(Int(date.timeIntervalSince1970.rounded(.down)))|\(Int(duration.rounded()))"
    }
}

/// What an import *would* do, shown to the user before anything changes.
public struct ImportPreview: Sendable {
    public var newEntries: [SolveEntry]
    public var duplicateCount: Int
    public var errors: [PencilTimeCSV.RowError]
    public var failure: String?

    public var newTypes: [String] = []

    static func make(csv: String, existing: [SolveEntry], knownTypes: [String] = []) -> ImportPreview {
        do {
            let (parsed, errors) = try PencilTimeCSV.parse(csv)
            var keys = Set(existing.map(\.dedupeKey))
            var fresh: [SolveEntry] = []
            var dupes = 0
            for e in parsed {
                if keys.insert(e.dedupeKey).inserted { fresh.append(e) } else { dupes += 1 }
            }
            let known = Set((existing.map(\.type) + knownTypes).map { $0.lowercased() })
            var seen = Set<String>()
            let newTypes = fresh.map(\.type).filter { !known.contains($0.lowercased()) && seen.insert($0.lowercased()).inserted }
            return ImportPreview(newEntries: fresh, duplicateCount: dupes, errors: errors, failure: nil, newTypes: newTypes)
        } catch PencilTimeCSV.ParseError.notPencilTime(let message) {
            return ImportPreview(newEntries: [], duplicateCount: 0, errors: [], failure: message)
        } catch {
            return ImportPreview(newEntries: [], duplicateCount: 0, errors: [], failure: "That file is empty.")
        }
    }
}
