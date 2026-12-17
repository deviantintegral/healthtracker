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

extension AmountUnit {
    /// The unit picker's title.
    var label: String {
        switch self {
        case .grams: String(localized: "grams (g)")
        case .milliliters: String(localized: "millilitres (ml)")
        case .serving(let name): name
        }
    }
}

extension AmountPreset {
    /// The button's title: "Serving · 30 g", "Package · 500 g",
    /// "1 cup · 250 ml" or, for a name that gives its amount, "1 cup (60 g)".
    var title: String {
        let text = amount.displayText
        return switch kind {
        case .serving: String(localized: "Serving · \(text)")
        case .package: String(localized: "Package · \(text)")
        // A name that already gives the amount, such as "1 cup (60 g)",
        // isn't repeated as "1 cup (60 g) · 60 g".
        case .other(let name) where name.contains(text): name
        case .other(let name): String(localized: "\(name) · \(text)")
        }
    }

    /// What VoiceOver reads, in words: "Serving, 30 grams".
    var spokenTitle: String {
        let spoken = spokenAmount
        return switch kind {
        case .serving: String(localized: "Serving, \(spoken)")
        case .package: String(localized: "Package, \(spoken)")
        case .other(let name): String(localized: "\(name), \(spoken)")
        }
    }

    private var spokenAmount: String {
        switch amount {
        case .grams(let grams):
            Measurement(value: grams, unit: UnitMass.grams)
                .formatted(.measurement(width: .wide, usage: .asProvided))
        case .milliliters(let ml):
            Measurement(value: ml, unit: UnitVolume.milliliters)
                .formatted(.measurement(width: .wide, usage: .asProvided))
        case .servings:
            amount.displayText
        }
    }
}

/// The amounts a label allows, and what each comes to. Shared by the
/// amount sheet and the Log inspector, so both offer the same choices and
/// validation. The rules themselves are HealthCore's `AmountRules`.
struct AmountOptions {
    let basis: LabelBasis
    let servings: [ServingSize]
    let labelNutrients: NutrientValues

    var rules: AmountRules { AmountRules(basis: basis, servings: servings) }

    /// Grams and millilitres where they scale, then servings with no weight
    /// or volume.
    var choices: [AmountUnit] { rules.units }

    /// The food's serving, package and other sizes as one-tap amounts.
    var presets: [AmountPreset] { rules.presets }

    /// The amount, or `nil` unless it's a positive quantity that scales.
    func amount(_ choice: AmountUnit?, _ quantity: Double?) -> EntryAmount? {
        guard let choice, let quantity, quantity > 0 else { return nil }
        let amount = choice.amount(quantity)
        return ServingScaler.canScale(amount, basis: basis, servings: servings) ? amount : nil
    }

    /// The unit and quantity that show `amount`: in grams or millilitres
    /// when its serving has a weight or volume.
    func values(showing amount: EntryAmount) -> (AmountUnit, Double) {
        AmountUnit.values(for: rules.converted(amount))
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

/// The unit picker, amount field, preset buttons and energy preview, for a
/// `Form`. `showsError` explains an invalid amount under the field, for
/// editors that have no Save button to disable.
struct AmountFields: View {
    let options: AmountOptions
    @Binding var choice: AmountUnit?
    @Binding var quantity: Double?
    var amountIdentifier = "entry-amount"
    var showsError = false
    /// Tracks and moves focus to the amount field.
    var amountFocused: FocusState<Bool>.Binding?
    /// Called after a preset has set the unit and amount, for editors that
    /// save in place.
    var onPreset: () -> Void = {}

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        Picker("Unit", selection: $choice) {
            ForEach(pickerChoices, id: \.self) { choice in
                Text(choice.label).tag(Optional(choice))
            }
        }
        .accessibilityIdentifier("amount-unit")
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
        let presets = options.presets
        if !presets.isEmpty {
            // One row when the buttons fit, else one each, so no title
            // truncates at larger text sizes.
            ViewThatFits(in: .horizontal) {
                HStack { presetButtons(presets) }
                VStack(alignment: .leading) { presetButtons(presets) }
            }
        }
        LabeledContent("Energy", value: options.energy(of: amount, in: energyUnit))
    }

    private var amount: EntryAmount? { options.amount(choice, quantity) }

    /// The offered units, plus the shown one if the label doesn't offer it
    /// (an old entry), so the picker never selects a missing tag.
    private var pickerChoices: [AmountUnit] {
        let choices = options.choices
        guard let choice, !choices.contains(choice) else { return choices }
        return choices + [choice]
    }

    /// Bordered, so each is its own tap target in a form row. A tap sets
    /// the unit and the amount together.
    @ViewBuilder
    private func presetButtons(_ presets: [AmountPreset]) -> some View {
        ForEach(Array(presets.enumerated()), id: \.offset) { _, preset in
            Button(preset.title) {
                (choice, quantity) = AmountUnit.values(for: preset.amount)
                onPreset()
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(preset.spokenTitle)
            .accessibilityIdentifier(Self.identifier(of: preset, in: presets))
        }
    }

    /// `amount-preset-serving`, `amount-preset-package`, or
    /// `amount-preset-<n>` for the nth other size, counting from 0.
    private static func identifier(of preset: AmountPreset, in presets: [AmountPreset]) -> String {
        switch preset.kind {
        case .serving:
            return "amount-preset-serving"
        case .package:
            return "amount-preset-package"
        case .other:
            let others = presets.filter {
                if case .other = $0.kind { true } else { false }
            }
            return "amount-preset-\(others.firstIndex(of: preset) ?? 0)"
        }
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

/// Chooses how much was eaten, in grams or millilitres where the label
/// allows, with the food's sizes as presets.
struct AmountForm: View {
    let title: String
    let basis: LabelBasis
    let servings: [ServingSize]
    let labelNutrients: NutrientValues
    var initial: EntryAmount?
    /// Rows above the amount, in their own section: the logged-food
    /// editor's Meal and Date.
    var leading: AnyView?
    let onSave: (EntryAmount) -> Void

    @State private var choice: AmountUnit?
    @State private var quantity: Double?

    private var options: AmountOptions {
        AmountOptions(basis: basis, servings: servings, labelNutrients: labelNutrients)
    }

    var body: some View {
        Form {
            if let leading {
                Section { leading }
            }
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

    /// Starts from `initial` in grams or millilitres while it still scales,
    /// else from HealthCore's default (the label's serving, else 100 g or
    /// 100 ml), so the picker never shows a unit it doesn't offer (a recipe
    /// ingredient whose food's label changed).
    private func setInitialValues() {
        guard choice == nil else { return }
        if let start = options.rules.defaultAmount(lastAmount: initial) {
            (choice, quantity) = AmountUnit.values(for: start)
        } else {
            choice = options.choices.first
        }
    }
}

/// Edits an existing entry's amount against its logged snapshot, and its
/// meal and date: a change there moves it to that day's meal of that type,
/// or a new one (`FoodEntry.move(_:toDay:…)`). The time is the meal's, so
/// there's no time field: Edit Meal… changes it.
struct EntryAmountEditor: View {
    let entry: FoodEntry
    /// Called after Save moved the entry, with the day it's on now, so the
    /// Log can show that day.
    var moved: (FoodEntry, LoggedDay) -> Void = { _, _ in }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss
    @State private var mealType: MealType
    @State private var date: Date

    init(entry: FoodEntry, moved: @escaping (FoodEntry, LoggedDay) -> Void = { _, _ in }) {
        self.entry = entry
        self.moved = moved
        _mealType = State(initialValue: entry.meal?.mealType ?? .snack)
        _date = State(initialValue: (entry.meal?.loggedDay ?? .today).start(in: .current))
    }

    private var day: LoggedDay { LoggedDay(date: date, timeZone: .current) }

    /// Whether the Meal or Date field differs from the entry's meal.
    private var moves: Bool {
        guard let meal = entry.meal else { return false }
        return mealType != meal.mealType || day != meal.loggedDay
    }

    var body: some View {
        NavigationStack {
            AmountForm(
                title: entry.name,
                basis: entry.snapshotBasis,
                servings: entry.snapshotServingSizes,
                labelNutrients: entry.labelNutrients,
                initial: entry.amount,
                leading: entry.meal == nil ? nil : AnyView(mealFields)
            ) { amount in
                save(amount)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 320)
        #endif
    }

    @ViewBuilder
    private var mealFields: some View {
        MealTypePicker(selection: $mealType, identifier: "entry-meal")
        DatePicker("Date", selection: $date, displayedComponents: .date)
            .accessibilityIdentifier("entry-date")
    }

    /// Saves the amount and the move as one undoable change, named "Move"
    /// when the food moved. Nothing changed: nothing is recorded.
    private func save(_ amount: EntryAmount) {
        let moving = moves
        // The form may show a serving amount in grams or millilitres:
        // the same amount in other units isn't a change, so it isn't
        // rewritten (as in the inspector).
        let options = AmountOptions(basis: entry.snapshotBasis, servings: entry.snapshotServingSizes, labelNutrients: entry.labelNutrients)
        let amountChanged = !options.rules.isSameAmount(amount, entry.amount)
        guard moving || amountChanged else {
            dismiss()
            return
        }
        let destination = modelContext.edit(undoManager: undoManager) { () -> Meal? in
            if amountChanged { try? entry.setAmount(amount) }
            guard moving else { return nil }
            return try? FoodEntry.move(entry, toDay: day, mealType: mealType, in: modelContext)
        }
        if moving {
            undoManager?.setActionName(String(localized: "Move"))
        }
        dismiss()
        if let destination { moved(entry, destination.loggedDay) }
    }
}

extension EntryForm {
    fileprivate var scanFoodButton: some View {
        Button("Scan Food", systemImage: "barcode.viewfinder") { scanning = true }
            .accessibilityIdentifier("entry-scan-food")
    }
}

