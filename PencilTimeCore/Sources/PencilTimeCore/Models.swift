import Foundation

/// How hard a puzzle *felt*. Independent of how long it took.
public enum Difficulty: Int, Codable, CaseIterable, Identifiable, Sendable {
    case breezy = 1, easy, someThinking, tricky, brutal

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .breezy: return "Breezy"
        case .easy: return "Easy"
        case .someThinking: return "Some thinking"
        case .tricky: return "Tricky"
        case .brutal: return "Brutal"
        }
    }
}

/// A saved solve in the journal.
public struct SolveEntry: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var type: String
    /// When the solve was finished.
    public var date: Date
    /// Active (unpaused) solving time, in seconds.
    public var duration: TimeInterval
    /// `nil` means unrated. Never coerced to a default.
    public var rating: Difficulty?
    /// Book / puzzle number, e.g. "Color Murdoku #12". Optional (may be empty).
    public var ref: String
    public var note: String

    public init(id: UUID = UUID(), type: String, date: Date, duration: TimeInterval,
                rating: Difficulty? = nil, ref: String = "", note: String = "") {
        self.id = id
        self.type = type
        self.date = date
        self.duration = max(0, duration)
        self.rating = rating
        self.ref = ref
        self.note = note
    }
}

/// The solve currently in progress (running, paused, or finished-but-unsaved).
///
/// Elapsed time is never a ticking counter: it is derived from `accumulated`
/// (time banked from earlier running stretches) plus the wall-clock time since
/// `runningSince`. Because this is persisted on every change, the correct time
/// survives screen lock, backgrounding, and the app being killed and relaunched.
public struct ActiveSolve: Codable, Equatable, Sendable {
    public var type: String
    public var ref: String
    public var note: String
    public var rating: Difficulty?
    public var accumulated: TimeInterval
    public var runningSince: Date?
    public var finishedAt: Date?

    public init(type: String, ref: String = "", startedAt: Date) {
        self.type = type
        self.ref = ref
        self.note = ""
        self.rating = nil
        self.accumulated = 0
        self.runningSince = startedAt
        self.finishedAt = nil
    }

    public var isRunning: Bool { runningSince != nil }
    public var isReviewing: Bool { finishedAt != nil }

    public func elapsed(at now: Date) -> TimeInterval {
        guard let since = runningSince else { return max(0, accumulated) }
        // Clamp so a clock set backwards never subtracts banked time.
        return max(0, accumulated + max(0, now.timeIntervalSince(since)))
    }
}

/// Everything the app persists.
public struct JournalData: Codable, Equatable, Sendable {
    public static let starterTypes = ["Murdoku", "Sudoku", "Crossword", "Logic Grid", "Word Search"]

    public var types: [String]
    public var lastType: String
    public var entries: [SolveEntry]
    public var active: ActiveSolve?

    public init(types: [String] = JournalData.starterTypes,
                lastType: String = "Murdoku",
                entries: [SolveEntry] = [],
                active: ActiveSolve? = nil) {
        self.types = types
        self.lastType = lastType
        self.entries = entries
        self.active = active
    }
}

/// Formats a duration like the prototype: "04:07" or "1:02:03".
public func formatDuration(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds.rounded(.down)))
    let h = s / 3600, m = (s / 60) % 60, sec = s % 60
    let mm = String(format: "%02d", m), ss = String(format: "%02d", sec)
    return h > 0 ? "\(h):\(mm):\(ss)" : "\(mm):\(ss)"
}

/// Spoken form for VoiceOver, e.g. "1 hour, 2 minutes, 3 seconds".
public func spokenDuration(_ seconds: TimeInterval) -> String {
    let s = max(0, Int(seconds.rounded(.down)))
    let h = s / 3600, m = (s / 60) % 60, sec = s % 60
    var parts: [String] = []
    if h > 0 { parts.append("\(h) hour\(h == 1 ? "" : "s")") }
    if m > 0 { parts.append("\(m) minute\(m == 1 ? "" : "s")") }
    if sec > 0 || parts.isEmpty { parts.append("\(sec) second\(sec == 1 ? "" : "s")") }
    return parts.joined(separator: ", ")
}
