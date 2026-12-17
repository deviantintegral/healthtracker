import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The weight goal: a goal weight with an optional target date. Like the
/// Daily Goal field, a changed goal weight saves when the field loses focus,
/// when it's submitted (Return) and when Settings closes; the date toggle and
/// picker save as they change.
/// This section is the input and the only loader of the status;
/// `WeightGoalResultSection` draws the result. The rules live in HealthCore
/// (`WeightGoalPlanner`) and the loader in HealthStore (`WeightGoalStatus`).
struct WeightGoalSettingsSection: View {
    /// What the planner works out, shared with the Daily Goal warnings.
    /// Reloaded here whenever the data behind it changes.
    @Binding var status: WeightGoalStatus?
    /// Called after Clear Weight Goal with its Undo banner (iOS), for a host
    /// that shows one (My Goals). The welcome passes none.
    var onClear: ((UndoOffer?) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
    // Everything the status reads, so it's recomputed when any of it changes.
    @Query(sort: [SortDescriptor(\WeightGoal.updatedAt, order: .reverse), SortDescriptor(\WeightGoal.createdAt)])
    private var weightGoals: [WeightGoal]
    @Query private var profiles: [UserProfile]
    // Food and Active Energy only from the learning window (as Trends scopes
    // its range); weights all, because the trend smooths every weigh-in.
    @Query private var meals: [Meal]
    @Query private var entries: [FoodEntry]
    @Query private var activities: [DailyActivity]
    @Query private var weights: [WeightEntry]

    init(status: Binding<WeightGoalStatus?>, onClear: ((UndoOffer?) -> Void)? = nil) {
        _status = status
        self.onClear = onClear
        let today = LoggedDay(date: .now, timeZone: .current)
        let since = today.adding(days: -GoalConstants.learningWindowDays).start(in: .current)
            .addingTimeInterval(-DayWindowSlack.seconds)
        _meals = Query(filter: #Predicate<Meal> { $0.timestamp >= since })
        _entries = Query(filter: #Predicate<FoodEntry> { $0.createdAt >= since })
        _activities = Query(filter: #Predicate<DailyActivity> { $0.day >= since })
    }
    @Query private var calorieGoals: [CalorieGoal]

    @State private var goalValue: Double?
    /// The goal weight the field was last filled with or saved, as displayed
    /// (in the weight unit, rounded). Only a different value is saved as a
    /// new goal weight, so a kg/lb round trip never resets the start weight.
    @State private var shownValue: Double?
    @State private var hasDate = false
    @State private var date = Self.defaultDate
    @FocusState private var focused: Bool

    var body: some View {
        Section {
            LabeledContent("Goal Weight") {
                HStack {
                    NumberField(title: "Goal Weight", value: $goalValue, maximumFractionDigits: 1)
                        .focused($focused)
                        .accessibilityIdentifier("weightGoal.goalField")
                    Text(weightUnit.rawValue)
                        .foregroundStyle(.secondary)
                }
            }
            // On the row, not the Section: a Section's modifiers apply to its
            // header and footer too.
            .onSubmit {
                save()
                #if os(macOS)
                // Return ends editing, so Edit > Undo is Undo Set Weight Goal
                // rather than the field's own typing undo.
                focused = false
                #endif
            }
            .onChange(of: focused) { save() }
            .onDisappear(perform: save)
            .onAppear(perform: showSavedGoal)
            // Undo, sync or another window changed the goal: show it, unless
            // the user is typing a different number. Closing Settings then
            // can't write the old number back.
            .onChange(of: savedGoal) {
                guard displayed(savedGoal?.kilograms) != shownValue || savedGoal?.targetDay != targetDay else { return }
                if !focused || goalValue == shownValue { showSavedGoal() }
            }
            // Choosing a unit moves focus first, which saves what was typed.
            .onChange(of: weightUnit) { showSavedGoal() }
            // Recompute when what the plan reads changes. A burst of changes
            // (a Health import, an iCloud catch-up) cancels the pending
            // reload, so it runs once the burst settles.
            .task(id: changeToken) {
                if status != nil {
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                }
                status = try? WeightGoalStatus.load(today: .today, in: modelContext)
            }

            Toggle("Target Date", isOn: $hasDate)
                .accessibilityIdentifier("weightGoal.targetDateToggle")
                .onChange(of: hasDate) { save() }
            if hasDate {
                DatePicker("Date", selection: $date, in: dateRange, displayedComponents: .date)
                    .accessibilityIdentifier("weightGoal.datePicker")
                    .onChange(of: date) { save() }
            }
            if savedGoal != nil {
                Button("Clear Weight Goal", role: .destructive, action: clear)
                    .accessibilityIdentifier("weightGoal.clear")
            }
        } header: {
            Text("Weight Goal")
        } footer: {
            if savedGoal == nil {
                Text("Set a goal weight to see the daily goal that reaches it. Add a target date to get a recommended goal.")
            }
        }
    }

    // MARK: - Saving

    /// The stored goal, from `weightGoals`, so the view updates when it
    /// changes.
    private var savedGoal: SavedGoal? {
        weightGoals.first.map { SavedGoal(kilograms: $0.goalKilograms, targetDay: $0.targetLoggedDay) }
    }

    private struct SavedGoal: Equatable {
        let kilograms: Double
        let targetDay: LoggedDay?
    }

    /// The target day as the toggle and picker show it.
    private var targetDay: LoggedDay? {
        hasDate ? LoggedDay(date: date, timeZone: .current) : nil
    }

    /// A target date offered when the toggle is switched on: about 3 months out.
    private static var defaultDate: Date {
        LoggedDay.today.adding(days: 90).start(in: .current)
    }

    /// From tomorrow on. A target date that has already passed stays
    /// selectable, so showing it doesn't change it.
    private var dateRange: PartialRangeFrom<Date> {
        let tomorrow = LoggedDay.today.adding(days: 1).start(in: .current)
        return min(tomorrow, date)...
    }

    /// Fills the fields with the stored goal: the goal weight as displayed
    /// (in the weight unit, rounded like the field) and the target date.
    private func showSavedGoal() {
        let shown = displayed(savedGoal?.kilograms)
        shownValue = shown
        goalValue = shown
        if let day = savedGoal?.targetDay {
            hasDate = true
            date = day.start(in: .current)
        } else {
            hasDate = false
        }
    }

    /// A goal weight in kg as the field shows it.
    private func displayed(_ kilograms: Double?) -> Double? {
        kilograms.map { (weightUnit.value(fromKilograms: $0) * 10).rounded() / 10 }
    }

    /// Saves the typed goal weight and target date when they're a goal above
    /// zero that differs from the stored one. Anything else saves nothing and
    /// puts the field back. An unchanged goal weight keeps its stored kg
    /// (not the rounded, converted number), so only a real change resets
    /// the start weight.
    private func save() {
        guard let goalValue, goalValue > 0 else {
            goalValue = shownValue
            return
        }
        let saved = savedGoal
        let kilograms = goalValue == shownValue
            ? saved?.kilograms ?? weightUnit.kilograms(from: goalValue)
            : weightUnit.kilograms(from: goalValue)
        let target = targetDay
        if let saved, abs(saved.kilograms - kilograms) < 0.001, saved.targetDay == target { return }
        let trend = status?.trendKilograms
        modelContext.edit(undoManager: undoManager) {
            _ = try? WeightGoal.set(goalKilograms: kilograms, trendKilograms: trend, targetDay: target, in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Set Weight Goal"))
        shownValue = goalValue
    }

    private func clear() {
        modelContext.edit(undoManager: undoManager) {
            try? WeightGoal.clear(in: modelContext)
        }
        if let onClear {
            onClear(UndoOffer.after(
                actionName: String(localized: "Clear Weight Goal"),
                message: String(localized: "Cleared Weight Goal"),
                undoManager: undoManager,
                systemImage: "xmark.circle"
            ))
        } else {
            // No banner here (the welcome), so nothing to announce.
            undoManager?.setActionName(String(localized: "Clear Weight Goal"))
        }
        goalValue = nil
        shownValue = nil
        hasDate = false
    }

    // MARK: - Observing

    /// Changes whenever something the plan reads changes: the goal, the
    /// profile, or (through `TrendLoader.changeToken`) meals, entries,
    /// Active Energy, weights and calorie goals.
    private var changeToken: Int {
        var token = TrendLoader.changeToken(meals: meals, entries: entries, activities: activities, weights: weights, goals: calorieGoals)
        for goal in weightGoals {
            var hasher = Hasher()
            hasher.combine(goal.persistentModelID)
            hasher.combine(goal.goalKilograms)
            hasher.combine(goal.startKilograms)
            hasher.combine(goal.targetDay)
            hasher.combine(goal.updatedAt)
            token = token &+ hasher.finalize()
        }
        for profile in profiles {
            var hasher = Hasher()
            hasher.combine(profile.persistentModelID)
            hasher.combine(profile.birthDate)
            hasher.combine(profile.sex)
            hasher.combine(profile.heightCentimetres)
            hasher.combine(profile.updatedAt)
            token = token &+ hasher.finalize()
        }
        return token
    }
}

/// One warning about a daily goal, as a line of text. Warnings inform; they
/// never block saving.
struct CalorieGoalWarningRow: View {
    let warning: CalorieGoalWarning
    let energyUnit: EnergyUnit
    let weightUnit: BodyWeightUnit

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle")
            .font(.callout)
            .foregroundStyle(.orange)
            .accessibilityElement(children: .combine)
    }

    private var text: String {
        switch warning {
        case .belowMinimum(let kilocalories):
            String(localized: "This is below \(energyUnit.format(kilocalories: kilocalories)) a day.")
        case .fastPace(let weekly, let limit):
            weekly < 0
                ? String(localized: "At this goal you would lose about \(weightUnit.format(kilograms: abs(weekly))) a week, more than 1% of your weight (\(weightUnit.format(kilograms: limit))).")
                : String(localized: "At this goal you would gain about \(weightUnit.format(kilograms: abs(weekly))) a week, more than 1% of your weight (\(weightUnit.format(kilograms: limit))).")
        }
    }
}
