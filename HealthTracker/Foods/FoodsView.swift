import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The food library: search, add, edit and delete foods.
struct FoodsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(Food.byName) private var foods: [Food]
    @Binding var newItem: NewItem?

    @State private var searchText = ""
    @State private var selection = Set<PersistentIdentifier>()
    @State private var sheet: FoodSheet?

    private var filteredFoods: [Food] { foods.filter { $0.matches(searchText) } }

    var body: some View {
        List(selection: $selection) {
            ForEach(filteredFoods) { food in
                FoodRow(food: food, energyUnit: energyUnit)
            }
            .onDelete { offsets in
                delete(offsets.map { filteredFoods[$0] })
            }
        }
        .contextMenu(forSelectionType: PersistentIdentifier.self) { ids in
            Button("Edit…") { sheet = food(for: ids.first).map(FoodSheet.edit) }
                .disabled(ids.count != 1)
            Button("Delete", role: .destructive) { delete(ids.compactMap(food(for:))) }
        } primaryAction: { ids in
            sheet = food(for: ids.first).map(FoodSheet.edit)
        }
        #if os(macOS)
        .onDeleteCommand { delete(selection.compactMap(food(for:))) }
        #endif
        .searchable(text: $searchText, prompt: "Search Foods")
        .overlay {
            if foods.isEmpty {
                ContentUnavailableView {
                    Label("No Foods", systemImage: AppSection.foods.systemImage)
                } description: {
                    Text("Add a food from its nutrition label.")
                }
            } else if filteredFoods.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .navigationTitle(AppSection.foods.title)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("New Food", systemImage: "plus") { ToolbarProbe.shared.note("food-action"); sheet = .new }
                    .accessibilityIdentifier("add-food")
            }
        }
        // One sheet per screen: separate sheet modifiers on one view, or on a
        // view and its ancestor, don't reliably present on macOS.
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .new:
                NewFoodSheet().onAppear { ToolbarProbe.shared.note("food-form") }
            case .edit(let food):
                FoodForm(title: String(localized: "Edit Food"), draft: FoodDraft(food: food)) { draft in
                    modelContext.edit(undoManager: undoManager) { draft.apply(to: food) }
                }
            }
        }
        .onNewItem(.food, request: $newItem) { sheet = .new }
        .onChange(of: sheet == nil) { _, isNil in ToolbarProbe.shared.note("food-state-\(isNil ? "nil" : "set")") }
    }

    private func food(for id: PersistentIdentifier?) -> Food? {
        foods.first { $0.persistentModelID == id }
    }

    private func delete(_ foods: [Food]) {
        modelContext.edit(undoManager: undoManager) {
            for food in foods {
                modelContext.delete(food)
            }
        }
        selection.removeAll()
    }
}

private enum FoodSheet: Identifiable {
    case new
    case edit(Food)

    var id: PersistentIdentifier? {
        switch self {
        case .new: nil
        case .edit(let food): food.persistentModelID
        }
    }
}

/// The New Food form, used by the Foods toolbar and File > New Food.
struct NewFoodSheet: View {
    var draft = FoodDraft()

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        FoodForm(title: String(localized: "New Food"), draft: draft) { draft in
            modelContext.edit(undoManager: undoManager) {
                modelContext.insert(draft.makeFood())
            }
        }
    }
}

private struct FoodRow: View {
    let food: Food
    let energyUnit: EnergyUnit

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(food.name)
            HStack(spacing: 4) {
                if let brand = food.brand {
                    Text(brand)
                    Text(verbatim: "·")
                }
                Text(summary)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("food-row-\(food.name)")
    }

    private var summary: String {
        let energy = food.nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? String(localized: "Energy unknown")
        return switch food.labelBasis {
        case .serving(let serving): "\(energy) per \(serving.name)"
        case .per100Grams: "\(energy) per 100 g"
        case .per100Milliliters: "\(energy) per 100 ml"
        }
    }
}
