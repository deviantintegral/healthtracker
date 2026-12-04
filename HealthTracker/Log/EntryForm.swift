import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Adds a food to a meal: pick a food, then an amount.
struct EntryForm: View {
    let meal: Meal

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(Food.byName) private var foods: [Food]

    @State private var searchText = ""
    @State private var chosenFood: Food?
    @State private var scanning = false

    var body: some View {
        NavigationStack {
            List(foods.filter { $0.matches(searchText) }) { food in
                Button {
                    chosenFood = food
                } label: {
                    LabeledContent(food.name, value: food.brand ?? "")
                }
                .accessibilityIdentifier("entry-food-\(food.name)")
            }
            .overlay {
                if foods.isEmpty {
                    ContentUnavailableView("No Foods", systemImage: AppSection.foods.systemImage, description: Text("Add foods in the Foods section first."))
                }
            }
            .searchable(text: $searchText, prompt: "Search Foods")
            .navigationTitle("Add Food")
            .navigationDestination(item: $chosenFood) { food in
                AmountForm(
                    title: food.name,
                    basis: food.labelBasis,
                    servings: food.servingSizes,
                    labelNutrients: food.nutrients
                ) { amount in
                    add(food, amount: amount)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Scan Label", systemImage: "text.viewfinder") { scanning = true }
                        .accessibilityIdentifier("entry-scan-label")
                }
            }
            // A food saved from a scan goes straight to choosing its amount.
            .sheet(isPresented: $scanning) {
                CaptureSheet { food in chosenFood = food }
            }
            // Toolbar actions set this state; reading it here makes the view
            // re-render so macOS presents it (issue #34). Replace with
            // `.observes(...)` once #41 is on main.
            .onChange(of: scanning) {}
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }

    private func add(_ food: Food, amount: EntryAmount) {
        modelContext.edit(undoManager: undoManager) {
            guard let entry = try? FoodEntry.make(food: food, amount: amount) else { return }
            modelContext.insert(entry)
            entry.meal = meal
        }
        dismiss()
    }
}

/// Chooses how much was eaten: servings of a named size, or grams or
/// millilitres when the label allows converting them.
struct AmountForm: View {
    let title: String
    let basis: LabelBasis
    let servings: [ServingSize]
    let labelNutrients: NutrientValues
    var initial: EntryAmount?
    let onSave: (EntryAmount) -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var choice: AmountChoice?
    @State private var quantity: Double?

    enum AmountChoice: Hashable {
        case serving(String)
        case grams
        case milliliters

        func amount(_ quantity: Double) -> EntryAmount {
            switch self {
            case .serving(let name): .servings(quantity, servingName: name)
            case .grams: .grams(quantity)
            case .milliliters: .milliliters(quantity)
            }
        }
    }

    var body: some View {
        Form {
            Picker("Unit", selection: $choice) {
                ForEach(choices, id: \.self) { choice in
                    Text(label(for: choice)).tag(Optional(choice))
                }
            }
            LabeledContent("Amount") {
                NumberField(title: "Amount", value: $quantity)
                    .accessibilityIdentifier("entry-amount")
            }
            LabeledContent("Energy", value: energyPreview)
        }
        .formStyle(.grouped)
        .navigationTitle(title)
        .onAppear(perform: setInitialValues)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if let amount { onSave(amount) }
                }
                .disabled(amount == nil)
                .accessibilityIdentifier("entry-save")
            }
        }
    }

    /// Only amounts that scale against this label are offered.
    private var choices: [AmountChoice] {
        let all = ServingScaler.allServings(basis: basis, servings: servings).map { AmountChoice.serving($0.name) } + [.grams, .milliliters]
        return all.filter { ServingScaler.canScale($0.amount(1), basis: basis, servings: servings) }
    }

    private var amount: EntryAmount? {
        guard let choice, let quantity, quantity > 0 else { return nil }
        let amount = choice.amount(quantity)
        return ServingScaler.canScale(amount, basis: basis, servings: servings) ? amount : nil
    }

    private var energyPreview: String {
        guard let amount,
              let factor = try? ServingScaler.factor(for: amount, basis: basis, servings: servings),
              let energy = labelNutrients[.energy]
        else { return "—" }
        return energyUnit.format(kilocalories: energy * factor)
    }

    private func label(for choice: AmountChoice) -> String {
        switch choice {
        case .serving(let name): name
        case .grams: String(localized: "grams (g)")
        case .milliliters: String(localized: "millilitres (ml)")
        }
    }

    private func setInitialValues() {
        guard choice == nil else { return }
        switch initial {
        case .servings(let count, let name):
            choice = .serving(name)
            quantity = count
        case .grams(let grams):
            choice = .grams
            quantity = grams
        case .milliliters(let ml):
            choice = .milliliters
            quantity = ml
        case nil:
            choice = choices.first
            quantity = 1
        }
    }
}

/// Edits an existing entry's amount against its logged snapshot.
struct EntryAmountEditor: View {
    let entry: FoodEntry

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            AmountForm(
                title: entry.name,
                basis: entry.snapshotBasis,
                servings: entry.snapshotServingSizes,
                labelNutrients: entry.labelNutrients,
                initial: entry.amount
            ) { amount in
                modelContext.edit(undoManager: undoManager) {
                    try? entry.setAmount(amount)
                }
                dismiss()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 260)
        #endif
    }
}
