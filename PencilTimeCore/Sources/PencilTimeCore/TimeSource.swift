import Foundation

/// Injectable clock so timer logic can be tested without waiting.
/// (Named `TimeSource` to avoid clashing with Swift's own `Clock` protocol.)
public protocol TimeSource: AnyObject {
    var now: Date { get }
}

public final class SystemTimeSource: TimeSource {
    public init() {}
    public var now: Date { Date() }
}

/// A clock you move by hand. Used in tests and previews.
public final class ManualTimeSource: TimeSource {
    public var now: Date
    public init(_ start: Date = Date(timeIntervalSince1970: 1_800_000_000)) { now = start }
    public func advance(_ seconds: TimeInterval) { now = now.addingTimeInterval(seconds) }
}
