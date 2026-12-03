import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Meals for one day, with day navigation.
struct LogView: View {
    @State private var day = LoggedDay.today
    @State private var addingMeal = false

    var body: some View {
        DayMealsList(day: day)
            .safeAreaInset(edge: .top, spacing: 0) {
                DayNavigationBar(day: $day)
                    .background(.bar)
            }
            .navigationTitle(AppSection.log.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New Meal", systemImage: "plus") { addingMeal = true }
                        .accessibilityIdentifier("add-meal")
                }
            }
            .focusedSceneValue(\.logDay, $day)
            .sheet(isPresented: $addingMeal) {
                MealForm(day: day)
            }
    }
}

private struct DayMealsList: View {
    let day: LoggedDay
    @Query private var candidates: [Meal]

    init(day: LoggedDay) {
        self.day = day
        _candidates = Query(Meal.candidates(for: day))
    }

    /// Grouped by meal type, then in time order.
    private var meals: [Meal] {
        let order = Dictionary(uniqueKeysWithValues: MealType.allCases.enumerated().map { ($1, $0) })
        return candidates
            .filter { $0.loggedDay == day }
            .sorted { (order[$0.mealType]!, $0.timestamp) < (order[$1.mealType]!, $1.timestamp) }
    }

    var body: some View {
        List {
            ForEach(meals) { meal in
                MealSection(meal: meal)
            }
        }
        .overlay {
            if meals.isEmpty {
                ContentUnavailableView {
                    Label("No Meals", systemImage: AppSection.log.systemImage)
                } description: {
                    Text("Add a meal to start logging this day.")
                }
            }
        }
    }
}

private struct MealSection: View {
    let meal: Meal

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    @State private var addingEntry = false
    @State private var editingMeal = false
    @State private var editingEntry: FoodEntry?
    @State private var confirmingDelete = false

    var body: some View {
        Section {
            ForEach(meal.sortedEntries) { entry in
                Button {
                    editingEntry = entry
                } label: {
                    EntryRow(entry: entry, energyUnit: energyUnit)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Edit Amount…") { editingEntry = entry }
                    Button("Delete", role: .destructive) { delete(entry) }
                }
            }
            .onDelete { offsets in
                let entries = meal.sortedEntries
                for index in offsets { delete(entries[index]) }
            }
            Button("Add Food", systemImage: "plus") { addingEntry = true }
                .accessibilityIdentifier("add-entry")
        } header: {
            HStack {
                Text("\(meal.mealType.name) · \(meal.timestamp.formatted(date: .omitted, time: .shortened))")
                Spacer()
                Text(energyUnit.format(kilocalories: meal.nutrients[.energy] ?? 0))
                Menu("Meal Actions", systemImage: "ellipsis.circle") {
                    Button("Edit Meal…") { editingMeal = true }
                    Button("Delete Meal…", role: .destructive) { confirmingDelete = true }
                }
                .labelStyle(.iconOnly)
                .fixedSize()
            }
        }
        .sheet(isPresented: $addingEntry) { EntryForm(meal: meal) }
        .sheet(isPresented: $editingMeal) { MealForm(meal: meal) }
        .sheet(item: $editingEntry) { EntryAmountEditor(entry: $0) }
        .confirmationDialog("Delete this meal and its foods?", isPresented: $confirmingDelete) {
            Button("Delete Meal", role: .destructive) {
                modelContext.edit(undoManager: undoManager) { modelContext.delete(meal) }
            }
        }
    }

    private func delete(_ entry: FoodEntry) {
        modelContext.edit(undoManager: undoManager) { modelContext.delete(entry) }
    }
}

private struct EntryRow: View {
    let entry: FoodEntry
    let energyUnit: EnergyUnit

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name)
                Text(amountDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(entry.nutrients[.energy].map { energyUnit.format(kilocalories: $0) } ?? "—")
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var amountDescription: String {
        switch entry.amount {
        case .servings(let count, let name): "\(count.formatted()) × \(name)"
        case .grams(let grams): "\(grams.formatted()) g"
        case .milliliters(let ml): "\(ml.formatted()) ml"
        }
    }
}
