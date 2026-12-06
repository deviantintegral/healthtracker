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

    // The rows carry `TodayRow` tags, which Today's selectable list uses
    // to select them. Elsewhere (the Trends inspector) they do nothing.
    var body: some View {
        Section("Calories") {
            LabeledContent("Goal", value: summary?.goalKilocalories.map(energyUnit.format(kilocalories:)) ?? String(localized: "No goal set"))
                .tag(TodayRow.goal)
                .accessibilityIdentifier("\(rowIdentifierPrefix)-row-goal")
            // No identifier on the row: on macOS it would hide the value's.
            LabeledContent("Food") {
                Text(energyUnit.format(kilocalories: summary?.eatenKilocalories ?? 0))
                    .accessibilityIdentifier(foodIdentifier)
            }
            .tag(TodayRow.food)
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
