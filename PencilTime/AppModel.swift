import Foundation
import Observation
import PencilTimeCore

/// Thin observable wrapper: every change goes through `SolveEngine`,
/// then is written to disk immediately so nothing is lost on lock or quit.
@Observable
final class AppModel {
    private(set) var engine: SolveEngine
    private let store: JournalStore
    var notice: String?
    var saveError: String?

    init(store: JournalStore = JournalStore(url: JournalStore.defaultURL()), clock: TimeSource = SystemTimeSource()) {
        self.store = store
        var data = store.load()
        // Automated screenshots only: start from a clean slate or a sample journal.
        let args = ProcessInfo.processInfo.arguments
        let override = args.contains("-resetForUITests") || args.contains("-demoData")
        if args.contains("-resetForUITests") { data = JournalData() }
        if args.contains("-demoData") { data = AppModel.demoData() }
        self.engine = SolveEngine(data: data, clock: clock)
        if override { persist() }
    }

    var data: JournalData { engine.data }

    func perform(_ change: (inout SolveEngine) -> Void) {
        change(&engine)
        persist()
    }

    func persist() {
        do {
            try store.save(engine.data)
            saveError = nil
        } catch {
            saveError = "Couldn’t save to this iPhone: \(error.localizedDescription). Export a CSV to keep a copy."
        }
    }

    /// Sample journal for screenshots (`-demoData` launch argument only).
    static func demoData() -> JournalData {
        let now = Date()
        var entries: [SolveEntry] = []
        let murdoku: [(Double, Difficulty?)] = [(1140, .tricky), (980, .tricky), (620, .easy), (1320, .brutal), (870, .tricky), (760, .someThinking), (810, .tricky), (540, .breezy), (700, .tricky)]
        for (i, m) in murdoku.enumerated() {
            entries.append(SolveEntry(type: "Murdoku", date: now.addingTimeInterval(Double(-(murdoku.count - i)) * 86_400 * 2),
                                      duration: m.0, rating: m.1, ref: "Color Murdoku #\(4 + i)", note: i == 3 ? "The alibi clue took forever." : ""))
        }
        entries.append(SolveEntry(type: "Crossword", date: now.addingTimeInterval(-86_400 * 3), duration: 1500, rating: .someThinking, ref: "Sunday #48", note: ""))
        entries.append(SolveEntry(type: "Sudoku", date: now.addingTimeInterval(-86_400 * 5), duration: 430, rating: nil, ref: "", note: ""))
        return JournalData(lastType: "Murdoku", entries: entries)
    }
}
