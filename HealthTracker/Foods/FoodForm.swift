import HealthCore
import SwiftUI

/// Add or edit a food. Edits a draft; `onSave` receives it on Save.
struct FoodForm: View {
    let title: String
    let onSave: (FoodDraft) -> Void

    @State private var draft: FoodDraft
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    init(title: String, draft: FoodDraft = FoodDraft(), onSave: @escaping (FoodDraft) -> Void) {
        self.title = title
        self.onSave = onSave
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $draft.name)
                        .accessibilityIdentifier("food-name")
                    TextField("Brand", text: $draft.brand)
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                }

                Section {
                    Picker("Values Are", selection: $draft.basisKind) {
                        ForEach(FoodDraft.BasisKind.allCases) { Text($0.title).tag($0) }
                    }
                    if draft.basisKind == .serving {
                        TextField("Serving Name", text: $draft.servingName)
                        amountField("Serving Weight", value: $draft.servingGrams, unit: "g")
                        amountField("Serving Volume", value: $draft.servingMilliliters, unit: "ml")
                    }
                } header: {
                    Text("Label")
                } footer: {
                    Text("Enter values exactly as the label states them. Add the serving weight to log this food in grams.")
                }

                servingSizesSection

                Section("Nutrition \(basisDescription)") {
                    ForEach(Nutrient.allCases) { nutrient in
                        nutrientField(nutrient)
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                    .accessibilityIdentifier("food-save")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 460, idealWidth: 500, minHeight: 560, idealHeight: 680)
        #endif
    }

    private var basisDescription: String {
        switch draft.basisKind {
        case .serving: String(localized: "per \(draft.servingName.trimmed)")
        case .per100Grams: String(localized: "per 100 g")
        case .per100Milliliters: String(localized: "per 100 ml")
        }
    }

    private var servingSizesSection: some View {
        Section {
            // Index identity keeps focus while the name is being typed.
            ForEach(draft.servingSizes.indices, id: \.self) { index in
                HStack {
                    TextField("Name", text: $draft.servingSizes[index].name)
                    amountField("Weight", value: $draft.servingSizes[index].grams, unit: "g")
                }
            }
            .onDelete { draft.servingSizes.remove(atOffsets: $0) }
            Button("Add Serving Size") {
                draft.servingSizes.append(ServingSize(name: ""))
            }
        } header: {
            Text("Other Serving Sizes")
        } footer: {
            Text("For example \"1 cup\" weighing 80 g.")
        }
    }

    private func amountField(_ label: LocalizedStringKey, value: Binding<Double?>, unit: String) -> some View {
        LabeledContent(label) {
            HStack {
                TextField(label, value: value, format: .number)
                    .multilineTextAlignment(.trailing)
                    .labelsHidden()
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                Text(unit).foregroundStyle(.secondary)
            }
        }
    }

    private func nutrientField(_ nutrient: Nutrient) -> some View {
        let isEnergy = nutrient == .energy
        let unit = isEnergy ? energyUnit.rawValue : nutrient.unit.symbol
        let binding = Binding<Double?>(
            get: {
                guard let value = draft.nutrients[nutrient] else { return nil }
                return isEnergy ? energyUnit.value(fromKilocalories: value) : value
            },
            set: { newValue in
                draft.nutrients[nutrient] = newValue.map { isEnergy ? energyUnit.kilocalories(from: $0) : $0 }
            }
        )
        return LabeledContent {
            HStack {
                TextField(nutrient.name, value: binding, format: .number)
                    .multilineTextAlignment(.trailing)
                    .labelsHidden()
                    #if os(iOS)
                    .keyboardType(.decimalPad)
                    #endif
                    .accessibilityIdentifier("food-\(nutrient.rawValue)")
                Text(unit).foregroundStyle(.secondary)
            }
        } label: {
            Text(nutrient.name)
                .padding(.leading, CGFloat(nutrient.labelIndent) * 12)
        }
    }
}

#Preview {
    FoodForm(title: "New Food") { _ in }
}
