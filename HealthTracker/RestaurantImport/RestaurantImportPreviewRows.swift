import HealthCore
import SwiftUI

/// A column of the menu: its header as printed, and what it was read as.
struct RestaurantImportPreviewColumnRow: View {
    let table: Int
    let index: Int
    let column: MenuDraft.Column
    let setRole: (MenuColumnRole) -> Void

    var body: some View {
        // The picker goes under a header too long to sit beside it.
        ViewThatFits(in: .horizontal) {
            HStack {
                header
                Spacer()
                picker
            }
            VStack(alignment: .leading) {
                header
                picker
            }
        }
    }

    private var title: String {
        column.headerText.isEmpty ? String(localized: "Column \(index + 1)") : column.headerText
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: title)
            if column.roleSource == .modelGuess {
                Label("Guess", systemImage: "sparkles")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    // One element: on iPad the icon was its own, "Sparkle".
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Guess")
                    .accessibilityIdentifier("restaurant-preview-guess-\(table)-\(index)")
            }
        }
    }

    private var picker: some View {
        Picker(selection: Binding(get: { column.role }, set: { setRole($0) })) {
            Text("Not Used").tag(MenuColumnRole.notUsed)
            Text("Serving Size").tag(MenuColumnRole.servingSize)
            // Only while a column is read as one: choosing it means nothing
            // more than Not Used.
            if column.role == .percentDailyValue {
                Text("% Daily Value").tag(MenuColumnRole.percentDailyValue)
            }
            Divider()
            ForEach(Nutrient.allCases) { nutrient in
                Text(nutrient.name).tag(MenuColumnRole.nutrient(nutrient))
            }
        } label: {
            // Hidden, and what VoiceOver reads. An `accessibilityLabel` as
            // well made it say the header twice.
            column.roleSource == .modelGuess ? Text("\(title), guess") : Text(verbatim: title)
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
        .accessibilityIdentifier("restaurant-preview-column-\(table)-\(index)")
    }
}

/// A food found on the menu, with its serving and energy.
struct RestaurantImportPreviewFoodRow: View {
    let item: RestaurantMenuItem
    /// Why to check it, in the To Check section.
    let reasons: [String]
    /// Marks a food under its heading that is also in To Check.
    let needsCheck: Bool
    let energyUnit: EnergyUnit

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.name)
                if let serving = item.servingText, !serving.isEmpty {
                    Text(verbatim: serving)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(reasons, id: \.self) { reason in
                    Label {
                        Text(verbatim: reason)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    .font(.subheadline)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer()
            if needsCheck {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityLabel("Needs checking")
            }
            if let energy = item.nutrients[.energy] {
                Text(energyUnit.format(kilocalories: energy))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
