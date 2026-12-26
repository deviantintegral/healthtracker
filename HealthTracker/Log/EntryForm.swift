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

/// What Add Food presents over its list. One sheet modifier: two on one
/// view don't reliably present on macOS.
private enum EntryFormSheet: Identifiable, Equatable {
    case scan
    /// New Food, named from the search.
    case newFood(name: String)

    var id: String {
        switch self {
        case .scan: "scan"
        case .newFood(let name): "new-food-\(name)"
        }
    }
}

/// Quick Calories pushed in Add Food's stack, named from the search.
private struct QuickCaloriesStart: Hashable {
    let name: String
}

/// A food's row identity in one of Add Food's sections. A food can be in
/// Favourites, Recent and My Foods at once; rows sharing an ID in one
/// `List` get mixed up on macOS (a Recent row drawn as a My Foods row).
private struct EntryRowID: Hashable {
    enum Section { case favorites, recent, myFoods }
    let section: Section
    let food: PersistentIdentifier
}

extension Food {
    fileprivate var favoriteRowID: EntryRowID { EntryRowID(section: .favorites, food: persistentModelID) }
    fileprivate var recentRowID: EntryRowID { EntryRowID(section: .recent, food: persistentModelID) }
    fileprivate var myFoodsRowID: EntryRowID { EntryRowID(section: .myFoods, food: persistentModelID) }
}

/// A food Add Food just logged, for its Undo banner.
private struct AddFoodLog: Hashable {
    let id = UUID()
    let name: String

    /// "Logged Oats".
    var message: String { String(localized: "Logged \(name)") }
}

/// Adds foods to a meal: pick a food, then an amount, or log a recent or
/// favourite food's amount in one tap. It stays open after each log, so a
/// whole meal is logged in one go, and says what it logged, with Undo.
struct EntryForm: View {
    let destination: EntryDestination
    /// The presenting window's undo manager, which records the add. A
    /// sheet's own may not be its window's on macOS.
    private let undoManager: UndoManager?
    /// Called after the first food is logged.
    private var onLogged: () -> Void = {}

    init(meal: Meal, undoManager: UndoManager?) {
        destination = .meal(meal)
        self.undoManager = undoManager
        // Read once: the presenter re-creates this view, and a meal deleted
        // meanwhile (another window) has no values left to read.
        if meal.modelContext != nil, !meal.isDeleted {
            _target = State(initialValue: MealValues(type: meal.mealType, day: meal.loggedDay, time: meal.timestamp, note: meal.note))
        }
    }

    init(emptyMeal: EmptyMeal, undoManager: UndoManager?, onLogged: @escaping () -> Void = {}) {
        destination = .emptyMeal(emptyMeal)
        self.undoManager = undoManager
        self.onLogged = onLogged
        _target = State(initialValue: MealValues(type: emptyMeal.mealType, day: emptyMeal.day, time: nil, note: emptyMeal.note))
    }

    /// The destination's type, day, time and note: "Lunch · Today", and a
    /// new meal's values if the stored one is gone.
    private struct MealValues {
        var type: MealType
        var day: LoggedDay
        /// `nil` for an empty meal, whose time follows the clock.
        var time: Date?
        var note: String?
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query(Food.byName) private var foods: [Food]
    @Query(FoodEntry.recentHistory) private var recentHistory: [FoodEntry]

    @State private var searchText = ""
    #if os(iOS)
    /// Whether the search is active. A log ends it (`didLog`).
    @State private var searchPresented = false
    #endif
    @State private var chosenFood: Food?
    @State private var chosenReference: ReferenceFood?
    @State private var referenceResults = ReferenceResults()
    @State private var restaurantResults = RestaurantResults()
    /// A restaurant food being confirmed, then given an amount.
    @State private var restaurantFood: RestaurantFoodToConfirm?
    @State private var sheet: EntryFormSheet?
    /// The Quick Calories form pushed over the list.
    @State private var quickCalories: QuickCaloriesStart?
    /// Whether this sheet has logged anything: Cancel becomes Done.
    @State private var hasLogged = false
    @State private var target = MealValues(type: .snack, day: .today)
    /// The meal this sheet's last log went into, so later foods go there
    /// too (a meal added with + isn't found by `EmptyMeal.savedMeal(in:)`).
    /// Resolved with `liveModel`, which follows a meal Undo re-created; one
    /// Undo deleted is made again.
    @State private var loggedMealID: PersistentIdentifier?
    @State private var banner: AddFoodLog?
    @State private var logFailed = false
    /// The number of Reference Foods, for the search scope footer.
    @State private var catalogueSize: Int?

    private var isSearching: Bool { !searchText.trimmed.isEmpty }

    private var referenceFoods: [ReferenceFood] {
        isSearching ? referenceResults.foods : []
    }

    private var restaurantFoods: [RestaurantMenuSearch.Result] {
        isSearching ? restaurantResults.foods : []
    }

    /// "Lunch · Today".
    private var destinationText: String {
        AddFoodText.destination(mealType: target.type, day: target.day, today: .today)
    }

    var body: some View {
        NavigationStack {
            list
                .overlay { emptyState }
                // Goes by itself after a few seconds (`ActionBanner`), or
                // when the user logs again or changes anything else.
                .overlay(alignment: .bottom) {
                    if let banner {
                        ActionBanner(
                            id: banner.id,
                            message: banner.message,
                            actionTitle: "Undo",
                            identifiers: ("add-food-logged", "add-food-undo")
                        ) {
                            self.banner = nil
                            undoManager?.undo()
                        } dismiss: {
                            if self.banner == banner { self.banner = nil }
                        }
                        // Undo only ever undoes this log.
                        .expiresOnUndoChange(of: undoManager) {
                            if self.banner == banner { self.banner = nil }
                        }
                        .padding()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(.default, value: banner)
                // Searches the reference foods off the main thread, again
                // whenever the text or the user's copies change.
                .task(id: ReferenceQuery(text: searchText, copied: ReferenceSearch.copiedIDs(foods))) {
                    let results = await ReferenceSearch.results(for: searchText, excluding: ReferenceSearch.copiedIDs(foods))
                    if !Task.isCancelled { referenceResults = results }
                }
                .restaurantFoodSearch(searchText, copiesIn: foods, results: $restaurantResults)
                // Also decodes the catalogue now, so the first search is
                // quicker.
                .task {
                    catalogueSize = await FoodSearchScope.catalogueSize()
                }
                #if os(iOS)
                .searchable(text: $searchText, isPresented: $searchPresented, prompt: FoodSearchScope.prompt)
                #else
                .searchable(text: $searchText, prompt: FoodSearchScope.prompt)
                #endif
                .navigationTitle("Add Food")
                #if os(iOS)
                .navigationSubtitle(destinationText)
                #endif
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
                .navigationDestination(item: $restaurantFood) { food in
                    RestaurantFoodLogSteps(food: food) { use, amount in
                        log(amount: amount) { food.food(for: use, in: modelContext) }
                    } onGone: {
                        restaurantResults.removeMenu(food.result.menuIdentifier)
                        restaurantFood = nil
                    }
                }
                .navigationDestination(item: $quickCalories) { start in
                    QuickCaloriesForm(
                        destination: destination,
                        prefilledName: start.name,
                        loggedMeal: loggedMealID,
                        undoManager: undoManager
                    ) { entry in
                        didLog(entry)
                    }
                }
                // The list step has no default button: picking a row is its
                // action, and the amount's Save is the commit (issue #86). In
                // a macOS sheet `.primaryAction` is drawn as the blue default
                // button and takes Return from the search field, so the scan
                // buttons use `.automatic` there: ordinary buttons. On iOS
                // `.primaryAction` is already plain trailing icons.
                .toolbar {
                    // Cancel until something is logged: then the logs stay,
                    // and Done says so. Both close with Escape on the Mac.
                    ToolbarItem(placement: .cancellationAction) {
                        Button(hasLogged ? "Done" : "Cancel") { dismiss() }
                            .accessibilityIdentifier(hasLogged ? "entry-done" : "entry-cancel")
                    }
                    #if os(macOS)
                    ToolbarItem(placement: .automatic) { quickCaloriesButton(identifier: "entry-quick-calories") }
                    ToolbarItem(placement: .automatic) { scanFoodButton }
                    #else
                    ToolbarItem(placement: .primaryAction) { quickCaloriesButton(identifier: "entry-quick-calories") }
                    ToolbarItem(placement: .primaryAction) { scanFoodButton }
                    #endif
                }
                // The scan's food (new, or an existing one used or updated
                // instead, or the one a barcode found) and a new food go
                // straight to choosing their amount.
                .sheet(item: $sheet) { sheet in
                    switch sheet {
                    case .scan:
                        // Its photos are read now, for the review.
                        ScanFoodSheet(reads: .now, undoManager: undoManager) { food in
                            self.sheet = nil
                            chosenFood = food
                        }
                    case .newFood(let name):
                        NewFoodSheet(draft: Self.draft(named: name), windowUndoManager: undoManager) { food in
                            self.sheet = nil
                            chosenFood = food
                        }
                    }
                }
                // The Scan Food buttons set `sheet` and the Quick Calories
                // buttons `quickCalories`; see `observes(_:)`.
                .observes(sheet)
                .observes(quickCalories)
        }
        // On the stack, so it shows over the amount screen as well as the
        // list.
        .alert("Couldn’t Log This Food", isPresented: $logFailed) {
            Button("OK") {}
        } message: {
            Text("Try again.")
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 420)
        #endif
    }

    private var list: some View {
        List {
            #if os(macOS)
            // A macOS sheet has no navigation subtitle.
            Text(destinationText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("entry-destination")
            #endif
            if isSearching {
                // Best match first, then favourites and the latest logged.
                let matches = Food.search(foods, for: searchText, history: recentHistory)
                if !matches.isEmpty {
                    MyFoodsSection {
                        ForEach(matches) { food in
                            row(food, amount: food.suggestedAmount, identifier: "entry-food-\(food.name)")
                        }
                    }
                }
                RestaurantFoodsSection(results: restaurantFoods) { result in
                    restaurantRow(result)
                }
                if !referenceResults.isCurrent(for: searchText) {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Searching Reference Foods…")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("entry-searching")
                }
                ReferenceFoodsSection(results: referenceFoods) { reference in
                    referenceRow(reference)
                }
            } else {
                // Sections with nothing in them are left out, so a new
                // user sees only My Foods.
                let favorites = foods.filter(\.isFavorite)
                if !favorites.isEmpty {
                    Section("Favourites") {
                        ForEach(favorites, id: \.favoriteRowID) { food in
                            row(food, amount: food.suggestedAmount, quickLogs: true, identifier: "entry-favorite-\(food.name)")
                        }
                    }
                }
                let recents = Food.recents(from: recentHistory)
                if !recents.isEmpty {
                    Section("Recent") {
                        ForEach(recents, id: \.food.recentRowID) { recent in
                            let food = recent.food
                            let amount = AmountPrefill.initialAmount(lastAmount: recent.lastAmount, basis: food.labelBasis, servingSizes: food.servingSizes, foodName: food.name)
                            row(food, amount: amount, quickLogs: true, identifier: "entry-recent-\(food.name)")
                        }
                    }
                }
                if !foods.isEmpty {
                    MyFoodsSection {
                        ForEach(foods, id: \.myFoodsRowID) { food in
                            row(food, amount: food.suggestedAmount, identifier: "entry-food-\(food.name)")
                        }
                    } footer: {
                        FoodSearchScopeFooter(catalogueSize: catalogueSize, identifier: "entry-search-scope")
                    }
                }
            }
        }
    }

    /// When there's nothing to pick: adding the food, or scanning it.
    @ViewBuilder
    private var emptyState: some View {
        if foods.isEmpty && !isSearching {
            ContentUnavailableView {
                Label("No Foods", systemImage: AppSection.foods.systemImage)
            } description: {
                Text("Add a food from its nutrition label, or search for Reference Foods, such as apples or flour.")
            } actions: {
                newFoodButton(identifier: "entry-empty-new-food")
                quickCaloriesButton(identifier: "entry-empty-quick-calories")
                scanButton(identifier: "entry-empty-scan-food")
            }
        } else if isSearching && !foods.contains(where: { $0.matches(searchText) })
                    && referenceFoods.isEmpty && referenceResults.isCurrent(for: searchText)
                    && restaurantFoods.isEmpty && restaurantResults.isCurrent(for: searchText) {
            // `ContentUnavailableView.search(text:)` with actions.
            ContentUnavailableView {
                Label("No Results for “\(searchText.trimmed)”", systemImage: "magnifyingglass")
            } description: {
                Text("Check the spelling or try a new search, or add the food yourself.")
            } actions: {
                newFoodButton(identifier: "entry-no-results-new-food")
                quickCaloriesButton(identifier: "entry-no-results-quick-calories")
                scanButton(identifier: "entry-no-results-scan-food")
            }
        }
    }

    /// New Food, named from the search. Nothing is saved until the user
    /// fills in the label and saves.
    private func newFoodButton(identifier: String) -> some View {
        Button("New Food", systemImage: "plus") { sheet = .newFood(name: searchText.trimmed) }
            .accessibilityIdentifier(identifier)
    }

    /// Quick Calories, named from the search: pushes the form, which logs
    /// into this dialog's meal like a food.
    private func quickCaloriesButton(identifier: String) -> some View {
        Button("Quick Calories", systemImage: "flame") { quickCalories = QuickCaloriesStart(name: searchText.trimmed) }
            .accessibilityIdentifier(identifier)
    }

    private static func draft(named name: String) -> FoodDraft {
        var draft = FoodDraft()
        draft.name = name
        return draft
    }

    /// Scan Food in an empty state. It presents the same scan as the
    /// toolbar button, so the scan goes on to the amount the same way.
    private func scanButton(identifier: String) -> some View {
        Button("Scan Food", systemImage: "barcode.viewfinder") { sheet = .scan }
            .accessibilityIdentifier(identifier)
    }

    /// A food to choose, with its amount and energy, and a star to
    /// favourite it in place. Recent and favourite rows also log `amount`
    /// in one tap.
    private func row(_ food: Food, amount: EntryAmount?, quickLogs: Bool = false, identifier: String) -> some View {
        AdaptiveRow {
            Button {
                chosenFood = food
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(food.name)
                        if let detail = detail(food, amount: amount) {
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
            HStack {
                if quickLogs, let amount {
                    quickLogButton(food, amount: amount)
                }
                FavoriteButton(food: food)
            }
        }
    }

    /// Logs `amount` of `food` at once, the amount the row shows.
    private func quickLogButton(_ food: Food, amount: EntryAmount) -> some View {
        Button {
            log(amount: amount) { food }
        } label: {
            Label("Log \(amountText(amount, of: food, separator: ", ")) of \(food.name)", systemImage: "plus.circle")
                .labelStyle(.iconOnly)
                .foregroundStyle(.tint)
                .minimumHitTarget()
        }
        .buttonStyle(.borderless)
        .help("Log \(amountText(amount, of: food, separator: ", ")) of \(food.name)")
        .accessibilityIdentifier("entry-quick-log-\(food.name)")
    }

    /// A reference food to choose, with a star that copies and favourites
    /// it in place.
    private func referenceRow(_ reference: ReferenceFood) -> some View {
        AdaptiveRow {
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

    private func restaurantRow(_ result: RestaurantMenuSearch.Result) -> some View {
        Button {
            choose(result)
        } label: {
            HStack {
                RestaurantFoodRow(result: result, energyUnit: energyUnit)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("entry-restaurant-\(result.rowIdentifier)")
    }

    /// A restaurant food with a matching copy goes on to its amount. Others
    /// are confirmed first.
    private func choose(_ result: RestaurantMenuSearch.Result) {
        switch result.start(in: modelContext) {
        case .use(let food): chosenFood = food
        case .confirm(let food): restaurantFood = food
        case .gone: restaurantResults.removeMenu(result.menuIdentifier)
        }
    }

    /// The amount as the row and its quick-log button name it, with the
    /// weight of the food's size: "2 slices · 70 g" in the row, and with a
    /// comma in the button's label, which VoiceOver reads.
    private func amountText(_ amount: EntryAmount, of food: Food, separator: String = " · ") -> String {
        amount.displayText(basis: food.labelBasis, sizes: food.servingSizes, separator: separator)
    }

    /// "Brand · 2 slices · 70 g · 180 kcal" ("Recipe · …" for a recipe)
    /// for the amount the row would log, leaving out what's unknown.
    private func detail(_ food: Food, amount: EntryAmount?) -> String? {
        var parts: [String] = []
        if food.isRecipe { parts.append(String(localized: "Recipe")) }
        if let brand = food.brand { parts.append(brand) }
        if let amount {
            parts.append(amountText(amount, of: food))
            if let factor = try? ServingScaler.factor(for: amount, basis: food.labelBasis, servings: food.servingSizes),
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

    /// Logs `amount` of `food()` (`nil` when it has gone) into the
    /// destination meal, in one undoable edit, through `FoodEntry.log`. An empty meal is inserted along with
    /// its first food, so one Undo removes the meal, the entry and any food
    /// copied for it. Then it's back to the list with "Logged Oats", or an
    /// alert if nothing was logged.
    private func log(amount: EntryAmount, food: () -> Food?) {
        let entry = modelContext.edit(undoManager: undoManager) { () -> FoodEntry? in
            guard let food = food() else { return nil }
            return try? FoodEntry.log(
                food,
                amount: amount,
                into: targetMeal,
                orNewMealOf: target.type,
                at: newMealTime,
                note: newMealNote,
                in: modelContext
            )
        }
        guard let entry else {
            logFailed = true
            return
        }
        undoManager?.setActionName(String(localized: "Log Food"))
        didLog(entry)
    }

    /// After a log (a food, or the Quick Calories form): later logs go into
    /// the entry's meal, Cancel becomes Done, and it's back to the list with
    /// "Logged Oats" and Undo.
    private func didLog(_ entry: FoodEntry) {
        loggedMealID = entry.meal?.persistentModelID
        if !hasLogged {
            hasLogged = true
            onLogged()
        }
        let logged = AddFoodLog(name: entry.name)
        chosenFood = nil
        chosenReference = nil
        restaurantFood = nil
        searchText = ""
        #if os(iOS)
        // End the search too. On iPad an active search, even a cleared
        // one, takes the next tap anywhere outside its field just to end
        // itself, so Done needed two taps (issue #344). iPhone gives the
        // cleared field its focus back anyway, ready for the meal's next
        // food, and hides the toolbar until that search ends.
        searchPresented = false
        #endif
        banner = nil
        // Back to the list first, then the banner on the next update, so
        // the two don't animate in one transaction.
        Task { @MainActor in
            banner = logged
            AccessibilityNotification.Announcement(logged.message).post()
        }
    }

    /// The stored meal the next food goes into, if there is one.
    private var targetMeal: Meal? {
        if let loggedMealID, let meal = modelContext.liveModel(loggedMealID, as: Meal.self) {
            return meal
        }
        switch destination {
        case .meal(let meal):
            return modelContext.liveModel(meal.persistentModelID, as: Meal.self)
        case .emptyMeal(let empty):
            return empty.savedMeal(in: modelContext)
        }
    }

    /// A new meal's time, when there's no stored one: today it takes the
    /// minute its first food is added.
    private var newMealTime: Date {
        switch destination {
        case .meal: target.time ?? .now
        case .emptyMeal(let empty): empty.time()
        }
    }

    private var newMealNote: String? { target.note }
}

extension AmountOptions {
    /// The unit picker's title: "grams (g)", "Serving (30 g)",
    /// "Package (500 g)", "1 cup (244 g)", or a name that already gives its
    /// amount ("250 ml chopped") as it is. A size with no weight or volume
    /// is named for `quantity`: "slice" for one of "1 slice", "slices" for
    /// two. Source names are tidied (HealthCore's `PortionText`).
    func label(for unit: AmountUnit, quantity: Double?) -> String {
        switch unit {
        case .grams: return String(localized: "grams (g)")
        case .milliliters: return String(localized: "millilitres (ml)")
        case .serving(let name):
            guard let named = rules.namedUnit(for: unit) else { return name }
            // A size with no weight or volume ("1 slice") keeps its own
            // name, which says what it is.
            guard let measure = named.measure?.displayText else { return PortionText.unit(name, quantity: quantity) }
            switch named.kind {
            case .serving:
                return String(localized: "Serving (\(measure))")
            case .package:
                return String(localized: "Package (\(measure))")
            case .other:
                let tidied = PortionText.tidied(name)
                return tidied.contains(measure) ? tidied : "\(tidied) (\(measure))"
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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The macronutrients previewed under Energy.
    private static let macros: [Nutrient] = [.protein, .totalCarbohydrate, .totalFat]

    var body: some View {
        unitRow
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

    /// The Unit picker. The system's shows its choice on one line and cuts
    /// it, so at accessibility sizes a menu whose label wraps holds it.
    @ViewBuilder
    private var unitRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            let chosen = choice.map { options.label(for: $0, quantity: quantity) } ?? ""
            Menu {
                unitPicker
                    .pickerStyle(.inline)
            } label: {
                VStack(alignment: .leading) {
                    Text("Unit")
                        .foregroundStyle(Color.primary)
                    HStack {
                        Text(chosen)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .imageScale(.small)
                    }
                    // `Color.secondary`: the hierarchical style would be a
                    // pale tint in a menu's label.
                    .foregroundStyle(Color.secondary)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Unit")
            .accessibilityValue(chosen)
            .accessibilityIdentifier("amount-unit")
        } else {
            unitPicker
                .accessibilityIdentifier("amount-unit")
        }
    }

    /// A pick the user makes converts the number (one of a named size, or
    /// the current amount in g or ml). Restoring a stored amount sets
    /// `choice` directly, so it keeps its number.
    private var unitPicker: some View {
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
                Text(options.label(for: choice, quantity: quantity)).tag(Optional(choice))
            }
        }
    }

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
    /// Rows above the amount, in their own section: the logged-food
    /// editor's Meal and Date.
    var leading: AnyView?
    /// Sections below the amount: the logged-food editor's actions.
    var trailing: AnyView?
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
            if let leading {
                Section { leading }
            }
            Section {
                AmountFields(options: options, choice: $choice, quantity: $quantity)
            }
            trailing
        }
        .formStyle(.grouped)
        .numberFieldForm()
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

/// Edits an existing entry's amount against its logged snapshot, and its
/// meal and date: a change there moves it to that day's meal of that type
/// (a saved one, else the window's unsaved one), or a new one
/// (`FoodEntry.move(_:toDay:…)`). The time is the meal's, so there's no
/// time field: Edit Meal… changes it.
///
/// Below them it can favourite or edit the food that was logged, while it's
/// still in My Foods, and delete the entry from the Log.
struct EntryAmountEditor: View {
    let entry: FoodEntry
    /// The Log window's unsaved meals, which a move can fill.
    var unsavedMeals = UnsavedMeals()
    /// Called after Save moved the entry, with the day it's on now, so the
    /// Log can show that day.
    var moved: (FoodEntry, LoggedDay) -> Void = { _, _ in }
    /// Closes the editor, then deletes the entry.
    let onDelete: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(\.dismiss) private var dismiss
    @State private var mealType: MealType
    @State private var date: Date
    /// The logged food, while Edit Food… or Edit Recipe… shows its editor
    /// over this one.
    @State private var editedFood: Food?
    @State private var entryDeleted = false
    /// Whether the entry had a meal when the editor opened. The Meal and
    /// Date fields stay if the entry is deleted meanwhile.
    @State private var showsMealFields: Bool

    init(
        entry: FoodEntry,
        unsavedMeals: UnsavedMeals = UnsavedMeals(),
        moved: @escaping (FoodEntry, LoggedDay) -> Void = { _, _ in },
        onDelete: @escaping () -> Void
    ) {
        self.entry = entry
        self.unsavedMeals = unsavedMeals
        self.moved = moved
        self.onDelete = onDelete
        _mealType = State(initialValue: entry.meal?.mealType ?? .snack)
        _date = State(initialValue: (entry.meal?.loggedDay ?? .today).start(in: .current))
        _showsMealFields = State(initialValue: entry.meal != nil)
    }

    private var day: LoggedDay { LoggedDay(date: date, timeZone: .current) }

    /// Whether the Meal or Date field differs from the entry's meal.
    private func moves(_ entry: FoodEntry) -> Bool {
        guard let meal = entry.meal else { return false }
        return mealType != meal.mealType || day != meal.loggedDay
    }

    var body: some View {
        NavigationStack {
            AmountForm(
                title: entry.name,
                brand: entry.brand,
                basis: entry.snapshotBasis,
                servings: entry.snapshotServingSizes,
                labelNutrients: entry.labelNutrients,
                initial: entry.amount,
                leading: showsMealFields ? AnyView(mealFields) : nil,
                trailing: AnyView(actionSections)
            ) { amount in
                save(amount)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .sheet(item: $editedFood) { food in
            EditFoodSheet(food: food, undoManager: undoManager)
        }
        .observes(editedFood == nil)
        .deletedItemAlert(.loggedFood, isPresented: $entryDeleted)
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 320)
        #endif
    }

    /// The food's actions, absent once the food was deleted, then Delete.
    @ViewBuilder
    private var actionSections: some View {
        if let food = entry.food {
            Section {
                Button(Favorites.title(for: [food]), systemImage: Favorites.systemImage(for: [food])) {
                    Favorites.toggle([food], in: modelContext, undoManager: undoManager)
                }
                .accessibilityIdentifier("entry-editor-favorite")
                Button(food.isRecipe ? "Edit Recipe…" : "Edit Food…", systemImage: "pencil") { editedFood = food }
                    .accessibilityIdentifier("entry-editor-edit-food")
            } footer: {
                // The entry keeps the label it was logged with.
                Text(food.isRecipe
                    ? "Editing the recipe doesn’t change what you already logged."
                    : "Editing the food doesn’t change what you already logged.")
            }
        }
        DeleteFromLogSection(action: onDelete)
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
        guard let entry = modelContext.liveModel(of: entry) else {
            entryDeleted = true
            return
        }
        let moving = moves(entry)
        // The form shows the amount as stored, so only a different amount
        // is a change.
        let amountChanged = amount != entry.amount
        guard moving || amountChanged else {
            dismiss()
            return
        }
        let move = modelContext.edit(undoManager: undoManager) { () -> (meal: Meal?, filled: EmptyMeal?) in
            if amountChanged { try? entry.setAmount(amount) }
            guard moving else { return (nil, nil) }
            return unsavedMeals.move(entry, toDay: day, mealType: mealType, in: modelContext)
        }
        if moving {
            undoManager?.setActionName(String(localized: "Move"))
        }
        dismiss()
        if let filled = move.filled { unsavedMeals.filled(filled) }
        if let destination = move.meal { moved(entry, destination.loggedDay) }
    }
}

/// Delete at the end of a logged food's editor. "Delete from Log", because
/// the food itself, which stays in My Foods, can be edited there too. It
/// doesn't ask: the Log offers Undo, as after a swipe.
struct DeleteFromLogSection: View {
    let action: () -> Void

    var body: some View {
        Section {
            // No icon, as in the app's other Delete buttons: in a form row the
            // role colours only the title, and an icon stays blue.
            Button("Delete from Log", role: .destructive, action: action)
                .accessibilityIdentifier("entry-editor-delete")
        }
    }
}

extension EntryForm {
    fileprivate var scanFoodButton: some View {
        Button("Scan Food", systemImage: "barcode.viewfinder") { sheet = .scan }
            .accessibilityIdentifier("entry-scan-food")
    }
}

