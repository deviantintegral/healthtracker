import HealthCore
import HealthStore
import SwiftUI

/// What a selected Today row or figure explains in the inspector.
enum TodayRow: Hashable {
    /// The Calories Remaining figure.
    case remaining
    /// The Active Energy figure.
    case activeEnergy
    case goal
    /// The Weight Goal row.
    case weightGoal
    /// The day's energy, from the Calories section's Food row.
    case food
    case meal(MealType)
    case nutrient(Nutrient)
}

/// Where the selected Today row's number came from. Views only draw:
/// the sums come from `DaySummary` and HealthCore's `NutrientBreakdown`.
struct TodayInspector: View {
    let selection: TodayRow?
    let summary: DaySummary?
    let energyUnit: EnergyUnit
    /// The weight goal's progress; `nil` without a goal.
    var weightGoal: WeightGoalSummary?
    var weightUnit: BodyWeightUnit = .localeDefault
    /// Presents Settings, where the goal is set (iOS; the Mac opens its
    /// Settings window with a `SettingsLink`).
    let openSettings: () -> Void

    var body: some View {
        switch selection {
        case nil:
            InspectorEmptyState(hint: "Select a row to see where its number came from.")
        case .food:
            contributions(title: String(localized: "Food"), nutrient: .energy)
        case .meal(let mealType):
            contributions(title: mealType.name, nutrient: .energy, mealType: mealType)
        case .nutrient(let nutrient):
            // A nutrient whose row went away (its last food deleted, here
            // or by sync) explains nothing.
            if summary?.nutrition.totals[nutrient] == nil {
                InspectorEmptyState(hint: "Select a row to see where its number came from.")
            } else {
                contributions(title: nutrient.name, nutrient: nutrient)
            }
        case .activeEnergy:
            activeEnergy
        case .goal:
            goal
        case .weightGoal:
            weightGoalPane
        case .remaining:
            remaining
        }
    }

    private func format(_ kilocalories: Double) -> String {
        energyUnit.format(kilocalories: kilocalories)
    }

    private func formatted(_ amount: Double, of nutrient: Nutrient) -> String {
        nutrient == .energy ? format(amount) : nutrient.format(amount)
    }

    // MARK: Nutrients, Food and meal types

    private func contributions(title: String, nutrient: Nutrient, mealType: MealType? = nil) -> some View {
        let breakdown = NutrientBreakdown.compute(nutrient, entries: summary?.entries ?? [], mealType: mealType)
        let hasEntries = breakdown.isListed || !breakdown.notListed.isEmpty
        return InspectorPane(
            title: title,
            summary: summaryText(of: breakdown, hasEntries: hasEntries)
        ) {
            if !hasEntries {
                Section {
                    Text(emptyText(for: mealType))
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(Array(breakdown.meals.enumerated()), id: \.offset) { _, group in
                Section(
                    "\(group.mealType.name) · \(group.mealTime.formatted(date: .omitted, time: .shortened))"
                ) {
                    ForEach(group.contributions, id: \.entry.id) { contribution in
                        ContributionRow(
                            contribution: contribution,
                            value: formatted(contribution.amount, of: nutrient)
                        )
                    }
                }
            }
            if !breakdown.notListed.isEmpty {
                Section {
                    ForEach(breakdown.notListed) { entry in
                        FoodName(name: entry.name, brand: entry.brand)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("inspector-not-listed")
                    }
                } header: {
                    Text("Not listed by")
                } footer: {
                    if breakdown.isListed {
                        Text("These foods don't list \(nutrient.name), so the total is at least this much.")
                    } else {
                        Text("None of these foods list \(nutrient.name).")
                    }
                }
            }
        }
    }

    /// The total, with "≥" when it's a lower bound; "Not listed" when no
    /// food lists the nutrient; nothing when there are no foods.
    private func summaryText(of breakdown: NutrientBreakdown, hasEntries: Bool) -> String? {
        guard hasEntries else { return nil }
        guard breakdown.isListed else { return String(localized: "Not listed") }
        return (breakdown.isIncomplete ? "≥ " : "") + formatted(breakdown.total, of: breakdown.nutrient)
    }

    private func emptyText(for mealType: MealType?) -> String {
        guard let mealType else { return String(localized: "Nothing logged today.") }
        return String(localized: "No \(mealType.name) logged today.")
    }

    // MARK: Active Energy

    private var activeEnergy: some View {
        InspectorPane(title: String(localized: "Active Energy"), summary: summary?.activeKilocalories.map(format)) {
            if summary?.activeKilocalories != nil {
                Section {
                    LabeledContent("Source", value: String(localized: "Apple Health"))
                        .accessibilityIdentifier("inspector-active-energy-source")
                    if let updated = summary?.activityUpdatedAt {
                        LabeledContent("Updated", value: updated.formatted(date: .abbreviated, time: .shortened))
                    }
                } footer: {
                    #if os(macOS)
                    Text("Recorded by Apple Health on iPhone.")
                    #endif
                }
            } else {
                Section {
                    Text("No activity data")
                        .foregroundStyle(.secondary)
                    #if os(iOS)
                    ConnectHealthPrompt()
                    #endif
                }
            }
        }
    }

    // MARK: Goal

    private var goal: some View {
        InspectorPane(
            title: String(localized: "Goal"),
            summary: summary?.goalKilocalories.map(format) ?? String(localized: "No goal set")
        ) {
            Section {
                if let since = summary?.goalEffectiveFrom {
                    LabeledContent(
                        "In effect since",
                        value: since.start(in: .current).formatted(date: .abbreviated, time: .omitted)
                    )
                    .accessibilityIdentifier("inspector-goal-since")
                }
                setGoalLink
            }
        }
    }

    // MARK: Weight Goal

    @ViewBuilder
    private var weightGoalPane: some View {
        if let weightGoal {
            InspectorPane(
                title: String(localized: "Weight Goal"),
                summary: WeightGoalText.goal(weightGoal.goalKilograms, unit: weightUnit.goalTextUnit)
            ) {
                if let progress = weightGoal.progressText(unit: weightUnit) {
                    Section {
                        Text(progress)
                            .accessibilityValue(weightGoal.progressText(unit: weightUnit, style: .spoken) ?? progress)
                            .accessibilityIdentifier("todayInspector.weightGoal")
                    }
                }
            }
        } else {
            // The goal was removed (here or by sync) while its row was selected.
            InspectorEmptyState(hint: "Select a row to see where its number came from.")
        }
    }

    // MARK: Calories Remaining

    @ViewBuilder
    private var remaining: some View {
        switch summary?.remaining.display ?? .noGoal {
        case .noGoal:
            InspectorPane(title: String(localized: "Calories Remaining")) {
                Section {
                    Text("Set a goal to see calories remaining.")
                        .foregroundStyle(.secondary)
                    setGoalLink
                }
            }
        case .remaining(let value):
            remainingSum(title: String(localized: "Calories Remaining"), resultLabel: String(localized: "= Remaining"), value: value)
        case .over(let value):
            remainingSum(title: String(localized: "Calories Over"), resultLabel: String(localized: "= Over"), value: value)
        }
    }

    private func remainingSum(title: String, resultLabel: String, value: Double) -> some View {
        InspectorPane(title: title, summary: format(value)) {
            Section {
                LabeledContent("Goal", value: summary?.goalKilocalories.map(format) ?? "")
                // "≥" as on the Food row, when some foods don't list energy.
                LabeledContent("− Food", value: (foodIsLowerBound ? "≥ " : "") + format(summary?.eatenKilocalories ?? 0))
                LabeledContent("+ Active Energy", value: summary?.activeKilocalories.map(format) ?? String(localized: "None"))
                LabeledContent(resultLabel, value: format(value))
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("inspector-remaining-sum")
            }
        }
    }

    // MARK: Shared

    private var foodIsLowerBound: Bool {
        summary?.nutrition.incomplete.contains(.energy) ?? false
    }

    /// Settings, where the goal is set: the Mac's Settings window, or
    /// Today's Settings sheet on iOS.
    @ViewBuilder
    private var setGoalLink: some View {
        let title = summary?.goalKilocalories == nil ? String(localized: "Set a Goal") : String(localized: "Change Goal")
        #if os(macOS)
        SettingsLink { Label(title, systemImage: "gearshape") }
            .accessibilityIdentifier("inspector-set-goal")
        #else
        Button(title, systemImage: "gearshape", action: openSettings)
            .accessibilityIdentifier("inspector-set-goal")
        #endif
    }
}

/// A food's name, with its brand beneath. Wraps, never truncates.
private struct FoodName: View {
    let name: String
    let brand: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
            if let brand, !brand.isEmpty {
                Text(brand)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// One entry's part of the total: the food and its amount, then its value
/// and share of the total.
private struct ContributionRow: View {
    let contribution: NutrientBreakdown.Contribution
    let value: String

    var body: some View {
        // Not LabeledContent: a long name would push the value beneath it.
        // The value keeps its width, and the name wraps beside it.
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                FoodName(name: contribution.entry.name, brand: contribution.entry.brand)
                Text(contribution.entry.amount.displayText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 2) {
                Text((contribution.isIncomplete ? "≥ " : "") + value)
                    .foregroundStyle(.secondary)
                if let share = contribution.share {
                    Text(share.formatted(.percent.precision(.fractionLength(0))))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("inspector-contribution-\(contribution.entry.name)")
    }
}
