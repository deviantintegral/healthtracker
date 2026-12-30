import HealthCore
import SwiftUI
import WidgetKit

/// The Calories widget in one family. It lays out what HealthCore's
/// `WidgetCalories` says and decides nothing. The family is a parameter, not
/// read from the environment, so `CaloriesWidgetViewTests` can render each.
///
/// Every figure, and the ring, is privacy-sensitive: the system can hide them
/// while the rest stays.
struct CaloriesWidgetView: View {
    let calories: WidgetCalories
    let family: WidgetFamily
    @Environment(\.redactionReasons) private var redactionReasons

    private var figures: WatchComplication { calories.figures }
    private var hasFigures: Bool { calories.state == .current }
    private var tint: Color { figures.isOver ? .orange : .green }

    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
    }

    /// Hidden figures aren't read out either.
    private var accessibilityLabel: String {
        redactionReasons.contains(.privacy)
            ? WidgetCalories.hiddenAccessibilityLabel
            : calories.accessibilityLabel(includingDetails: family == .systemMedium || family == .systemSmall)
    }

    @ViewBuilder
    private var content: some View {
        #if os(iOS)
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: Text(calories.inline).privacySensitive(hasFigures)
        case .systemMedium: medium
        default: small
        }
        #else
        if family == .systemMedium { medium } else { small }
        #endif
    }

    // MARK: Home Screen and desktop

    @ViewBuilder
    private var small: some View {
        if calories.message == nil {
            day
        } else {
            waiting
        }
    }

    @ViewBuilder
    private var medium: some View {
        if calories.message == nil {
            HStack(spacing: 20) {
                day
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(calories.macros) { macro in
                        HStack(alignment: .firstTextBaseline) {
                            Text(macro.name)
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            Text(macro.value)
                                .fontWeight(.medium)
                                .monospacedDigit()
                                .privacySensitive()
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
            }
        } else {
            waiting
        }
    }

    /// The ring around what is left, eaten of the goal, and when that was.
    /// Without a goal there is no ring, as on the watch.
    private var day: some View {
        VStack(spacing: 4) {
            if let fraction = figures.gaugeFraction {
                ZStack {
                    Circle()
                        .stroke(.quaternary, lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(tint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .widgetAccentable()
                        .privacySensitive()
                    figureWithCaption
                        .padding(.horizontal, 12)
                }
                .padding(4)
            } else {
                Spacer(minLength: 0)
                figureWithCaption
                Spacer(minLength: 0)
            }
            Group {
                // Without a goal the figure has no line that names its unit.
                if let detail = hasFigures ? (figures.detail ?? figures.inline) : nil {
                    Text(detail)
                        .privacySensitive()
                }
                if let asOf = calories.asOf {
                    Text(asOf)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption2)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var figureWithCaption: some View {
        VStack(spacing: -2) {
            Text(figures.shortValue)
                .font(.system(.title2, design: .rounded, weight: .semibold))
                .privacySensitive(hasFigures)
            // "left", "over" or "eaten": colour isn't the only sign of over.
            Text(hasFigures ? figures.caption : calories.title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .privacySensitive(hasFigures)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }

    private var waiting: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(calories.title)
                .font(.headline)
            if let message = calories.message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: Lock Screen

    #if os(iOS)
    @ViewBuilder
    private var circular: some View {
        if let fraction = figures.gaugeFraction {
            Gauge(value: fraction) {
                Text(figures.label)
            } currentValueLabel: {
                circularFigure
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .widgetAccentable()
            .privacySensitive()
        } else {
            ZStack {
                AccessoryWidgetBackground()
                circularFigure
                    .privacySensitive(hasFigures)
            }
        }
    }

    private var circularFigure: some View {
        VStack(spacing: -2) {
            Text(figures.shortValue)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .minimumScaleFactor(0.5)
            if hasFigures {
                Text(figures.caption)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 2)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            // "Waiting for Today's Calories" doesn't fit beside its message.
            Text(hasFigures ? figures.title : "Calories")
                .font(.headline)
                .widgetAccentable()
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .privacySensitive(hasFigures)
            if let detail = hasFigures ? figures.detail : calories.message {
                Text(detail)
                    .font(.caption)
                    .minimumScaleFactor(0.7)
                    .lineLimit(hasFigures ? 1 : 2)
                    .privacySensitive(hasFigures)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    #endif
}
