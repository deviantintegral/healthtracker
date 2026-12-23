import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The weight goal: a goal weight with an optional target date. Like the
/// Daily Goal field, a changed goal weight saves when the field loses focus,
/// when it's submitted (Return) and when Settings closes. The target date is
/// an optional row that saves only once a date is picked (`OptionalDateRow`).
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
    /// The welcome's, so its Skip can ask before a typed goal is lost; `nil`
    /// in Settings.
    @Environment(UnsavedFields.self) private var unsavedFields: UnsavedFields?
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
            .reportsUnsavedField(.goalWeight, isUnsaved: hasUnsavedGoal, isFocused: focused, save: save)
            .onAppear(perform: showSavedGoal)
            // Undo, sync or another window changed the goal: show it, unless
            // the user is typing a different number. Closing Settings then
            // can't write the old number back.
            .onChange(of: savedGoal) {
                guard displayed(savedGoal?.kilograms) != shownValue else { return }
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

            OptionalDateRow(
                title: "Target Date", removeTitle: "Remove Target Date",
                value: savedGoal?.targetDay?.start(in: .current),
                range: dateRange, draftDefault: Self.defaultDate, identifier: "weightGoal.targetDate",
                onSave: saveTarget
            )
            // A target date belongs to a goal weight: Add waits for one.
            .disabled(savedGoal == nil && !(goalValue.map { $0 > 0 } ?? false))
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

    /// Where the target date picker starts: about 3 months out. Only a date
    /// the user picks is saved.
    private static var defaultDate: Date {
        LoggedDay.today.adding(days: 90).start(in: .current)
    }

    /// From tomorrow, up to 10 years out. A target date that has already
    /// passed stays selectable, so showing it doesn't change it.
    private var dateRange: ClosedRange<Date> {
        let tomorrow = LoggedDay.today.adding(days: 1).start(in: .current)
        let start = min(tomorrow, savedGoal?.targetDay?.start(in: .current) ?? tomorrow)
        return start...LoggedDay.today.adding(days: 3_650).start(in: .current)
    }

    /// Fills the fields with the stored goal: the goal weight as displayed
    /// (in the weight unit, rounded like the field) and the target date.
    private func showSavedGoal() {
        let shown = displayed(savedGoal?.kilograms)
        shownValue = shown
        goalValue = shown
    }

    /// A goal weight in kg as the field shows it.
    private func displayed(_ kilograms: Double?) -> Double? {
        kilograms.map { (weightUnit.value(fromKilograms: $0) * 10).rounded() / 10 }
    }

    /// Whether the field holds a goal weight `save` would write: above zero
    /// and not the one it was filled with or last saved.
    private var hasUnsavedGoal: Bool {
        guard let goalValue, goalValue > 0 else { return false }
        return goalValue != shownValue
    }

    /// Saves the typed goal weight, keeping the stored target date, when it's
    /// a goal above zero that differs from the stored one. Anything else saves nothing and
    /// puts the field back. An unchanged goal weight keeps its stored kg
    /// (not the rounded, converted number), so only a real change resets
    /// the start weight. Saves nothing while the welcome's Skip asks, or
    /// after it's confirmed.
    private func save() {
        guard unsavedFields?.savesFields ?? true else { return }
        guard let goalValue, goalValue > 0 else {
            goalValue = shownValue
            return
        }
        let saved = savedGoal
        let kilograms = goalValue == shownValue
            ? saved?.kilograms ?? weightUnit.kilograms(from: goalValue)
            : weightUnit.kilograms(from: goalValue)
        let target = saved?.targetDay
        if let saved, abs(saved.kilograms - kilograms) < 0.001, saved.targetDay == target { return }
        let trend = status?.trendKilograms
        modelContext.edit(undoManager: undoManager) {
            _ = try? WeightGoal.set(goalKilograms: kilograms, trendKilograms: trend, targetDay: target, in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Set Weight Goal"))
        shownValue = goalValue
    }

    /// Saves a picked target date (or `nil`, Remove) with the goal weight:
    /// one typed but not yet saved, else the stored one (its kg, not
    /// re-rounded). Writes nothing without a goal weight or when unchanged.
    private func saveTarget(_ date: Date?) {
        let target = date.map { LoggedDay(date: $0, timeZone: .current) }
        let saved = savedGoal
        let kilograms: Double
        if let goalValue, goalValue > 0, goalValue != shownValue || saved == nil {
            kilograms = weightUnit.kilograms(from: goalValue)
        } else if let saved {
            kilograms = saved.kilograms
        } else {
            return
        }
        if let saved, abs(saved.kilograms - kilograms) < 0.001, saved.targetDay == target { return }
        let trend = status?.trendKilograms
        modelContext.edit(undoManager: undoManager) {
            _ = try? WeightGoal.set(goalKilograms: kilograms, trendKilograms: trend, targetDay: target, in: modelContext)
        }
        undoManager?.setActionName(String(localized: "Set Weight Goal"))
        if let goalValue, goalValue > 0 { shownValue = goalValue }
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

/// The warnings about one daily goal, as one calm row: each says why the
/// number is a concern, then what helps when a later target date would clear
/// them. An orange warning triangle with the text in the primary colour
/// (orange text is too faint on white), never colour alone.
/// Warnings inform; they never block saving or Use This Goal.
struct CalorieGoalWarningRow: View {
    let warnings: [CalorieGoalWarning]
    /// Whether a later target date clears the warnings (the planner found a
    /// gentler date), which adds "A later target date raises it." or
    /// "…slows it.". A typed Daily Goal has no date to move, so never.
    var laterDateHelps = false
    let energyUnit: EnergyUnit
    let weightUnit: BodyWeightUnit

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(sentences.enumerated()), id: \.offset) { _, sentence in
                    Text(sentence)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }

    private var sentences: [String] {
        var result = warnings.map(text)
        if laterDateHelps, let help {
            result.append(help)
        }
        return result
    }

    private func text(_ warning: CalorieGoalWarning) -> String {
        switch warning {
        case .belowMinimum(let kilocalories):
            String(localized: "Below \(energyUnit.formatInSentence(kilocalories: kilocalories)) a day is lower than usually advised without medical support.")
        case .fastPace(let weekly, _):
            weekly < 0
                ? String(localized: "This would lose about \(weightUnit.format(kilograms: abs(weekly))) a week, more than 1% of your weight.")
                : String(localized: "This would gain about \(weightUnit.format(kilograms: abs(weekly))) a week, more than 1% of your weight.")
        }
    }

    /// What a later target date does: raises a goal under the floor, slows
    /// a pace that is too fast, or both.
    private var help: String? {
        let floor = warnings.contains { if case .belowMinimum = $0 { true } else { false } }
        let pace = warnings.contains { if case .fastPace = $0 { true } else { false } }
        switch (floor, pace) {
        case (true, true): return String(localized: "A later target date raises it and slows the pace.")
        case (true, false): return String(localized: "A later target date raises it.")
        case (false, true): return String(localized: "A later target date slows it.")
        case (false, false): return nil
        }
    }
}
