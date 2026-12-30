import HealthCore
import HealthStore
import SwiftUI

/// A day's Calories (goal and food eaten) and Nutrients sections, read-only:
/// the Trends inspector's day details show them. Today shows the same two
/// sections, with its log between them (`DayCaloriesSection`,
/// `DayNutrientsSection`).
struct DaySummarySections: View {
    let summary: DaySummary?
    let energyUnit: EnergyUnit
    /// Shown in Nutrients when nothing was logged.
    let nothingLogged: LocalizedStringKey
    /// The Nutrients footer when some totals are lower bounds ("≥").
    let incompleteFooter: LocalizedStringKey
    /// The Food value's accessibility identifier.
    let foodIdentifier: String

    var body: some View {
        DayCaloriesSection(summary: summary, energyUnit: energyUnit, foodIdentifier: foodIdentifier, tag: { $0 })
        DayNutrientsSection(
            summary: summary,
            energyUnit: energyUnit,
            nothingLogged: nothingLogged,
            incompleteFooter: incompleteFooter,
            tag: { $0 }
        )
    }
}

/// A day's Calories section, as a sum: the Daily Goal, the food eaten
/// (minus), Active Energy (plus; left out with no activity data), then
/// what remains or how far over (left out with no goal), so the column adds
/// up to the Calories Remaining figure. Its rows carry
/// `tag(row)`, which a selectable list (Today's) selects; elsewhere (the
/// Trends inspector) the tags do nothing.
struct DayCaloriesSection<Tag: Hashable>: View {
    let summary: DaySummary?
    let energyUnit: EnergyUnit
    /// The Food value's accessibility identifier.
    let foodIdentifier: String
    /// Starts the rows' accessibility identifiers ("<prefix>-row-goal",
    /// "<prefix>-row-active-energy", "<prefix>-row-remaining").
    var rowIdentifierPrefix = "day"
    /// Takes "No goal set"'s place in the Goal row when there's no goal:
    /// Today's Set a Goal. The Trends inspector has none.
    var setGoal: AnyView?
    /// With a goal, makes the whole Goal row a button that opens My Goals
    /// (Today on iPhone, where rows aren't selectable).
    var editGoal: (() -> Void)?
    let tag: (TodayRow) -> Tag

    var body: some View {
        Section("Calories") {
            goalRow
            // No identifier on the row: on macOS it would hide the value's.
            LabeledContent("Food") {
                Text(energyUnit.signedText(kilocalories: -(summary?.eatenKilocalories ?? 0)))
                    .monospacedDigit()
                    .accessibilityIdentifier(foodIdentifier)
            }
            .tag(tag(.food))
            if let active = summary?.activeKilocalories {
                LabeledContent("Active Energy") {
                    Text(energyUnit.signedText(kilocalories: active))
                        .monospacedDigit()
                        .accessibilityIdentifier("\(rowIdentifierPrefix)-row-active-energy")
                }
                .tag(tag(.activeEnergy))
            }
            remainingRow
        }
    }

    /// The sum's result, worded as the figure is: Remaining, or Over past
    /// the goal. None without a goal.
    @ViewBuilder
    private var remainingRow: some View {
        switch summary?.remaining.display ?? .noGoal {
        case .noGoal:
            EmptyView()
        case .remaining(let value):
            resultRow("Remaining", value: value)
        case .over(let value):
            resultRow("Over", value: value)
        }
    }

    private func resultRow(_ title: LocalizedStringKey, value: Double) -> some View {
        LabeledContent {
            Text(energyUnit.format(kilocalories: value))
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
                .monospacedDigit()
                .accessibilityIdentifier("\(rowIdentifierPrefix)-row-remaining")
        } label: {
            Text(title)
                .fontWeight(.semibold)
        }
        .tag(tag(.remaining))
    }

    @ViewBuilder
    private var goalRow: some View {
        if summary?.goalKilocalories == nil, let setGoal {
            // An HStack, not LabeledContent: with a button as its value,
            // LabeledContent made the row far too tall on iPad and moved
            // the row separator under the button. The identifier is on
            // the label, not the row: on macOS a row identifier would
            // hide the button's.
            HStack {
                Text("Daily Goal")
                    .accessibilityIdentifier("\(rowIdentifierPrefix)-row-goal")
                Spacer()
                setGoal
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            .tag(tag(.goal))
        } else if let goal = summary?.goalKilocalories, let editGoal {
            let value = energyUnit.format(kilocalories: goal)
            Button(action: editGoal) {
                HStack {
                    goalLabel
                    Spacer()
                    Text(value)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Daily Goal")
            .accessibilityValue(goalAccessibilityValue(value))
            .accessibilityHint("Opens My Goals in Settings.")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("\(rowIdentifierPrefix)-row-goal")
            .tag(tag(.goal))
        } else {
            let value = summary?.goalKilocalories.map(energyUnit.format(kilocalories:)) ?? String(localized: "No goal set")
            LabeledContent {
                Text(value)
            } label: {
                goalLabel
            }
            .tag(tag(.goal))
            .accessibilityIdentifier("\(rowIdentifierPrefix)-row-goal")
        }
    }

    /// "Daily Goal", with "From your weight goal" under it when the goal in
    /// effect was set with Use This Goal (issue #309).
    @ViewBuilder
    private var goalLabel: some View {
        if let caption = summary?.goalSource?.caption {
            VStack(alignment: .leading, spacing: 2) {
                Text("Daily Goal")
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            Text("Daily Goal")
        }
    }

    /// The iPhone button's VoiceOver value: the goal, then where it came
    /// from. (Elsewhere the row's own texts are read.)
    private func goalAccessibilityValue(_ value: String) -> String {
        summary?.goalSource == .weightGoal
            ? String(localized: "\(value), from your weight goal")
            : value
    }
}

extension DaySummary {
    /// The nutrients with a row in Nutrients, by HealthCore's rule, so the
    /// inspector explains exactly those.
    var shownNutrients: [Nutrient] {
        NutrientGoalRule.shownNutrients(total: nutrition, goals: Set(nutrientGoals.keys), hasEntries: !entries.isEmpty)
    }
}

/// A day's nutrient totals, "≥" where some foods don't list a nutrient. One
/// with a goal also shows where the total stands against it.
struct DayNutrientsSection<Tag: Hashable>: View {
    let summary: DaySummary?
    let energyUnit: EnergyUnit
    /// Shown when nothing was logged.
    let nothingLogged: LocalizedStringKey
    /// The footer when some totals are lower bounds ("≥").
    let incompleteFooter: LocalizedStringKey
    /// Starts the nutrient rows' accessibility identifiers
    /// ("<prefix>-nutrient-protein").
    var rowIdentifierPrefix = "day"
    let tag: (TodayRow) -> Tag

    var body: some View {
        Section {
            if let summary, !summary.shownNutrients.isEmpty {
                ForEach(summary.shownNutrients) { nutrient in
                    row(nutrient, in: summary)
                        .tag(tag(.nutrient(nutrient)))
                        .accessibilityIdentifier("\(rowIdentifierPrefix)-nutrient-\(nutrient.rawValue)")
                }
            } else {
                Text(nothingLogged)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Nutrients")
        } footer: {
            if let summary, !summary.nutrition.incomplete.isEmpty {
                Text(incompleteFooter)
                    // Wraps, rather than truncating beside the inspector
                    // on the Mac.
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func row(_ nutrient: Nutrient, in summary: DaySummary) -> some View {
        if let progress = summary.nutrientProgress(nutrient) {
            NutrientProgressRow(progress: progress)
        } else {
            InspectorNutrientRow(
                nutrient: nutrient,
                amount: summary.nutrition.totals[nutrient] ?? 0,
                incomplete: summary.nutrition.incomplete.contains(nutrient),
                energyUnit: energyUnit
            )
        }
    }
}

/// A nutrient with a goal: the total against it, a bar, then where that
/// leaves the day. One element to VoiceOver, read without symbols.
private struct NutrientProgressRow: View {
    let progress: NutrientGoalProgress

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Under the name, not beside it, at accessibility sizes.
            if dynamicTypeSize.isAccessibilitySize {
                name
                amount
            } else {
                HStack(alignment: .firstTextBaseline) {
                    name
                    Spacer()
                    amount
                }
            }
            if let share = progress.share {
                ShareBar(fraction: share, isSettled: progress.isSettled)
            }
            NutrientGoalStateLine(progress: progress)
        }
        .accessibilityElement(children: .ignore)
        // All in the label: a Mac group element exposes no value.
        .accessibilityLabel(Text(NutrientGoalText.spoken(progress)))
    }

    private var name: some View {
        Text(progress.nutrient.name)
    }

    private var amount: some View {
        Text(NutrientGoalText.amount(progress))
            .foregroundStyle(.secondary)
    }
}

/// Where a total stands against its goal, with a symbol for reached and
/// over, so neither rests on words alone.
struct NutrientGoalStateLine: View {
    let progress: NutrientGoalProgress

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
            }
            Text(NutrientGoalText.state(progress))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }

    private var symbol: String? {
        switch progress.state {
        case .goalReached: "checkmark.circle"
        case .overLimit: "exclamationmark.circle"
        case .underGoal, .underLimit, .atLimit, .unsettled, .notListed: nil
        }
    }
}

/// A day's calories in one line, under the Log's day bar: "616 kcal eaten ·
/// 1,734 kcal left", "… over" past the goal, or only what was eaten with no
/// goal. The same figures as Today's summary (`DaySummaryReader`,
/// HealthCore's `CalorieSummaryLine`), so the two never disagree. It
/// reloads when the day's meals, goals or activity change.
struct DayCalorieSummaryLine: View {
    let day: LoggedDay

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        DaySummaryReader(day: day) { summary in
            line(text(summary))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .multilineTextAlignment(.center)
                // Wraps at large sizes; never truncates the numbers.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("log-calorie-summary")
        }
    }

    /// At accessibility sizes, when both figures don't fit on one line, each
    /// starts its own, so no line starts with the "·" between them.
    @ViewBuilder
    private func line(_ text: String) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            ViewThatFits(in: .horizontal) {
                Text(text)
                    .lineLimit(1)
                Text(text.replacing(" · ", with: "\n"))
                    .accessibilityLabel(text)
            }
        } else {
            Text(text)
        }
    }

    private func text(_ summary: DaySummary?) -> String {
        let eaten = summary?.eatenKilocalories ?? 0
        let line = CalorieSummaryLine(eaten: eaten, remaining: summary?.remaining ?? .noGoal)
        switch line {
        case .eaten(let eaten):
            return String(localized: "\(format(eaten)) eaten")
        case .eatenAndLeft(let eaten, let left):
            return String(localized: "\(format(eaten)) eaten · \(format(left)) left")
        case .eatenAndOver(let eaten, let over):
            return String(localized: "\(format(eaten)) eaten · \(format(over)) over")
        }
    }

    private func format(_ kilocalories: Double) -> String {
        energyUnit.format(kilocalories: kilocalories)
    }
}
