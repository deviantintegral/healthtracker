import Foundation

/// What the watch's Today page has to show. With no snapshot, or one from
/// an earlier day (its totals aren't today's), the page says it is waiting
/// and how to fix that, instead of showing numbers that would mislead.
public enum WatchGlanceState: Hashable, Sendable {
    /// The iPhone has never sent anything.
    case noSnapshot
    /// The snapshot is an earlier day's (`WatchSnapshot.isStale`).
    case waitingForToday
    case current

    public init(snapshot: WatchSnapshot?, now: Date, timeZone: TimeZone) {
        guard let snapshot else {
            self = .noSnapshot
            return
        }
        self = snapshot.isStale(now: now, timeZone: timeZone) ? .waitingForToday : .current
    }

    /// The waiting view's title; `nil` when current.
    public var title: String? {
        switch self {
        case .noSnapshot: "Waiting for Your iPhone"
        case .waitingForToday: "Waiting for Today’s Calories"
        case .current: nil
        }
    }

    /// The waiting view's explanation; `nil` when current.
    public var message: String? {
        switch self {
        case .noSnapshot: "Open HealthTracker on your iPhone to send your calories and foods to your watch."
        case .waitingForToday: "Open HealthTracker on your iPhone to update them. You can still log food and weight."
        case .current: nil
        }
    }
}
