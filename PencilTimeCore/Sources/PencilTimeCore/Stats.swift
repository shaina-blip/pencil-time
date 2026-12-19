import Foundation

/// Which felt-difficulty solves to include in Patterns.
public enum DifficultyFilter: Hashable, Sendable {
    case all
    case unrated
    case rated(Difficulty)

    public var label: String {
        switch self {
        case .all: return "Any difficulty"
        case .unrated: return "Not rated"
        case .rated(let d): return "\(d.rawValue) · \(d.label)"
        }
    }

    public func matches(_ e: SolveEntry) -> Bool {
        switch self {
        case .all: return true
        case .unrated: return e.rating == nil
        case .rated(let d): return e.rating == d
        }
    }

    public static var allOptions: [DifficultyFilter] {
        [.all] + Difficulty.allCases.map { .rated($0) } + [.unrated]
    }
}

public func median(_ values: [Double]) -> Double? {
    guard !values.isEmpty else { return nil }
    let s = values.sorted(), n = s.count
    return n % 2 == 1 ? s[n / 2] : (s[n / 2 - 1] + s[n / 2]) / 2
}

public struct PatternStats: Equatable, Sendable {
    public struct Point: Equatable, Identifiable, Sendable {
        public var id: UUID
        public var index: Int
        public var date: Date
        public var duration: TimeInterval
        public var type: String
    }

    public struct DifficultyRow: Equatable, Identifiable, Sendable {
        public var id: Int { difficulty.rawValue }
        public var difficulty: Difficulty
        public var count: Int
        public var median: TimeInterval
    }

    public enum Trend: Equatable, Sendable {
        /// Not enough solves to say anything honest.
        case needMore(remaining: Int)
        case faster(recent: TimeInterval, earlier: TimeInterval, recentCount: Int, earlierCount: Int)
        case slower(recent: TimeInterval, earlier: TimeInterval, recentCount: Int, earlierCount: Int)
        case steady(recent: TimeInterval, earlier: TimeInterval, recentCount: Int, earlierCount: Int)
    }

    /// Minimum solves before we describe a trend at all (3 recent vs 3 earlier).
    public static let minimumForTrend = 6
    /// Medians within this fraction of each other are reported as "about the same".
    public static let steadyBand = 0.05

    public var count: Int
    public var median: TimeInterval?
    public var fastest: TimeInterval?
    /// Up to the last 20 solves, oldest → newest.
    public var recent: [Point]
    public var trend: Trend
    public var byDifficulty: [DifficultyRow]
    public var unratedCount: Int

    public init(entries: [SolveEntry], type: String?, difficulty: DifficultyFilter) {
        let list = entries
            .filter { (type == nil || $0.type == type) && difficulty.matches($0) }
            .sorted { $0.date < $1.date }
        let times = list.map(\.duration)
        count = list.count
        median = PencilTimeCore.median(times)
        fastest = times.min()
        recent = list.suffix(20).enumerated().map { i, e in
            Point(id: e.id, index: i + 1, date: e.date, duration: e.duration, type: e.type)
        }

        if list.count < Self.minimumForTrend {
            trend = .needMore(remaining: Self.minimumForTrend - list.count)
        } else {
            // Compare the latest up-to-5 solves with the up-to-5 before them.
            let window = min(5, list.count / 2)
            let recentSlice = Array(times.suffix(window))
            let earlierSlice = Array(times.dropLast(window).suffix(window))
            let r = PencilTimeCore.median(recentSlice)!, e = PencilTimeCore.median(earlierSlice)!
            if e > 0, abs(r - e) / e <= Self.steadyBand {
                trend = .steady(recent: r, earlier: e, recentCount: recentSlice.count, earlierCount: earlierSlice.count)
            } else if r < e {
                trend = .faster(recent: r, earlier: e, recentCount: recentSlice.count, earlierCount: earlierSlice.count)
            } else {
                trend = .slower(recent: r, earlier: e, recentCount: recentSlice.count, earlierCount: earlierSlice.count)
            }
        }

        byDifficulty = Difficulty.allCases.compactMap { d in
            let subset = list.filter { $0.rating == d }.map(\.duration)
            guard let m = PencilTimeCore.median(subset) else { return nil }
            return DifficultyRow(difficulty: d, count: subset.count, median: m)
        }
        unratedCount = list.filter { $0.rating == nil }.count
    }

    /// Plain-language summary, also used as the chart's VoiceOver description.
    public var summary: String {
        guard count > 0 else { return "No solves match these filters yet." }
        var parts = ["\(count) solve\(count == 1 ? "" : "s"), median \(formatDuration(median ?? 0)), fastest \(formatDuration(fastest ?? 0))."]
        switch trend {
        case .needMore(let n):
            parts.append("Log \(n) more matching solve\(n == 1 ? "" : "s") before we call a trend.")
        case .faster(let r, let e, let rc, let ec):
            parts.append("Your last \(rc) took a median of \(formatDuration(r)), faster than \(formatDuration(e)) for the \(ec) before.")
        case .slower(let r, let e, let rc, let ec):
            parts.append("Your last \(rc) took a median of \(formatDuration(r)), slower than \(formatDuration(e)) for the \(ec) before.")
        case .steady(let r, let e, let rc, let ec):
            parts.append("Your last \(rc) (median \(formatDuration(r))) are about the same as the \(ec) before (\(formatDuration(e))).")
        }
        return parts.joined(separator: " ")
    }
}
