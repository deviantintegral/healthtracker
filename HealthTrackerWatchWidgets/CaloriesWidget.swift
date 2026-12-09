import HealthCore
import SwiftUI
import WidgetKit

/// One timeline entry: what the complication draws, which `HealthCore` works
/// out from the latest snapshot. The views only lay it out.
struct CaloriesEntry: TimelineEntry {
    let date: Date
    let complication: WatchComplication
}

/// Reads the App Group snapshot file. It returns one entry and never
/// refreshes on its own: the watch app reloads the timelines when a new
/// snapshot arrives.
struct CaloriesProvider: TimelineProvider {
    func placeholder(in context: Context) -> CaloriesEntry {
        CaloriesEntry(date: .now, complication: WatchComplication(snapshot: nil))
    }

    func getSnapshot(in context: Context, completion: @escaping (CaloriesEntry) -> Void) {
        completion(Self.entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CaloriesEntry>) -> Void) {
        completion(Timeline(entries: [Self.entry()], policy: .never))
    }

    private static func entry() -> CaloriesEntry {
        CaloriesEntry(date: .now, complication: WatchComplication(snapshot: WatchSnapshotFile.load()))
    }
}

struct CaloriesWidget: Widget {
    /// Stable: users' watch faces refer to it.
    static let kind = "Calories"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: CaloriesProvider()) { entry in
            CaloriesComplicationView(complication: entry.complication)
                .widgetURL(WatchSnapshotFile.todayURL)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Calories")
        .description("Calories left today, or eaten when there is no goal.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCorner,
        ])
    }
}

struct CaloriesComplicationView: View {
    let complication: WatchComplication
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(complication.accessibilityLabel)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular:
            circular
        case .accessoryRectangular:
            rectangular
        case .accessoryCorner:
            corner
        default:
            Text(complication.inline)
        }
    }

    /// The ring fills as the day's allowance is eaten (full when over), with
    /// what is left in the middle. Without a goal there is no ring: the
    /// eaten figure alone.
    @ViewBuilder
    private var circular: some View {
        if let fraction = complication.gaugeFraction {
            Gauge(value: fraction) {
                Text(complication.label)
            } currentValueLabel: {
                Text(complication.shortValue)
                    .minimumScaleFactor(0.5)
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(complication.isOver ? .orange : .green)
            .widgetAccentable()
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Text(complication.shortValue)
                        .font(.headline)
                        .minimumScaleFactor(0.5)
                        .widgetAccentable()
                    Text(complication.label)
                        .font(.caption2)
                }
            }
        }
    }

    /// "Left 820 kcal", then "1,180 eaten · 2,000 goal". Without a goal only
    /// the eaten line, and with no data a dash.
    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(complication.title)
                .font(.headline)
                .foregroundStyle(complication.isOver ? Color.orange : Color.primary)
                .widgetAccentable()
                .minimumScaleFactor(0.7)
            if let detail = complication.detail {
                Text(detail)
                    .font(.caption)
                    .minimumScaleFactor(0.7)
            }
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The number on the curve, with the gauge along the edge. Without a
    /// goal the edge carries the label instead.
    private var corner: some View {
        Text(complication.shortValue)
            .widgetCurvesContent()
            .widgetAccentable()
            .widgetLabel {
                if let fraction = complication.gaugeFraction {
                    Gauge(value: fraction) {
                        Text(complication.label)
                    }
                    .tint(complication.isOver ? .orange : .green)
                } else {
                    Text(complication.label)
                }
            }
    }
}

#Preview("Circular", as: .accessoryCircular) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, complication: WatchComplication(snapshot: nil))
}

#Preview("Rectangular", as: .accessoryRectangular) {
    CaloriesWidget()
} timeline: {
    CaloriesEntry(date: .now, complication: WatchComplication(snapshot: nil))
}
