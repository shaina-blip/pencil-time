import Foundation

/// All timer and journal rules, independent of any UI.
/// The app wraps this and persists `data` after every change.
public struct SolveEngine {
    public var data: JournalData
    public let clock: TimeSource

    public init(data: JournalData = JournalData(), clock: TimeSource = SystemTimeSource()) {
        self.data = data
        self.clock = clock
        if !self.data.types.contains(self.data.lastType) {
            self.data.lastType = self.data.types.first ?? "Murdoku"
        }
    }

    // MARK: Timer state

    public enum Phase: Equatable { case ready, running, paused, reviewing }

    public var phase: Phase {
        guard let a = data.active else { return .ready }
        if a.isReviewing { return .reviewing }
        return a.isRunning ? .running : .paused
    }

    public var elapsed: TimeInterval { data.active?.elapsed(at: clock.now) ?? 0 }

    /// The puzzle type shown on the timer: fixed to the active solve's type while solving.
    public var currentType: String { data.active?.type ?? data.lastType }

    // MARK: Puzzle types

    /// Choose a type for the next solve. Ignored while a solve is active (type stays fixed).
    public mutating func selectType(_ type: String) {
        guard data.active == nil, data.types.contains(type) else { return }
        data.lastType = type
    }

    /// Adds a custom type (case-insensitive de-dupe) and selects it. Returns the stored name.
    @discardableResult
    public mutating func addType(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let stored = ensureType(name)
        if data.active == nil { data.lastType = stored }
        return stored
    }

    @discardableResult
    mutating func ensureType(_ name: String) -> String {
        if let existing = data.types.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            return existing
        }
        data.types.append(String(name.prefix(36)))
        return data.types.last!
    }

    // MARK: Start / pause / resume / finish

    public mutating func start(ref: String = "") {
        guard data.active == nil else { return }
        data.active = ActiveSolve(type: data.lastType, ref: ref, startedAt: clock.now)
    }

    public mutating func pause() {
        guard var a = data.active, !a.isReviewing, a.isRunning else { return }
        a.accumulated = a.elapsed(at: clock.now)
        a.runningSince = nil
        data.active = a
    }

    public mutating func resume() {
        guard var a = data.active, !a.isReviewing, !a.isRunning else { return }
        a.runningSince = clock.now
        data.active = a
    }

    /// The single big button: Start → Pause → Resume → Pause …
    public mutating func primaryAction() {
        switch phase {
        case .ready: start()
        case .running: pause()
        case .paused: resume()
        case .reviewing: break
        }
    }

    /// Stops the clock and moves to the save screen.
    public mutating func finish() {
        guard var a = data.active, !a.isReviewing else { return }
        a.accumulated = a.elapsed(at: clock.now)
        a.runningSince = nil
        a.finishedAt = clock.now
        data.active = a
    }

    /// From the save screen back to a paused timer.
    public mutating func backToTimer() {
        guard var a = data.active, a.isReviewing else { return }
        a.finishedAt = nil
        data.active = a
    }

    /// Discards only the unsaved solve. The journal is never touched.
    /// The UI must confirm before calling this.
    public mutating func resetActive() {
        data.active = nil
    }

    // MARK: Save-screen fields

    public mutating func setRating(_ rating: Difficulty?) {
        data.active?.rating = rating
    }

    /// Tapping the selected rating again clears it (rating is optional).
    public mutating func toggleRating(_ rating: Difficulty) {
        guard let a = data.active else { return }
        data.active?.rating = (a.rating == rating) ? nil : rating
    }

    public mutating func setRef(_ ref: String) { data.active?.ref = String(ref.prefix(100)) }
    public mutating func setNote(_ note: String) { data.active?.note = String(note.prefix(240)) }

    /// Saves the finished solve to the top of the journal.
    @discardableResult
    public mutating func save() -> SolveEntry? {
        guard let a = data.active, a.isReviewing else { return nil }
        let entry = SolveEntry(
            type: a.type,
            date: a.finishedAt ?? clock.now,
            duration: a.accumulated,
            rating: a.rating,
            ref: a.ref.trimmingCharacters(in: .whitespacesAndNewlines),
            note: a.note.trimmingCharacters(in: .whitespacesAndNewlines))
        data.entries.insert(entry, at: 0)
        data.lastType = a.type
        data.active = nil
        return entry
    }

    // MARK: Next puzzle

    /// The reference for the next puzzle of the selected type, if unambiguous.
    public var nextRef: String? {
        guard data.active == nil else { return nil }
        let type = data.lastType
        guard let last = sortedEntries.first(where: { $0.type == type }) else { return nil }
        return PuzzleNumber.next(after: last.ref)
    }

    /// One tap: starts timing the next puzzle in the same book/type.
    /// Carries over book and type only — never the rating or the note.
    @discardableResult
    public mutating func startNext() -> Bool {
        guard let ref = nextRef else { return false }
        start(ref: ref)
        return true
    }

    // MARK: Journal

    /// Newest first.
    public var sortedEntries: [SolveEntry] {
        data.entries.sorted { $0.date > $1.date }
    }

    public func entries(ofType type: String?) -> [SolveEntry] {
        sortedEntries.filter { type == nil || $0.type == type }
    }

    public mutating func update(_ entry: SolveEntry) {
        guard let i = data.entries.firstIndex(where: { $0.id == entry.id }) else { return }
        var e = entry
        e.type = ensureType(e.type.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? data.entries[i].type : e.type.trimmingCharacters(in: .whitespacesAndNewlines))
        e.duration = max(0, e.duration)
        e.ref = e.ref.trimmingCharacters(in: .whitespacesAndNewlines)
        e.note = e.note.trimmingCharacters(in: .whitespacesAndNewlines)
        data.entries[i] = e
    }

    /// The UI must confirm before calling this.
    public mutating func delete(id: UUID) {
        data.entries.removeAll { $0.id == id }
    }

    // MARK: Import

    public func previewImport(csv: String) -> ImportPreview {
        ImportPreview.make(csv: csv, existing: data.entries, knownTypes: data.types)
    }

    /// Adds the preview's new entries. Re-checks duplicates so applying twice is harmless.
    @discardableResult
    public mutating func applyImport(_ preview: ImportPreview) -> Int {
        var keys = Set(data.entries.map(\.dedupeKey))
        var added = 0
        for entry in preview.newEntries where keys.insert(entry.dedupeKey).inserted {
            var e = entry
            e.type = ensureType(e.type)
            data.entries.append(e)
            added += 1
        }
        return added
    }
}
