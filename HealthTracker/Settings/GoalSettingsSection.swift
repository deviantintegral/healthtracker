import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The daily calorie goal. The field shows today's goal and saves a changed
/// value when it loses focus, when it's submitted (Return) and when Settings
/// closes; there's no Save button. A save sets the goal from today; earlier
/// days keep the goal they had.
struct GoalSettingsSection: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]

    @State private var goalValue: Double?
    /// The value the field was last filled with or saved, as displayed (in
    /// the energy unit, rounded). Only a different value is saved, so the
    /// rounding of a kJ goal, or a second save trigger, writes nothing.
    @State private var shownValue: Double?
    @FocusState private var focused: Bool

    var body: some View {
        Section {
            LabeledContent("Daily Goal") {
                HStack {
                    NumberField(title: "Goal", value: $goalValue, maximumFractionDigits: 0)
                        .focused($focused)
                        .accessibilityIdentifier("goal-value")
                    Text(energyUnit.rawValue)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Calorie Goal")
        } footer: {
            Text("A new goal applies from today. Past days keep the goal they had.")
        }
        .commitsOnSubmitOrFocusChange(focused, perform: save)
        .onAppear(perform: showTodaysGoal)
        // Undo, sync or another window changed today's goal, or the unit
        // changed: show it, unless the user is typing. Closing Settings then
        // can't write the old number back.
        .onChange(of: todaysGoal) {
            if !focused { showTodaysGoal() }
        }
        .onChange(of: energyUnit) {
            if !focused { showTodaysGoal() }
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
                    .accessibilityIdentifier("goal-history-row")
                }
            }
        }
    }

    /// Today's goal in kcal, from `goals`, so the view updates when it
    /// changes.
    private var todaysGoal: Double? {
        CalorieGoalSelector.goal(for: .today, in: goals.map(\.record))?.kilocalories
    }

    /// Fills the field with today's goal as displayed: in the energy unit,
    /// rounded to whole numbers like the field.
    private func showTodaysGoal() {
        let shown = todaysGoal.map { energyUnit.value(fromKilocalories: $0).rounded() }
        shownValue = shown
        goalValue = shown
    }

    /// Saves the typed goal when it's above zero and differs from what the
    /// field showed. Anything else saves nothing and puts the field back.
    private func save() {
        guard let goalValue, goalValue > 0 else {
            goalValue = shownValue
            return
        }
        guard goalValue != shownValue else { return }
        let today = LoggedDay.today
        modelContext.edit(undoManager: undoManager) {
            _ = try? CalorieGoal.set(kilocalories: energyUnit.kilocalories(from: goalValue), from: today, in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Set Goal"))
        shownValue = goalValue
    }
}
