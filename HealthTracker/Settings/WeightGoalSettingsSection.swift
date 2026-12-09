import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The weight goal: a goal weight with an optional target date, and what the
/// planner makes of it (a recommended daily goal, a projected date, "Goal
/// Reached", or what's missing). Like the Daily Goal field, a changed goal
/// weight saves when the field loses focus, when it's submitted (Return) and
/// when Settings closes; the date toggle and picker save as they change.
/// Use This Goal sets today's calorie goal. The rules live in HealthCore
/// (`WeightGoalPlanner`) and the loader in HealthStore (`WeightGoalStatus`);
/// this view only draws them.
struct WeightGoalSettingsSection: View {
    /// What the planner works out, shared with the Daily Goal warnings.
    /// Reloaded here whenever the data behind it changes.
    @Binding var status: WeightGoalStatus?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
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

    init(status: Binding<WeightGoalStatus?>) {
        _status = status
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

        if savedGoal != nil {
            Section {
                result
            } footer: {
                footnote
                    .accessibilityIdentifier("weightGoal.maintenanceFootnote")
            }
        }
    }

    // MARK: - Result

    @ViewBuilder private var result: some View {
        if let status, let goal = status.goal, let plan = status.plan {
            switch plan {
            case .recommendation(let recommendation):
                resultText {
                    Text("To reach \(weightUnit.format(kilograms: goal.goalKilograms)) by \(format(recommendation.targetDay)), set your daily goal to \(energyUnit.format(kilocalories: recommendation.recommendedKilocalories)).")
                    Text("\(weightUnit.format(kilograms: recommendation.weightToGoKilograms)) to go, with ^[\(recommendation.daysLeft) day](inflect: true) left.")
                        .foregroundStyle(.secondary)
                }
                warnings(recommendation.warnings)
                useThisGoal(recommendation.recommendedKilocalories)
            case .projection(let projection):
                resultText {
                    if projection.targetDatePassed {
                        Text("Your target date has passed.")
                    }
                    switch projection.outcome {
                    case .date(let day):
                        Text("At your current daily goal, you would reach \(weightUnit.format(kilograms: goal.goalKilograms)) around \(format(day)).")
                    case .notMovingTowardsGoal:
                        Text("At your current daily goal, your weight isn’t moving towards \(weightUnit.format(kilograms: goal.goalKilograms)).")
                    case .moreThanTwoYears:
                        Text("At your current daily goal, it would take more than 2 years to reach \(weightUnit.format(kilograms: goal.goalKilograms)).")
                    }
                    Text("\(weightUnit.format(kilograms: projection.weightToGoKilograms)) to go.")
                        .foregroundStyle(.secondary)
                }
                warnings(projection.warnings)
            case .reached(let reached):
                resultText {
                    Label("Goal Reached", systemImage: "checkmark.circle")
                    if reached.targetDatePassed {
                        Text("Your target date has passed.")
                    }
                    if let suggested = reached.suggestedKilocalories {
                        Text("To hold your weight, set your daily goal to \(energyUnit.format(kilocalories: suggested)), your maintenance.")
                            .foregroundStyle(.secondary)
                    }
                }
                if let suggested = reached.suggestedKilocalories {
                    useThisGoal(suggested)
                }
            case .unavailable(let unavailable):
                resultText {
                    if unavailable.targetDatePassed {
                        Text("Your target date has passed.")
                    }
                    Text(missingText(unavailable.reason))
                }
            }
        } else {
            // A goal with no weigh-in to start from, or still loading.
            resultText {
                Text(missingText(.noTrendWeight))
            }
        }
    }

    /// The result's sentences as one VoiceOver element.
    private func resultText(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("weightGoal.result")
    }

    private func warnings(_ warnings: [CalorieGoalWarning]) -> some View {
        ForEach(Array(warnings.enumerated()), id: \.offset) { _, warning in
            CalorieGoalWarningRow(warning: warning, energyUnit: energyUnit, weightUnit: weightUnit)
                .accessibilityIdentifier("weightGoal.warning")
        }
    }

    /// Today's calorie goal, read straight from the query as the Daily Goal
    /// field does, so the button follows an undo at once rather than after
    /// the status's debounced reload.
    private var todaysCalorieGoal: Double? {
        CalorieGoalSelector.goal(for: .today, in: calorieGoals.map(\.record))?.kilocalories
    }

    /// Disabled when today's goal already is `kilocalories`, so it can't
    /// record the same goal again.
    private func useThisGoal(_ kilocalories: Double) -> some View {
        Button("Use This Goal") {
            let today = LoggedDay.today
            modelContext.edit(undoManager: undoManager) {
                _ = try? CalorieGoal.set(kilocalories: kilocalories, from: today, in: modelContext)
            }
            undoManager?.setActionName(String(localized: "Set Goal"))
        }
        .disabled(todaysCalorieGoal == kilocalories)
        .accessibilityIdentifier("weightGoal.useThisGoal")
    }

    private func missingText(_ reason: WeightGoalPlan.Unavailable.Reason) -> String {
        switch reason {
        case .noTrendWeight:
            String(localized: "Log your weight to see what this goal means for your daily goal.")
        case .maintenance(let missing):
            if missing.contains(.birthDate) || missing.contains(.height) {
                String(localized: "Add your birth date and height in Profile below, or keep logging meals and weight to learn your maintenance.")
            } else {
                String(localized: "Keep logging meals and weight to learn your maintenance.")
            }
        case .noCalorieGoal:
            String(localized: "Set a Daily Goal above to see when you would reach this goal, or add a target date to get a recommended daily goal.")
        }
    }

    @ViewBuilder private var footnote: some View {
        if let estimate = status?.plan?.maintenance {
            let maintenance = energyUnit.format(kilocalories: estimate.kilocaloriesPerDay)
            switch estimate.source {
            case .learned:
                Text("Maintenance is about \(maintenance) a day, from your last 28 days. These numbers are estimates.")
            case .formula:
                Text("Maintenance is about \(maintenance) a day, estimated from your profile. These numbers are estimates.")
            }
        } else {
            Text("These numbers are estimates.")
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
        undoManager?.setActionName(String(localized: "Clear Weight Goal"))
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

    private func format(_ day: LoggedDay) -> String {
        day.start(in: .current).formatted(date: .abbreviated, time: .omitted)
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
