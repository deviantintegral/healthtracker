import HealthCore
import SwiftUI
import WidgetKit

/// One timeline entry: what the widget shows, which HealthCore works out
/// from the app's latest snapshot.
struct CaloriesEntry: TimelineEntry {
    let date: Date
    let calories: WidgetCalories
}

/// Reads the App Group file. HealthCore's `WidgetTimeline` decides what is
/// shown until the app writes again and reloads the widget.
struct CaloriesProvider: TimelineProvider {
    func placeholder(in context: Context) -> CaloriesEntry {
        CaloriesEntry(date: .now, calories: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (CaloriesEntry) -> Void) {
        let now = Date.now
        let saved = WidgetSnapshotFile.load()
        var calories = WidgetCalories(snapshot: saved, now: now, timeZone: .current)
        // The widget gallery shows invented figures when there are none.
        if context.isPreview, calories.state != .current {
            let sample = WidgetSnapshot.sample(now: now, timeZone: .current, energyUnit: saved?.energyUnit ?? .kilocalories)
            calories = WidgetCalories(snapshot: sample, now: now, timeZone: .current)
        }
        completion(CaloriesEntry(date: now, calories: calories))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CaloriesEntry>) -> Void) {
        let timeline = WidgetTimeline(snapshot: WidgetSnapshotFile.load(), now: .now, timeZone: .current)
        completion(Timeline(
            entries: timeline.entries.map { CaloriesEntry(date: $0.date, calories: $0.calories) },
            policy: .after(timeline.refresh)
        ))
    }
}

struct CaloriesWidget: Widget {
    private static var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
        #else
        [.systemSmall, .systemMedium]
        #endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshotFile.widgetKind, provider: CaloriesProvider()) { entry in
            CaloriesEntryView(entry: entry)
        }
        .configurationDisplayName("Calories")
        .description("Calories left today, or eaten when there is no goal.")
        .supportedFamilies(Self.families)
    }
}

private struct CaloriesEntryView: View {
    let entry: CaloriesEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        CaloriesWidgetView(calories: entry.calories, family: family)
            .widgetURL(WidgetLink.today)
            .containerBackground(.fill.tertiary, for: .widget)
    }
}

#Preview("Small", as: .systemSmall) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, calories: WidgetCalories(snapshot: .sample(now: .now, timeZone: .current), now: .now, timeZone: .current))
    CaloriesEntry(date: .now, calories: WidgetCalories(snapshot: nil, now: .now, timeZone: .current))
}

#Preview("Medium", as: .systemMedium) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, calories: WidgetCalories(snapshot: .sample(now: .now, timeZone: .current), now: .now, timeZone: .current))
    CaloriesEntry(date: .now, calories: .placeholder)
}

#if os(iOS)
#Preview("Circular", as: .accessoryCircular) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, calories: WidgetCalories(snapshot: .sample(now: .now, timeZone: .current), now: .now, timeZone: .current))
}

#Preview("Rectangular", as: .accessoryRectangular) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, calories: WidgetCalories(snapshot: .sample(now: .now, timeZone: .current), now: .now, timeZone: .current))
}

#Preview("Inline", as: .accessoryInline) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, calories: WidgetCalories(snapshot: .sample(now: .now, timeZone: .current), now: .now, timeZone: .current))
}
#endif
