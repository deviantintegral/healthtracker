import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The daily calorie goal. The field shows today's goal and saves a changed
/// value when it loses focus, when it's submitted (Return) and when Settings
/// closes; there's no Save button. A save sets the goal from today; earlier
/// days keep the goal they had.
struct GoalSettingsSection: View {
    /// The weight-goal status (loaded by `WeightGoalSettingsSection`), for the
    /// pace warning; without it only the floor warning shows.
    let status: WeightGoalStatus?
    /// Off in the welcome, where there are no past days to speak of.
    var showsFooter = true

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    /// The welcome's, so its Skip can ask before a typed goal is lost; `nil`
    /// in Settings.
    @Environment(UnsavedFields.self) private var unsavedFields: UnsavedFields?
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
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
            // On the row, not the Section: a Section's modifiers apply to its
            // header and footer too, which on iPhone scroll in and out while
            // the field is edited.
            .onSubmit {
                save()
                #if os(macOS)
                // Return ends editing, so Edit > Undo is Undo Set Goal rather
                // than the field's own typing undo.
                focused = false
                #endif
            }
            .onChange(of: focused) { save() }
            .onDisappear(perform: save)
            .reportsUnsavedField(.dailyGoal, isUnsaved: hasUnsavedGoal, isFocused: focused, save: save)
            .onAppear(perform: showTodaysGoal)
            // Undo, sync or another window changed today's goal: show it, unless
            // the user is typing a different number. Closing Settings then can't
            // write the old number back.
            .onChange(of: todaysGoal) {
                // This section's own save already shows its value.
                guard displayed(todaysGoal) != shownValue else { return }
                if !focused || goalValue == shownValue { showTodaysGoal() }
            }
            // Choosing a unit moves focus first, which saves what was typed.
            .onChange(of: energyUnit) { showTodaysGoal() }

            // For the goal in the field, as it's typed. Warnings never block saving.
            if !warnings.isEmpty {
                CalorieGoalWarningRow(warnings: warnings, energyUnit: energyUnit, weightUnit: weightUnit)
                    .accessibilityIdentifier("dailyGoal.warning")
            }
        } header: {
            Text("Daily Calorie Goal")
                .accessibilityIdentifier("dailyGoal.header")
        } footer: {
            if showsFooter {
                Text("A new goal applies from today. Past days keep the goal they had.")
            }
        }
    }

    /// Today's goal in kcal, from `goals`, so the view updates when it
    /// changes.
    private var todaysGoal: Double? {
        CalorieGoalSelector.goal(for: .today, in: goals.map(\.record))?.kilocalories
    }

    /// The floor warning, and the pace warning when maintenance is known, for
    /// the goal in the field (today's goal when it's empty).
    private var warnings: [CalorieGoalWarning] {
        let kilocalories: Double
        if let goalValue, goalValue > 0 {
            kilocalories = energyUnit.kilocalories(from: goalValue)
        } else if let todaysGoal {
            kilocalories = todaysGoal
        } else {
            return []
        }
        return CalorieGoalWarning.warnings(
            forGoal: kilocalories,
            maintenance: status?.maintenance.estimate,
            trendKilograms: status?.trendKilograms,
            sex: status?.sex ?? .notSet
        )
    }

    /// Fills the field with today's goal as displayed: in the energy unit,
    /// rounded to whole numbers like the field.
    private func showTodaysGoal() {
        let shown = displayed(todaysGoal)
        shownValue = shown
        goalValue = shown
    }

    /// A goal in kcal as the field shows it.
    private func displayed(_ kilocalories: Double?) -> Double? {
        kilocalories.map { energyUnit.value(fromKilocalories: $0).rounded() }
    }

    /// Whether the field holds a goal `save` would write: above zero and not
    /// what the field showed.
    private var hasUnsavedGoal: Bool {
        guard let goalValue, goalValue > 0 else { return false }
        return goalValue != shownValue
    }

    /// Saves the typed goal when it's above zero and differs from what the
    /// field showed. Anything else saves nothing and puts the field back.
    /// Saves nothing while the welcome's Skip asks, or after it's confirmed.
    private func save() {
        guard unsavedFields?.savesFields ?? true else { return }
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

/// Every daily calorie goal and the day it applied from, newest first: the
/// last section of My Goals, so a long history never pushes the goals down.
/// A goal set with Use This Goal says "From your weight goal" under its date.
struct GoalHistorySection: View {
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(CalorieGoal.history) private var goals: [CalorieGoal]

    var body: some View {
        if !goals.isEmpty {
            Section("Goal History") {
                ForEach(goals) { goal in
                    LabeledContent {
                        Text(energyUnit.format(kilocalories: goal.kilocalories))
                    } label: {
                        Text(goal.effectiveFrom.formatted(Date.FormatStyle(
                            date: .abbreviated,
                            time: .omitted,
                            timeZone: TimeZone(identifier: goal.timeZoneIdentifier) ?? .current
                        )))
                        if let caption = goal.source.caption {
                            Text(caption)
                        }
                    }
                    // One element, so the caption is read with its row and
                    // each goal stays one `goal-history-row`.
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("goal-history-row")
                }
            }
        }
    }
}

extension CalorieGoalSource {
    /// The line under a daily goal that says where it came from: "From your
    /// weight goal" for a goal set with Use This Goal, nothing for one
    /// entered by hand. Today's Daily Goal row and Goal History both use it.
    var caption: String? {
        switch self {
        case .entered: nil
        case .weightGoal: String(localized: "From your weight goal")
        }
    }
}
