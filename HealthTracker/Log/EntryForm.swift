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
    @State private var scanning = false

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
            // When there's nothing to pick, scanning the food is the next
            // step, so both empty states offer it.
            .overlay {
                if foods.isEmpty && !isSearching {
                    ContentUnavailableView {
                        Label("No Foods", systemImage: AppSection.foods.systemImage)
                    } description: {
                        Text("Add foods in the Foods section, or search for Reference Foods, such as apples or flour.")
                    } actions: {
                        scanButton(identifier: "entry-empty-scan-food")
                    }
                } else if isSearching && !foods.contains(where: { $0.matches(searchText) })
                            && referenceFoods.isEmpty && referenceResults.isCurrent(for: searchText) {
                    // `ContentUnavailableView.search(text:)` with an action.
                    ContentUnavailableView {
                        Label("No Results for “\(searchText.trimmed)”", systemImage: "magnifyingglass")
                    } description: {
                        Text("Check the spelling or try a new search, or scan the food.")
                    } actions: {
                        scanButton(identifier: "entry-no-results-scan-food")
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
                    brand: food.brand,
                    basis: food.labelBasis,
                    servings: food.servingSizes,
                    labelNutrients: food.nutrients,
                    initial: food.suggestedAmount,
                    confirmTitle: "Log"
                ) { amount in
                    add(food, amount: amount)
                }
            }
            .navigationDestination(item: $chosenReference) { reference in
                AmountForm(
                    title: reference.name,
                    basis: reference.labelBasis,
                    servings: reference.portions,
                    labelNutrients: reference.nutrients,
                    confirmTitle: "Log"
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
                ToolbarItem(placement: .automatic) { scanFoodButton }
                #else
                ToolbarItem(placement: .primaryAction) { scanFoodButton }
                #endif
            }
            // The scan's food (new, or an existing one used or updated
            // instead, or the one a barcode found) goes straight to
            // choosing its amount. One sheet modifier: two on one view don't
            // reliably present on macOS.
            .sheet(isPresented: $scanning) {
                // Its photos are read now, for the review.
                ScanFoodSheet(reads: .now, undoManager: undoManager) { food in
                    scanning = false
                    chosenFood = food
                }
            }
            // The Scan Food buttons set `scanning`; see `observes(_:)`.
            .observes(scanning)
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }

    /// Scan Food in an empty state. It sets the same `scanning` as the
    /// toolbar button, so the scan goes on to the amount the same way.
    private func scanButton(identifier: String) -> some View {
        Button("Scan Food", systemImage: "barcode.viewfinder") { scanning = true }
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
                if let saved = empty.savedMeal(in: modelContext) {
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
}

extension AmountOptions {
    /// The unit picker's title: "grams (g)", "Serving (30 g)",
    /// "Package (500 g)", "1 cup (244 g)", or a name that already gives its
    /// amount ("250 ml chopped") or has none ("1 slice") as it is.
    func label(for unit: AmountUnit) -> String {
        switch unit {
        case .grams: return String(localized: "grams (g)")
        case .milliliters: return String(localized: "millilitres (ml)")
        case .serving(let name):
            guard let named = rules.namedUnit(for: unit) else { return name }
            let measure = named.measure?.displayText
            switch named.kind {
            // A size with no weight or volume ("1 slice") keeps its own
            // name, which says what it is.
            case .serving:
                return measure.map { String(localized: "Serving (\($0))") } ?? name
            case .package:
                return measure.map { String(localized: "Package (\($0))") } ?? name
            case .other:
                guard let measure, !name.contains(measure) else { return name }
                return "\(name) (\(measure))"
            }
        }
    }

    /// Whether the unit is one of the food's named sizes, counted in halves
    /// with the stepper.
    func isNamed(_ unit: AmountUnit?) -> Bool {
        if case .serving = unit { true } else { false }
    }
}

/// The amounts a label allows, and what each comes to. Shared by the
/// amount sheet and the Log inspector, so both offer the same choices and
/// validation. The rules themselves are HealthCore's `AmountRules`.
struct AmountOptions {
    let basis: LabelBasis
    let servings: [ServingSize]
    let labelNutrients: NutrientValues
    /// The food's name, which tells a drink for the default unit.
    var foodName: String?

    var rules: AmountRules { AmountRules(basis: basis, servings: servings, foodName: foodName) }

    /// Grams and millilitres where they scale, then the named sizes.
    var choices: [AmountUnit] { rules.units }

    /// The amount, or `nil` unless it's a positive quantity that scales.
    func amount(_ choice: AmountUnit?, _ quantity: Double?) -> EntryAmount? {
        guard let choice, let quantity, quantity > 0 else { return nil }
        let amount = choice.amount(quantity)
        return ServingScaler.canScale(amount, basis: basis, servings: servings) ? amount : nil
    }

    /// The nutrient `amount` comes to, formatted, or `nil` when it can't be
    /// worked out or the label doesn't state it.
    func value(of nutrient: Nutrient, for amount: EntryAmount?, energyUnit: EnergyUnit) -> String? {
        guard let amount,
              let factor = try? ServingScaler.factor(for: amount, basis: basis, servings: servings),
              let value = labelNutrients[nutrient]
        else { return nil }
        return nutrient == .energy ? energyUnit.format(kilocalories: value * factor) : nutrient.format(value * factor)
    }
}

/// The unit picker, amount field (with a ½ stepper for named sizes) and a
/// preview of what the amount comes to, for a `Form`. `showsError` explains
/// an invalid amount under the field, for editors that have no Save button
/// to disable. `showsMacros` adds protein, carbohydrate and fat under
/// Energy, for screens that don't list the nutrients anyway.
struct AmountFields: View {
    let options: AmountOptions
    @Binding var choice: AmountUnit?
    @Binding var quantity: Double?
    var amountIdentifier = "entry-amount"
    var showsError = false
    var showsMacros = true
    /// Tracks and moves focus to the amount field.
    var amountFocused: FocusState<Bool>.Binding?
    /// Called after the stepper has changed the amount, for editors that
    /// save in place.
    var onStep: () -> Void = {}

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    /// The macronutrients previewed under Energy.
    private static let macros: [Nutrient] = [.protein, .totalCarbohydrate, .totalFat]

    var body: some View {
        // A pick the user makes converts the number (one of a named size,
        // or the current amount in g or ml). Restoring a stored amount sets
        // `choice` directly, so it keeps its number.
        Picker("Unit", selection: Binding(
            get: { choice },
            set: { newChoice in
                if let newChoice, newChoice != choice,
                   let converted = options.rules.quantity(switching: amount, to: newChoice) {
                    quantity = converted
                }
                choice = newChoice
            }
        )) {
            ForEach(pickerChoices, id: \.self) { choice in
                Text(options.label(for: choice)).tag(Optional(choice))
            }
        }
        .accessibilityIdentifier("amount-unit")
        LabeledContent {
            HStack {
                amountField
                    .accessibilityIdentifier(amountIdentifier)
                if options.isNamed(choice) {
                    Stepper {
                        Text("Amount")
                    } onIncrement: {
                        step(up: true)
                    } onDecrement: {
                        step(up: false)
                    }
                    .labelsHidden()
                    .accessibilityValue(amount?.displayText ?? "")
                    .accessibilityIdentifier("amount-stepper")
                }
            }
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
        let energy = options.value(of: .energy, for: amount, energyUnit: energyUnit) ?? "—"
        LabeledContent("Energy", value: energy)
            .accessibilityIdentifier("amount-energy")
            // A new row for each value: on macOS the row's accessibility
            // value sometimes kept the old energy after the stepper changed
            // it, though the screen showed the new one.
            .id(energy)
        if showsMacros {
            ForEach(Self.macros) { nutrient in
                if let value = options.value(of: nutrient, for: amount, energyUnit: energyUnit) {
                    LabeledContent(nutrient.name, value: value)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var amount: EntryAmount? { options.amount(choice, quantity) }

    /// The offered units, plus the shown one if the label doesn't offer it
    /// (an old entry), so the picker never selects a missing tag.
    private var pickerChoices: [AmountUnit] {
        let choices = options.choices
        guard let choice, !choices.contains(choice) else { return choices }
        return choices + [choice]
    }

    private func step(up: Bool) {
        quantity = AmountRules.halfStep(from: quantity, up: up)
        onStep()
    }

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

/// Chooses how much was eaten, in grams, millilitres or one of the food's
/// named sizes.
struct AmountForm: View {
    let title: String
    var brand: String?
    let basis: LabelBasis
    let servings: [ServingSize]
    let labelNutrients: NutrientValues
    var initial: EntryAmount?
    /// "Log" when adding to the Log, else "Save".
    var confirmTitle: LocalizedStringKey = "Save"
    let onSave: (EntryAmount) -> Void

    @State private var choice: AmountUnit?
    @State private var quantity: Double?

    private var options: AmountOptions {
        AmountOptions(basis: basis, servings: servings, labelNutrients: labelNutrients, foodName: title)
    }

    var body: some View {
        Form {
            // The full name, wrapping: reference food names are long, and a
            // large title truncates them.
            Section {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    if let brand {
                        Text(brand)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("amount-food-name")
            }
            Section {
                AmountFields(options: options, choice: $choice, quantity: $quantity)
            }
        }
        .formStyle(.grouped)
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear(perform: setInitialValues)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(confirmTitle) {
                    if let amount { onSave(amount) }
                }
                .disabled(amount == nil)
                .accessibilityIdentifier("entry-save")
            }
        }
    }

    private var amount: EntryAmount? { options.amount(choice, quantity) }

    /// Starts from HealthCore's default: `initial` while it still scales,
    /// else one of the label's serving, else 100 ml for a drink, else 100 g
    /// or 100 ml, so the picker never shows a unit it doesn't offer (a
    /// recipe ingredient whose food's label changed).
    private func setInitialValues() {
        guard choice == nil else { return }
        if let start = options.rules.defaultAmount(lastAmount: initial) {
            (choice, quantity) = AmountUnit.values(for: start)
        } else {
            choice = options.choices.first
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
                brand: entry.brand,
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
    fileprivate var scanFoodButton: some View {
        Button("Scan Food", systemImage: "barcode.viewfinder") { scanning = true }
            .accessibilityIdentifier("entry-scan-food")
    }
}

