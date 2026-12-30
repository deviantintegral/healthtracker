import Foundation
import HealthCore
import SwiftData

/// Builds the Calories widget's snapshot. The app's `WidgetUpdater` writes it
/// where the widget can read it.
public enum WidgetSnapshotStore {
    /// Today's figures, from the same `DaySummary` as the Today screen and
    /// the watch. It only reads.
    public static func snapshot(
        now: Date = .now,
        timeZone: TimeZone = .current,
        energyUnit: EnergyUnit,
        in context: ModelContext
    ) throws -> WidgetSnapshot {
        let summary = try DaySummary.load(day: LoggedDay(date: now, timeZone: timeZone), in: context)
        return WidgetSnapshot(
            day: summary.day,
            eatenKilocalories: summary.eatenKilocalories,
            goalKilocalories: summary.goalKilocalories,
            remaining: summary.remaining,
            nutrition: summary.nutrition,
            hasEntries: !summary.entries.isEmpty,
            energyUnit: energyUnit,
            createdAt: now
        )
    }
}
