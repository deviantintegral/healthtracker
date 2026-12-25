import HealthCore
import SwiftUI

/// One selected item in an inspector: a title naming it, an optional
/// summary line, then grouped details (`Section`s of `LabeledContent` or
/// fields). Every section's inspector uses it, so they look the same.
struct InspectorPane<Content: View>: View {
    let title: String
    var summary: String?
    @ViewBuilder let content: Content

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("inspector-title")
                    if let summary {
                        Text(summary)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("inspector-summary")
                    }
                }
                // Long names wrap instead of truncating.
                .fixedSize(horizontal: false, vertical: true)
            }
            content
        }
        .formStyle(.grouped)
    }
}

/// The inspector with nothing selected. `hint` says what selecting
/// something there would show.
struct InspectorEmptyState: View {
    var hint: LocalizedStringKey?

    var body: some View {
        ContentUnavailableView {
            Label("Nothing Selected", systemImage: "sidebar.trailing")
        } description: {
            if let hint { Text(hint) }
        }
        .accessibilityIdentifier("inspector-empty")
    }
}

/// The inspector with several items selected. Inspectors edit one item at
/// a time.
struct InspectorMultipleSelection: View {
    let count: Int

    var body: some View {
        ContentUnavailableView {
            Label("\(count) Items Selected", systemImage: "square.stack")
        } description: {
            Text("Select one item to see its details.")
        }
        .accessibilityIdentifier("inspector-multiple")
    }
}

/// A nutrient and its amount, as Today shows them: energy in the user's
/// unit, sub-nutrients indented, and "≥" when the value is a lower bound.
struct InspectorNutrientRow: View {
    let nutrient: Nutrient
    let amount: Double
    var incomplete = false
    let energyUnit: EnergyUnit

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        LabeledContent {
            Text((incomplete ? "≥ " : "") + value)
                // Under the name, not beside it, at accessibility sizes.
                .padding(.leading, dynamicTypeSize.isAccessibilitySize ? indent : 0)
        } label: {
            Text(nutrient.name)
                .padding(.leading, indent)
        }
    }

    private var indent: CGFloat { CGFloat(nutrient.labelIndent) * 12 }

    private var value: String {
        nutrient == .energy ? energyUnit.format(kilocalories: amount) : nutrient.format(amount)
    }
}
