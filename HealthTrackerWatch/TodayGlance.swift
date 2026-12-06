import HealthCore
import SwiftUI

/// Today's calories (eaten, the goal, and what's left or over), then each
/// of today's meals with its foods. Read-only: meals are edited on the
/// iPhone.
struct TodayGlance: View {
    @Environment(WatchSession.self) private var session

    var body: some View {
        // Redrawn each minute, so yesterday's totals don't stay up past
        // midnight.
        TimelineView(.everyMinute) { context in
            if let snapshot = session.snapshot, !snapshot.isStale(now: context.date, timeZone: .current) {
                content(snapshot)
            } else {
                OpenOnIPhoneView()
            }
        }
        .navigationTitle("Today")
    }

    private func content(_ snapshot: WatchSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let remaining = WatchGlanceText.remaining(snapshot.remaining, unit: snapshot.energyUnit) {
                    figure(remaining.label, remaining.value, prominent: true)
                        .accessibilityIdentifier("watch-remaining")
                }
                figure("Eaten", WatchGlanceText.energy(snapshot.eatenKilocalories, unit: snapshot.energyUnit), prominent: snapshot.goalKilocalories == nil)
                    .accessibilityIdentifier("watch-eaten")
                if let goal = snapshot.goalKilocalories {
                    figure("Goal", WatchGlanceText.energy(goal, unit: snapshot.energyUnit), prominent: false)
                } else {
                    Text("Set a calorie goal on your iPhone to see what's left.")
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
