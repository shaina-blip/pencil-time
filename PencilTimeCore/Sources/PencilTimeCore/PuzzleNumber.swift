import Foundation

/// "Next puzzle" numbering. Mirrors the prototype's rule exactly:
/// the reference must *end* in a number introduced by `#`, `puzzle ` or `No.`,
/// or be a bare number. Anything else is ambiguous, so we return `nil`
/// rather than invent a number. Zero padding is preserved ("#007" → "#008").
public enum PuzzleNumber {
    private static let labelled = try! NSRegularExpression(
        pattern: #"^(.*(?:#\s*|\bpuzzle\s+|\bno\.\s*))(\d{1,14})$"#,
        options: [.caseInsensitive])
    private static let bare = try! NSRegularExpression(pattern: #"^()(\d{1,14})$"#)

    public static func next(after ref: String) -> String? {
        let ref = ref.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ref.isEmpty else { return nil }
        let range = NSRange(ref.startIndex..., in: ref)
        guard let match = labelled.firstMatch(in: ref, range: range) ?? bare.firstMatch(in: ref, range: range),
              let prefixRange = Range(match.range(at: 1), in: ref),
              let numberRange = Range(match.range(at: 2), in: ref),
              let number = Int(ref[numberRange]) else { return nil }
        let digits = ref[numberRange].count
        var next = String(number + 1)
        if next.count < digits { next = String(repeating: "0", count: digits - next.count) + next }
        return String(ref[prefixRange]) + next
    }
}
