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
    /// Presents Settings, where the goal is set (iOS; the Mac opens its
    /// Settings window with a `SettingsLink`).
    let openSettings: () -> Void

    var body: some View {
        switch selection {
        case nil:
            InspectorEmptyState(hint: "Select a row to see where its number came from.")
        case .food:
            contributions(title: String(localized: "Food"), nutrient: .energy, entries: entries)
        case .meal(let mealType):
            contributions(title: mealType.name, nutrient: .energy, entries: entries.filter { $0.mealType == mealType })
        case .nutrient(let nutrient):
            contributions(title: nutrient.name, nutrient: nutrient, entries: entries)
        case .activeEnergy:
            activeEnergy
        case .goal:
            goal
        case .remaining:
            remaining
        }
    }

    private var entries: [DayEntry] { summary?.entries ?? [] }

    private func format(_ kilocalories: Double) -> String {
        energyUnit.format(kilocalories: kilocalories)
    }

    private func formatted(_ amount: Double, of nutrient: Nutrient) -> String {
        nutrient == .energy ? format(amount) : nutrient.format(amount)
    }

    // MARK: Nutrients, Food and meal types

    private func contributions(title: String, nutrient: Nutrient, entries: [DayEntry]) -> some View {
        let breakdown = NutrientBreakdown.compute(nutrient, entries: entries)
        let hasEntries = !entries.isEmpty
        return InspectorPane(
            title: title,
            summary: hasEntries ? (breakdown.isIncomplete ? "≥ " : "") + formatted(breakdown.total, of: nutrient) : nil
        ) {
            if !hasEntries {
                Section {
                    Text("Nothing logged today.")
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
                    Text("These foods don't list \(nutrient.name.lowercased()), so the total is at least this much.")
                }
            }
        }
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
                    Text("Synced from your iPhone through iCloud.")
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
                LabeledContent("− Food", value: format(summary?.eatenKilocalories ?? 0))
                LabeledContent("+ Active Energy", value: summary?.activeKilocalories.map(format) ?? String(localized: "None"))
                LabeledContent(resultLabel, value: format(value))
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("inspector-remaining-sum")
            }
        }
    }

    // MARK: Shared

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
        LabeledContent {
            VStack(alignment: .trailing, spacing: 2) {
                Text((contribution.isIncomplete ? "≥ " : "") + value)
                if let share = contribution.share {
                    Text(share.formatted(.percent.precision(.fractionLength(0))))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                FoodName(name: contribution.entry.name, brand: contribution.entry.brand)
                Text(contribution.entry.amount.displayText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("inspector-contribution-\(contribution.entry.name)")
    }
}
