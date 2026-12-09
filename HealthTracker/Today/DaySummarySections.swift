import HealthCore
import HealthStore
import SwiftUI

/// A day's Calories (goal and food eaten) and Nutrients sections, read-only:
/// Today's list and the Trends inspector's day details both show them.
struct DaySummarySections: View {
    let summary: DaySummary?
    let energyUnit: EnergyUnit
    /// Shown in Nutrients when nothing was logged.
    let nothingLogged: LocalizedStringKey
    /// The Nutrients footer when some totals are lower bounds ("≥").
    let incompleteFooter: LocalizedStringKey
    /// The Food value's accessibility identifier.
    let foodIdentifier: String
    /// Starts the Goal and nutrient rows' accessibility identifiers
    /// ("<prefix>-row-goal", "<prefix>-nutrient-protein").
    var rowIdentifierPrefix = "day"
    /// Takes "No goal set"'s place in the Goal row when there's no goal:
    /// Today's Set a Goal. The Trends inspector has none.
    var setGoal: AnyView?
    /// Today's Weight Goal row; `nil` (no row) with no goal and on the Trends
    /// inspector's read-only day details.
    var weightGoal: WeightGoalSummary?
    var weightUnit: BodyWeightUnit = .localeDefault

    // The rows carry `TodayRow` tags, which Today's selectable list uses
    // to select them. Elsewhere (the Trends inspector) they do nothing.
    var body: some View {
        Section("Calories") {
            if summary?.goalKilocalories == nil, let setGoal {
                // An HStack, not LabeledContent: with a button as its value,
                // LabeledContent made the row far too tall on iPad and moved
                // the row separator under the button. The identifier is on
                // the label, not the row: on macOS a row identifier would
                // hide the button's.
                HStack {
                    Text("Goal")
                        .accessibilityIdentifier("\(rowIdentifierPrefix)-row-goal")
                    Spacer()
                    setGoal
                }
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                .tag(TodayRow.goal)
            } else {
                LabeledContent("Goal", value: summary?.goalKilocalories.map(energyUnit.format(kilocalories:)) ?? String(localized: "No goal set"))
                    .tag(TodayRow.goal)
                    .accessibilityIdentifier("\(rowIdentifierPrefix)-row-goal")
            }
            // No identifier on the row: on macOS it would hide the value's.
            LabeledContent("Food") {
                Text(energyUnit.format(kilocalories: summary?.eatenKilocalories ?? 0))
                    .accessibilityIdentifier(foodIdentifier)
            }
            .tag(TodayRow.food)
        }

        if let weightGoal, let progress = weightGoal.progressText(unit: weightUnit) {
            Section {
                // One element with the identifier on the row: a LabeledContent
                // value would be hidden by it on macOS.
                VStack(alignment: .leading, spacing: 2) {
                    Text("Weight Goal")
                    Text(progress)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .tag(TodayRow.weightGoal)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Weight Goal")
                .accessibilityValue(weightGoal.progressText(unit: weightUnit, style: .spoken) ?? progress)
                .accessibilityIdentifier("today.weightGoalRow")
            }
        }

        Section {
            if let summary, !summary.nutrition.totals.isEmpty {
                ForEach(summary.nutrition.totals.knownNutrients) { nutrient in
                    InspectorNutrientRow(
                        nutrient: nutrient,
                        amount: summary.nutrition.totals[nutrient] ?? 0,
                        incomplete: summary.nutrition.incomplete.contains(nutrient),
                        energyUnit: energyUnit
                    )
                    .tag(TodayRow.nutrient(nutrient))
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
}
