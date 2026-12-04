import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Meals for one day, with day navigation.
struct LogView: View {
    @Binding var newItem: NewItem?

    @State private var day = LoggedDay.today
    /// Today as of the last day change, to tell whether `day` was showing
    /// today when the date moved on.
    @State private var lastToday = LoggedDay.today
    @State private var sheet: LogSheet?

    var body: some View {
        DayMealsList(day: day) { sheet = $0 }
            .safeAreaInset(edge: .top, spacing: 0) {
                DayNavigationBar(day: $day)
                    .background(.bar)
            }
            .navigationTitle(AppSection.log.title)
            #if os(iOS)
            // A large title scrolls under the day-navigation inset and is
            // hidden by it, so Log uses the inline title.
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("New Meal", systemImage: "plus") { sheet = .newMeal }
                        .accessibilityIdentifier("add-meal")
                }
            }
            .focusedSceneValue(\.logDay, $day)
            // The only sheet on this screen: meal sections ask for theirs
            // through `present`, because nested sheet modifiers don't
            // reliably present on macOS.
            .sheet(item: $sheet) { sheet in
                switch sheet {
                case .newMeal: MealForm(day: day)
                case .addEntry(let meal): EntryForm(meal: meal)
                case .editMeal(let meal): MealForm(meal: meal)
                case .editEntry(let entry): EntryAmountEditor(entry: entry)
                }
            }
            .onNewItem(.meal, request: $newItem) { sheet = .newMeal }
            // The toolbar button sets `sheet`; see `observes(_:)`.
            .observes(sheet == nil)
            // Follow the date past midnight if the Log was showing today;
            // stay on any other day the user picked.
            .onDayChange {
                let today = LoggedDay.today
                if day == lastToday { day = today }
                lastToday = today
            }
    }
}

/// A form the Log screen can show.
private enum LogSheet: Identifiable {
    case newMeal
    case addEntry(Meal)
    case editMeal(Meal)
    case editEntry(FoodEntry)

    enum ID: Hashable {
        case newMeal
        case addEntry(PersistentIdentifier)
        case editMeal(PersistentIdentifier)
        case editEntry(PersistentIdentifier)
    }

    var id: ID {
        switch self {
        case .newMeal: .newMeal
        case .addEntry(let meal): .addEntry(meal.persistentModelID)
        case .editMeal(let meal): .editMeal(meal.persistentModelID)
        case .editEntry(let entry): .editEntry(entry.persistentModelID)
        }
    }
}

private struct DayMealsList: View {
    let day: LoggedDay
    let present: (LogSheet) -> Void
    @Query private var candidates: [Meal]

    init(day: LoggedDay, present: @escaping (LogSheet) -> Void) {
        self.day = day
        self.present = present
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
                MealSection(meal: meal, present: present)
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
    let present: (LogSheet) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    @State private var confirmingDelete = false

    var body: some View {
        Section {
            ForEach(meal.sortedEntries) { entry in
                Button {
                    present(.editEntry(entry))
                } label: {
                    EntryRow(entry: entry, energyUnit: energyUnit)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("entry-row-\(entry.name)")
                .contextMenu {
                    Button("Edit Amount…") { present(.editEntry(entry)) }
                    Button("Delete", role: .destructive) { delete(entry) }
                }
            }
            .onDelete { offsets in
                let entries = meal.sortedEntries
                for index in offsets { delete(entries[index]) }
            }
            Button("Add Food", systemImage: "plus") { present(.addEntry(meal)) }
                .accessibilityIdentifier("add-entry")
        } header: {
            HStack {
                Text("\(meal.mealType.name) · \(meal.timestamp.formatted(date: .omitted, time: .shortened))")
                    .accessibilityIdentifier("meal-header")
                Spacer()
                Text(energyUnit.format(kilocalories: meal.nutrients[.energy] ?? 0))
                Menu("Meal Actions", systemImage: "ellipsis.circle") {
                    Button("Edit Meal…") { present(.editMeal(meal)) }
                    Button("Delete Meal…", role: .destructive) { confirmingDelete = true }
                }
                .labelStyle(.iconOnly)
                .fixedSize()
            }
        }
        .confirmationDialog("Delete this meal and its foods?", isPresented: $confirmingDelete) {
            Button("Delete Meal", role: .destructive) {
                // Through HealthRecords, so each entry's Health samples are
                // deleted too.
                modelContext.edit(undoManager: undoManager) { HealthRecords.delete(meal, in: modelContext) }
            }
        }
    }

    private func delete(_ entry: FoodEntry) {
        modelContext.edit(undoManager: undoManager) { HealthRecords.delete(entry, in: modelContext) }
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
