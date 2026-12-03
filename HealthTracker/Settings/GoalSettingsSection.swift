import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The daily calorie goal. Saving creates a goal effective today; earlier
/// days keep the goal they had.
struct GoalSettingsSection: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]

    @State private var goalValue: Double?

    var body: some View {
        Section {
            LabeledContent("Daily Goal") {
                HStack {
                    NumberField(title: "Goal", value: $goalValue, maximumFractionDigits: 0)
                        .accessibilityIdentifier("goal-value")
                    Text(energyUnit.rawValue)
                        .foregroundStyle(.secondary)
                }
            }
            Button("Save Goal", action: save)
                .disabled(goalValue == nil || (goalValue ?? 0) <= 0)
                .accessibilityIdentifier("goal-save")
        } header: {
            Text("Calorie Goal")
        } footer: {
            Text("A new goal applies from today. Past days keep the goal they had.")
        }

        if !goals.isEmpty {
            Section("Goal History") {
                ForEach(goals) { goal in
                    LabeledContent(
                        goal.effectiveFrom.formatted(Date.FormatStyle(
                            date: .abbreviated,
                            time: .omitted,
                            timeZone: TimeZone(identifier: goal.timeZoneIdentifier) ?? .current
                        )),
                        value: energyUnit.format(kilocalories: goal.kilocalories)
                    )
                }
            }
        }
    }

    private func save() {
        guard let goalValue, goalValue > 0 else { return }
        let today = LoggedDay(date: .now, timeZone: .current)
        modelContext.edit(undoManager: undoManager) {
            _ = try? CalorieGoal.set(kilocalories: energyUnit.kilocalories(from: goalValue), from: today, in: modelContext)
        }
        self.goalValue = nil
    }
}
