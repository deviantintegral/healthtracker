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

    @State private var searchText = ""
    @State private var selection = Set<PersistentIdentifier>()
    @State private var editing: Food?
    @State private var addingFood = false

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
            Button("Edit…") { editing = food(for: ids.first) }
                .disabled(ids.count != 1)
            Button("Delete", role: .destructive) { delete(ids.compactMap(food(for:))) }
        } primaryAction: { ids in
            editing = food(for: ids.first)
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
                Button("New Food", systemImage: "plus") { addingFood = true }
                    .accessibilityIdentifier("add-food")
            }
        }
        .sheet(isPresented: $addingFood) {
            NewFoodSheet()
        }
        .sheet(item: $editing) { food in
            FoodForm(title: String(localized: "Edit Food"), draft: FoodDraft(food: food)) { draft in
                modelContext.edit(undoManager: undoManager) { draft.apply(to: food) }
            }
        }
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
