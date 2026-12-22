import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// What the planner makes of the saved weight goal (a recommended daily goal,
/// a projected date, "Goal Reached", or what's missing), shown after the
/// Weight Goal section, with Use This Goal. Only draws the `status` that
/// `WeightGoalSettingsSection` loads; there's nothing to show until a goal
/// weight is saved. A recommendation's warnings show only while today's
/// calorie goal differs from it, since the Daily Goal field warns about the
/// goal once it's set. A target date that would need a daily goal of zero or
/// less (`dateOutOfReach`) shows no number, warning or Use This Goal: only
/// that the date can't be reached, and the later date that can.
struct WeightGoalResultSection: View {
    let status: WeightGoalStatus?

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query private var weightGoals: [WeightGoal]
    @Query private var calorieGoals: [CalorieGoal]

    var body: some View {
        if !weightGoals.isEmpty {
            Section {
                result
            } footer: {
                footnote
                    .accessibilityIdentifier("weightGoal.maintenanceFootnote")
            }
        }
    }

    @ViewBuilder private var result: some View {
        if let status, let goal = status.goal, let plan = status.plan {
            switch plan {
            case .recommendation(let recommendation):
                resultText {
                    Text("To reach \(strong(weightUnit.format(kilograms: goal.goalKilograms))) by \(strong(format(recommendation.targetDay))), set your daily goal to \(strong(energyUnit.formatInSentence(kilocalories: recommendation.recommendedKilocalories))).")
                    toGoText(recommendation.weightToGoKilograms, daysLeft: recommendation.daysLeft)
                        .foregroundStyle(.secondary)
                }
                // Only while today's goal differs: once it's set, the Daily Goal
                // field shows the same warnings for the same value.
                if todaysCalorieGoal != recommendation.recommendedKilocalories, !recommendation.warnings.isEmpty {
                    CalorieGoalWarningRow(
                        warnings: recommendation.warnings, laterDateHelps: recommendation.gentlerTarget != nil,
                        energyUnit: energyUnit, weightUnit: weightUnit)
                        .accessibilityIdentifier("weightGoal.warning")
                }
                // With the warning it answers, so never on its own.
                if todaysCalorieGoal != recommendation.recommendedKilocalories, let gentler = recommendation.gentlerTarget {
                    gentlerDate(gentler)
                }
                // Never disabled by a warning: warnings inform, the user decides.
                useThisGoal(recommendation.recommendedKilocalories)
            case .dateOutOfReach(let outOfReach):
                resultText {
                    // "Choose a later target date" only with a date to offer.
                    // Without one (no date within 2 years gives a goal
                    // above zero), the sentence only says why.
                    if outOfReach.laterTarget != nil {
                        Text("You can’t reach \(strong(weightUnit.format(kilograms: goal.goalKilograms))) by \(strong(format(outOfReach.targetDay))) by eating less. Choose a later target date.")
                    } else {
                        Text("You can’t reach \(strong(weightUnit.format(kilograms: goal.goalKilograms))) by \(strong(format(outOfReach.targetDay))) with a daily goal above zero.")
                    }
                    toGoText(outOfReach.weightToGoKilograms, daysLeft: outOfReach.daysLeft)
                        .foregroundStyle(.secondary)
                }
                if let later = outOfReach.laterTarget {
                    gentlerDate(later)
                }
            case .projection(let projection):
                resultText {
                    if projection.targetDatePassed {
                        Text("Your target date has passed.")
                    }
                    switch projection.outcome {
                    case .date(let day):
                        Text("At your current daily goal, you would reach \(strong(weightUnit.format(kilograms: goal.goalKilograms))) around \(strong(format(day))).")
                    case .notMovingTowardsGoal:
                        Text("At your current daily goal, your weight isn’t moving towards \(strong(weightUnit.format(kilograms: goal.goalKilograms))).")
                    case .moreThanTwoYears:
                        Text("At your current daily goal, it would take more than 2 years to reach \(strong(weightUnit.format(kilograms: goal.goalKilograms))).")
                    }
                    toGoText(projection.weightToGoKilograms, daysLeft: nil)
                        .foregroundStyle(.secondary)
                }
            case .reached(let reached):
                resultText {
                    Label("Goal Reached", systemImage: "checkmark.circle")
                    if reached.targetDatePassed {
                        Text("Your target date has passed.")
                    }
                    if let suggested = reached.suggestedKilocalories {
                        Text("To hold your weight, set your daily goal to \(strong(energyUnit.formatInSentence(kilocalories: suggested))), your maintenance.")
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

    /// "4.6 kg to go from your trend weight of 79.6 kg, with 30 days left.":
    /// progress is measured from the trend weight, so the line names it.
    private func toGoText(_ kilograms: Double, daysLeft: Int?) -> Text {
        let toGo = weightUnit.format(kilograms: kilograms)
        switch (status?.trendKilograms.map(weightUnit.format(kilograms:)), daysLeft) {
        case (let trend?, let days?):
            return Text("\(toGo) to go from your trend weight of \(trend), with ^[\(days) day](inflect: true) left.")
        case (let trend?, nil):
            return Text("\(toGo) to go from your trend weight of \(trend).")
        case (nil, let days?):
            return Text("\(toGo) to go, with ^[\(days) day](inflect: true) left.")
        case (nil, nil):
            return Text("\(toGo) to go.")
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

    /// The earliest later target date that clears the warnings (or, for a
    /// date out of reach, that can be reached), as one tap.
    /// It changes only the target date; the user still chooses Use This Goal.
    @ViewBuilder private func gentlerDate(_ gentler: WeightGoalPlan.GentlerTarget) -> some View {
        let day = shortFormat(gentler.day)
        Text("By \(strong(day)) this would be \(strong(energyUnit.formatInSentence(kilocalories: gentler.recommendedKilocalories))) a day.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("weightGoal.gentlerDateText")
        Button("Change Target Date to \(day)") {
            guard let goal = try? WeightGoal.current(in: modelContext) else { return }
            modelContext.edit(undoManager: undoManager) {
                _ = try? WeightGoal.set(
                    goalKilograms: goal.goalKilograms, trendKilograms: status?.trendKilograms,
                    targetDay: gentler.day, in: modelContext)
            }
            undoManager?.setActionName(String(localized: "Set Weight Goal"))
        }
        .accessibilityIdentifier("weightGoal.gentlerDate")
    }

    /// Today's calorie goal, read straight from the query as the Daily Goal
    /// field does, so the button follows an undo at once rather than after
    /// the status's debounced reload.
    private var todaysCalorieGoal: Double? {
        CalorieGoalSelector.goal(for: .today, in: calorieGoals.map(\.record))?.kilocalories
    }

    /// Disabled when today's goal already is `kilocalories`, so it can't
    /// record the same goal again. (A goal typed to the same number stays
    /// "entered": the button is disabled then.)
    private func useThisGoal(_ kilocalories: Double) -> some View {
        Button("Use This Goal") {
            let today = LoggedDay.today
            modelContext.edit(undoManager: undoManager) {
                // Recorded as from the weight goal, so Today and Goal History say so (#309).
                _ = try? CalorieGoal.set(kilocalories: kilocalories, from: today, source: .weightGoal, in: modelContext)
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
                String(localized: "Add your birth date and height in Profile, or keep logging meals and weight to learn your maintenance.")
            } else {
                String(localized: "Keep logging meals and weight to learn your maintenance.")
            }
        case .noCalorieGoal:
            String(localized: "Set a Daily Goal to see when you would reach this goal, or add a target date to get a recommended daily goal.")
        }
    }

    @ViewBuilder private var footnote: some View {
        if let estimate = status?.plan?.maintenance {
            // To the nearest 10 kcal: an estimate to the single calorie
            // claims more precision than it has.
            // `Color.primary`, so it stands out from the footer's grey.
            let maintenance = strong(energyUnit.formatInSentence(kilocalories: estimate.displayKilocaloriesPerDay))
                .foregroundStyle(Color.primary)
            switch estimate.source {
            case .learned:
                Text("Your maintenance is currently estimated to be about \(maintenance) a day, from your last 28 days.")
            case .formula:
                Text("Your maintenance is currently estimated to be about \(maintenance) a day, from your profile.")
            }
        }
    }

    /// A value the user entered or the app worked out, bold so it stands out
    /// inside its sentence.
    private func strong(_ value: String) -> Text {
        Text(value).bold()
    }

    private func format(_ day: LoggedDay) -> String {
        day.start(in: .current).formatted(date: .abbreviated, time: .omitted)
    }

    /// "May 30" this year, "May 30, 2028" in another, for the gentler date.
    private func shortFormat(_ day: LoggedDay) -> String {
        let date = day.start(in: .current)
        let calendar = Calendar.current
        guard calendar.component(.year, from: date) == calendar.component(.year, from: .now) else {
            return format(day)
        }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}
