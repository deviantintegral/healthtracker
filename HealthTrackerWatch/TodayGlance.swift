import HealthCore
import SwiftUI

/// Today's calories: eaten, the goal, and what's left or over.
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
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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
