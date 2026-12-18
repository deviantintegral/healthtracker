import HealthCore
import SwiftUI

/// Today's calories, then each of today's meals with its foods. With a
/// goal the calories are a ring gauge of what's left or over, with the
/// eaten and goal figures on one line below; without one, Eaten is the
/// figure. With no snapshot, or one from an earlier day, the page says it
/// is waiting for the iPhone instead. Read-only: meals are edited on the
/// iPhone.
struct TodayGlance: View {
    @Environment(WatchSession.self) private var session

    var body: some View {
        // Redrawn each minute, so yesterday's totals don't stay up past
        // midnight.
        TimelineView(.everyMinute) { context in
            let state = WatchGlanceState(snapshot: session.snapshot, now: context.date, timeZone: .current)
            if state == .current, let snapshot = session.snapshot {
                content(snapshot)
            } else {
                OpenOnIPhoneView(state: state)
            }
        }
        .navigationTitle("Today")
    }

    private func content(_ snapshot: WatchSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                let complication = WatchComplication(snapshot: snapshot)
                if let fraction = complication.gaugeFraction {
                    Gauge(value: fraction) {
                        Text(complication.label)
                    } currentValueLabel: {
                        VStack(spacing: 0) {
                            Text(complication.shortValue)
                                .font(.system(.title2, design: .rounded).bold())
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                            Text(complication.caption)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .padding(.horizontal, 16)
                    }
                    .gaugeStyle(TodayRingGaugeStyle())
                    .tint(complication.isOver ? .orange : .green)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(complication.accessibilityLabel)
                    .accessibilityIdentifier("watch-remaining")
                    if let detail = complication.detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            // The gauge's label already reads both figures.
                            .accessibilityHidden(true)
                            .accessibilityIdentifier("watch-eaten")
                    }
                } else {
                    figure("Eaten", WatchGlanceText.energy(snapshot.eatenKilocalories, unit: snapshot.energyUnit), prominent: true)
                        .accessibilityIdentifier("watch-eaten")
                    Text("Set a calorie goal on your iPhone to see what’s left.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Divider()
                if snapshot.meals.isEmpty {
                    Text("Nothing logged yet today.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("watch-no-meals")
                } else {
                    ForEach(snapshot.meals) { meal in
                        mealSection(meal, unit: snapshot.energyUnit)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A meal's type, time and energy, then its foods.
    private func mealSection(_ meal: WatchSnapshot.Meal, unit: EnergyUnit) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            VStack(alignment: .leading, spacing: 0) {
                Text(meal.mealType.name)
                    .font(.headline)
                Text("\(meal.time.formatted(date: .omitted, time: .shortened)) · \(WatchGlanceText.energy(meal.kilocalories, unit: unit))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            ForEach(Array(meal.entries.enumerated()), id: \.offset) { _, entry in
                HStack(alignment: .firstTextBaseline) {
                    Text(entry.name)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Text(WatchGlanceText.energy(entry.kilocalories, unit: unit))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.footnote)
                .accessibilityElement(children: .combine)
            }
            if meal.omittedEntryCount > 0 {
                Text("and \(meal.omittedEntryCount) more")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
        .accessibilityIdentifier("watch-meal-\(meal.mealType.rawValue)")
    }

    private func figure(_ label: String, _ value: String, prominent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(value)
                .font(prominent ? .title2.bold() : .headline)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

/// A ring sized for the page (the system accessory styles are
/// complication-sized): a faint track, the tint filled clockwise from the
/// top, and the current value label in the middle.
private struct TodayRingGaugeStyle: GaugeStyle {
    private let diameter: CGFloat = 96
    private let lineWidth: CGFloat = 10

    func makeBody(configuration: Configuration) -> some View {
        ZStack {
            Circle()
                .stroke(.tint.opacity(0.25), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: configuration.value)
                .stroke(.tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if let valueLabel = configuration.currentValueLabel {
                valueLabel
            }
        }
        .frame(width: diameter, height: diameter)
        .padding(lineWidth / 2)
    }
}
