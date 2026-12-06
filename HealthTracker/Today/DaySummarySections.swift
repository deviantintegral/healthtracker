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

    var body: some View {
        Section("Calories") {
            LabeledContent("Goal", value: summary?.goalKilocalories.map(energyUnit.format(kilocalories:)) ?? String(localized: "No goal set"))
            LabeledContent("Food") {
                Text(energyUnit.format(kilocalories: summary?.eatenKilocalories ?? 0))
                    .accessibilityIdentifier(foodIdentifier)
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
            }
        }
    }
}
