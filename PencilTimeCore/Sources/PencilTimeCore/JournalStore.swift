import Foundation

/// Saves everything to one JSON file on the device. No account, no network.
public final class JournalStore {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// `Application Support/PencilTime/journal.json`
    public static func defaultURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("PencilTime", isDirectory: true).appendingPathComponent("journal.json")
    }

    public func load() -> JournalData {
        guard let raw = try? Data(contentsOf: url) else { return JournalData() }
        do {
            return try Self.decoder.decode(JournalData.self, from: raw)
        } catch {
            // Never silently lose a journal: keep the unreadable file beside the new one.
            let backup = url.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: url, to: backup)
            return JournalData()
        }
    }

    public func save(_ data: JournalData) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let raw = try Self.encoder.encode(data)
        try raw.write(to: url, options: [.atomic])
    }

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .millisecondsSince1970
        e.outputFormatting = [.sortedKeys]
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        return d
    }()
}
