import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Where `EntryForm` puts the food it adds.
enum EntryDestination {
    /// An existing meal.
    case meal(Meal)
    /// A meal that isn't stored yet (`EmptyMeal`). It's inserted together
    /// with its first food, in one undoable edit, so cancelling leaves no
    /// empty meal behind.
    case emptyMeal(EmptyMeal)
}

/// Adds a food to a meal: pick a food, then an amount.
struct EntryForm: View {
    let destination: EntryDestination
    /// The presenting window's undo manager, which records the add. A
    /// sheet's own may not be its window's on macOS.
    private let undoManager: UndoManager?
    /// Called after the food is logged.
    private var onLogged: () -> Void = {}

    init(meal: Meal, undoManager: UndoManager?) {
        destination = .meal(meal)
        self.undoManager = undoManager
    }

    init(emptyMeal: EmptyMeal, undoManager: UndoManager?, onLogged: @escaping () -> Void = {}) {
        destination = .emptyMeal(emptyMeal)
        self.undoManager = undoManager
        self.onLogged = onLogged
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(Food.byName) private var foods: [Food]
    @Query(FoodEntry.recentHistory) private var recentHistory: [FoodEntry]

    @State private var searchText = ""
    @State private var chosenFood: Food?
    @State private var chosenReference: ReferenceFood?
    @State private var referenceResults = ReferenceResults()
    @State private var scanning: EntryScan?

    private var isSearching: Bool { !searchText.trimmed.isEmpty }

    private var referenceFoods: [ReferenceFood] {
        isSearching ? referenceResults.foods : []
    }

    var body: some View {
        NavigationStack {
            List {
                if isSearching {
                    ForEach(foods.filter { $0.matches(searchText) }) { food in
                        row(food, identifier: "entry-food-\(food.name)")
                    }
                    ReferenceFoodsSection(results: referenceFoods) { reference in
                        referenceRow(reference)
                    }
                } else {
                    // Sections with nothing in them are left out, so a new
                    // user sees only All Foods.
                    let favorites = foods.filter(\.isFavorite)
                    if !favorites.isEmpty {
                        Section("Favourites") {
                            ForEach(favorites) { food in
                                row(food, identifier: "entry-favorite-\(food.name)")
                            }
                        }
                    }
                    let recents = Food.recents(from: recentHistory)
                    if !recents.isEmpty {
                        Section("Recent") {
                            ForEach(recents) { recent in
                                row(recent.food, lastAmount: recent.lastAmount, identifier: "entry-recent-\(recent.food.name)")
                            }
                        }
                    }
                    Section("All Foods") {
                        ForEach(foods) { food in
                            row(food, identifier: "entry-food-\(food.name)")
                        }
                    }
                }
            }
            // When there's nothing to pick, scanning a label is the next
            // step, so both empty states offer it.
            .overlay {
                if foods.isEmpty && !isSearching {
                    ContentUnavailableView {
                        Label("No Foods", systemImage: AppSection.foods.systemImage)
                    } description: {
                        Text("Add foods in the Foods section, or search for Reference Foods, such as apples or flour.")
                    } actions: {
                        scanButton(identifier: "entry-empty-scan-label")
                    }
                } else if isSearching && !foods.contains(where: { $0.matches(searchText) })
                            && referenceFoods.isEmpty && referenceResults.isCurrent(for: searchText) {
                    // `ContentUnavailableView.search(text:)` with an action.
                    ContentUnavailableView {
                        Label("No Results for “\(searchText.trimmed)”", systemImage: "magnifyingglass")
                    } description: {
                        Text("Check the spelling or try a new search, or scan the food's label.")
                    } actions: {
                        scanButton(identifier: "entry-no-results-scan-label")
                    }
                }
            }
            // Searches the reference foods off the main thread, again
            // whenever the text or the user's copies change.
            .task(id: ReferenceQuery(text: searchText, copied: ReferenceSearch.copiedIDs(foods))) {
                let results = await ReferenceSearch.results(for: searchText, excluding: ReferenceSearch.copiedIDs(foods))
                if !Task.isCancelled { referenceResults = results }
            }
            .searchable(text: $searchText, prompt: "Search Foods")
            .navigationTitle("Add Food")
            .navigationDestination(item: $chosenFood) { food in
                AmountForm(
                    title: food.name,
                    basis: food.labelBasis,
                    servings: food.servingSizes,
                    labelNutrients: food.nutrients,
                    initial: food.suggestedAmount
                ) { amount in
                    add(food, amount: amount)
                }
            }
            .navigationDestination(item: $chosenReference) { reference in
                AmountForm(
                    title: reference.name,
                    basis: reference.labelBasis,
                    servings: reference.portions,
                    labelNutrients: reference.nutrients
                ) { amount in
                    add(reference, amount: amount)
                }
            }
            // The list step has no default button: picking a row is its
            // action, and the amount's Save is the commit (issue #86). In a
            // macOS sheet `.primaryAction` is drawn as the blue default
            // button and takes Return from the search field, so the scan
            // buttons use `.automatic` there: ordinary buttons. On iOS
            // `.primaryAction` is already plain trailing icons.
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                #if os(macOS)
                // One item: a macOS sheet's button row may show only one of
                // several items in the same placement, so two separate
                // items could hide Scan Label.
                ToolbarItem(placement: .automatic) {
                    HStack {
                        scanBarcodeButton
                        scanLabelButton
                    }
                }
                #else
                ToolbarItem(placement: .primaryAction) { scanBarcodeButton }
                ToolbarItem(placement: .primaryAction) { scanLabelButton }
                #endif
            }
            // The scan's food (new, or an existing one used or updated
            // instead, or the one a barcode found) goes straight to
            // choosing its amount. One sheet modifier: two on one view don't
            // reliably present on macOS.
            .sheet(item: $scanning) { scan in
                switch scan {
                case .label:
                    CaptureSheet(undoManager: undoManager) { food in chosenFood = food }
                case .barcode:
                    BarcodeCaptureSheet(undoManager: undoManager) { food in
                        scanning = nil
                        chosenFood = food
                    }
                }
            }
            // The Scan toolbar buttons set `scanning`; see `observes(_:)`.
            .observes(scanning == nil)
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }

    /// Scan Label in an empty state. It sets the same `scanning` as the
    /// toolbar button, so the scan goes on to the amount the same way.
    private func scanButton(identifier: String) -> some View {
        Button("Scan Label", systemImage: "text.viewfinder") { scanning = .label }
            .accessibilityIdentifier(identifier)
    }

    /// A food to choose, with a star to favourite it in place. Recent rows
    /// also show the last amount and its energy.
    private func row(_ food: Food, lastAmount: EntryAmount? = nil, identifier: String) -> some View {
        HStack {
            Button {
                chosenFood = food
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(food.name)
                        if let detail = detail(food, lastAmount: lastAmount) {
                            Text(detail)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(identifier)
            FavoriteButton(food: food)
        }
    }

    /// A reference food to choose, with a star that copies and favourites
    /// it in place.
    private func referenceRow(_ reference: ReferenceFood) -> some View {
        HStack {
            Button {
                chosenReference = reference
            } label: {
                HStack {
                    ReferenceFoodRow(food: reference, energyUnit: energyUnit)
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("entry-reference-\(reference.id)")
            ReferenceFavoriteButton(food: reference)
        }
    }

    /// "Brand · 2 × 1 slice · 180 kcal" ("Recipe · …" for a recipe),
    /// leaving out what's unknown.
    private func detail(_ food: Food, lastAmount: EntryAmount?) -> String? {
        var parts: [String] = []
        if food.isRecipe { parts.append(String(localized: "Recipe")) }
        if let brand = food.brand { parts.append(brand) }
        if let lastAmount {
            parts.append(lastAmount.displayText)
            if let factor = try? ServingScaler.factor(for: lastAmount, basis: food.labelBasis, servings: food.servingSizes),
               let energy = food.nutrients[.energy] {
                parts.append(energyUnit.format(kilocalories: energy * factor))
            }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func add(_ food: Food, amount: EntryAmount) {
        log(amount: amount) { food }
    }

    /// Copies the reference food (or reuses its copy) and logs it, as one
    /// undoable change, so one Undo removes both.
    private func add(_ reference: ReferenceFood, amount: EntryAmount) {
        log(amount: amount) { ReferenceFoodStore.food(for: reference, in: modelContext) }
    }

    /// Logs `amount` of `food()` into the destination meal, in one undoable
    /// edit. An empty meal is inserted along with it, so one Undo removes
    /// the meal, the entry and any food copied for it.
    private func log(amount: EntryAmount, food: () -> Food) {
        let logged = modelContext.edit(undoManager: undoManager) { () -> Bool in
            guard let entry = try? FoodEntry.make(food: food(), amount: amount) else { return false }
            let meal: Meal
            switch destination {
            case .meal(let saved):
                meal = saved
            case .emptyMeal(let empty):
                if let saved = savedMeal(standingInFor: empty) {
                    meal = saved
                } else {
                    // Today the meal takes the minute its first food is
                    // added.
                    meal = Meal(timestamp: empty.time(), timeZone: .current, mealType: empty.mealType, note: empty.note)
                    modelContext.insert(meal)
                }
            }
            modelContext.insert(entry)
            entry.meal = meal
            return true
        }
        if logged { onLogged() }
        dismiss()
    }

    /// For the empty meal standing in for a missing type: a meal of that
    /// type saved since it was shown (another window, iCloud), so the day
    /// doesn't get a second one. A meal added with + is always its own.
    private func savedMeal(standingInFor empty: EmptyMeal) -> Meal? {
        guard case .slot = empty.id, let meals = try? Meal.on(empty.day, in: modelContext) else { return nil }
        let id = EmptyMeals.savedMeal(
            for: empty.mealType,
            among: meals.map { (id: $0.persistentModelID, type: $0.mealType, time: $0.timestamp) }
        )
        return meals.first { $0.persistentModelID == id }
    }
}

/// One way to give an amount: servings of a named size, grams or
/// millilitres.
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

    /// The unit picker's title.
    var label: String {
        switch self {
        case .serving(let name): name
        case .grams: String(localized: "grams (g)")
        case .milliliters: String(localized: "millilitres (ml)")
        }
    }

    /// The choice and quantity that make up `amount`.
    static func values(for amount: EntryAmount) -> (choice: AmountChoice, quantity: Double) {
        switch amount {
        case .servings(let count, let name): (.serving(name), count)
        case .grams(let grams): (.grams, grams)
        case .milliliters(let ml): (.milliliters, ml)
        }
    }
}

/// The amounts a label allows, and what each comes to. Shared by the
/// amount sheet and the Log inspector, so both offer the same choices and
/// validation.
struct AmountOptions {
    let basis: LabelBasis
    let servings: [ServingSize]
    let labelNutrients: NutrientValues

    /// Only amounts that scale against this label are offered.
    var choices: [AmountChoice] {
        let all = ServingScaler.allServings(basis: basis, servings: servings).map { AmountChoice.serving($0.name) } + [.grams, .milliliters]
        return all.filter { ServingScaler.canScale($0.amount(1), basis: basis, servings: servings) }
    }

    /// The amount, or `nil` unless it's a positive quantity that scales.
    func amount(_ choice: AmountChoice?, _ quantity: Double?) -> EntryAmount? {
        guard let choice, let quantity, quantity > 0 else { return nil }
        let amount = choice.amount(quantity)
        return ServingScaler.canScale(amount, basis: basis, servings: servings) ? amount : nil
    }

    /// The energy `amount` comes to, formatted, or "—".
    func energy(of amount: EntryAmount?, in unit: EnergyUnit) -> String {
        guard let amount,
              let factor = try? ServingScaler.factor(for: amount, basis: basis, servings: servings),
              let energy = labelNutrients[.energy]
        else { return "—" }
        return unit.format(kilocalories: energy * factor)
    }
}

/// The unit picker, amount field and energy preview, for a `Form`.
/// `showsError` explains an invalid amount under the field, for editors
/// that have no Save button to disable.
struct AmountFields: View {
    let options: AmountOptions
    @Binding var choice: AmountChoice?
    @Binding var quantity: Double?
    var amountIdentifier = "entry-amount"
    var showsError = false
    /// Tracks and moves focus to the amount field.
    var amountFocused: FocusState<Bool>.Binding?

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        Picker("Unit", selection: $choice) {
            ForEach(options.choices, id: \.self) { choice in
                Text(choice.label).tag(Optional(choice))
            }
        }
        LabeledContent {
            amountField
                .accessibilityIdentifier(amountIdentifier)
        } label: {
            Text("Amount")
            // In the field's row rather than a row of its own: on iPad,
            // inserting a form row while the field had focus hung the app.
            if showsError, amount == nil {
                Label("Enter an amount greater than zero.", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("\(amountIdentifier)-error")
            }
        }
        LabeledContent("Energy", value: options.energy(of: amount, in: energyUnit))
    }

    private var amount: EntryAmount? { options.amount(choice, quantity) }

    @ViewBuilder
    private var amountField: some View {
        if let amountFocused {
            NumberField(title: "Amount", value: $quantity)
                .focused(amountFocused)
        } else {
            NumberField(title: "Amount", value: $quantity)
        }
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

    @State private var choice: AmountChoice?
    @State private var quantity: Double?

    private var options: AmountOptions {
        AmountOptions(basis: basis, servings: servings, labelNutrients: labelNutrients)
    }

    var body: some View {
        Form {
            AmountFields(options: options, choice: $choice, quantity: $quantity)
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

    private var amount: EntryAmount? { options.amount(choice, quantity) }

    /// Starts from `initial`, or from one of the first offered unit when
    /// there is no initial amount or the label can no longer convert it (a
    /// recipe ingredient whose food's label changed), so the picker never
    /// shows a unit it doesn't offer.
    private func setInitialValues() {
        guard choice == nil else { return }
        let initial = initial.flatMap { ServingScaler.canScale($0, basis: basis, servings: servings) ? $0 : nil }
        if let initial {
            (choice, quantity) = AmountChoice.values(for: initial)
        } else {
            choice = options.choices.first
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

extension EntryForm {
    fileprivate var scanBarcodeButton: some View {
        Button("Scan Barcode", systemImage: "barcode.viewfinder") { scanning = .barcode }
            .accessibilityIdentifier("entry-scan-barcode")
    }

    fileprivate var scanLabelButton: some View {
        Button("Scan Label", systemImage: "text.viewfinder") { scanning = .label }
            .accessibilityIdentifier("entry-scan-label")
    }
}

/// Which scan Add Food's toolbar started.
private enum EntryScan: Identifiable {
    case label
    case barcode

    var id: Self { self }
}
