import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Where a menu came from and when, as it was when the food was chosen.
struct RestaurantMenuOrigin: Hashable {
    /// The link's address, or the file's name.
    let text: String?
    /// The link, when it can be opened.
    let url: URL?
    let importedAt: Date?

    init(_ menu: RestaurantMenu) {
        text = menu.sourceURL ?? menu.sourceFileName
        url = menu.sourceURL.flatMap(URL.init(string:)).flatMap { ["https", "http"].contains($0.scheme?.lowercased()) ? $0 : nil }
        importedAt = menu.importedAt
    }
}

/// A restaurant food to confirm before it's used. It holds values, not the
/// menu or the copy, which another window can delete while it's shown.
struct RestaurantFoodToConfirm: Hashable, Identifiable {
    /// The food's copy in My Foods, whose values differ from the menu's.
    struct Copy: Hashable {
        let id: PersistentIdentifier
        let name: String
        let basis: LabelBasis
        let comparison: RestaurantMenuComparison
    }

    let result: RestaurantMenuSearch.Result
    let origin: RestaurantMenuOrigin
    /// `nil` when My Foods has no copy.
    let copy: Copy?

    var id: String { result.id }
}

/// What the user chose to do with a restaurant food.
enum RestaurantFoodUse: Hashable {
    /// Copy it into My Foods.
    case add(name: String)
    /// Copy it again, leaving the copy My Foods has as it is.
    case addAsNew(name: String)
    /// Give the copy My Foods has the menu's values.
    case update(PersistentIdentifier)
    /// Use one of the user's own foods, and nothing from the menu.
    case existing(PersistentIdentifier)
}

/// What choosing a restaurant food leads to.
enum RestaurantFoodStart {
    /// My Foods has a copy with the menu's values, so there's nothing to
    /// confirm.
    case use(Food)
    case confirm(RestaurantFoodToConfirm)
    /// The menu has been deleted.
    case gone
}

extension RestaurantMenuSearch.Result {
    @MainActor
    func menu(in context: ModelContext) -> RestaurantMenu? {
        try? RestaurantMenuStore.menus(in: context).first { $0.identifier == menuIdentifier }
    }

    /// What choosing the food does now, in every list of restaurant foods.
    @MainActor
    func start(in context: ModelContext) -> RestaurantFoodStart {
        guard let menu = menu(in: context) else { return .gone }
        let copy: RestaurantFoodToConfirm.Copy?
        switch RestaurantFoodStore.status(of: item, in: menu, context: context) {
        case .copied(let food):
            return .use(food)
        case .changed(let food):
            copy = RestaurantFoodToConfirm.Copy(
                id: food.persistentModelID, name: food.name, basis: food.labelBasis,
                comparison: RestaurantMenuComparison(item: item, basis: food.labelBasis, nutrients: food.nutrients))
        case .new:
            copy = nil
        }
        return .confirm(RestaurantFoodToConfirm(result: self, origin: RestaurantMenuOrigin(menu), copy: copy))
    }
}

extension RestaurantFoodToConfirm {
    /// Does what the user chose, through `RestaurantFoodStore`, and returns
    /// the food to log or show. `nil`, with nothing changed, when the menu
    /// or the food it needs has been deleted.
    ///
    /// Call it inside `ModelContext.edit(undoManager:_:)`, with the log when
    /// there is one, so one Undo reverses both.
    @MainActor
    func food(for use: RestaurantFoodUse, in context: ModelContext) -> Food? {
        switch use {
        case .add(let name):
            return result.menu(in: context).map {
                RestaurantFoodStore.food(for: result.item, in: $0, named: name, context: context)
            }
        case .addAsNew(let name):
            return result.menu(in: context).map {
                RestaurantFoodStore.addAsNew(result.item, in: $0, named: name, context: context)
            }
        case .update(let id):
            guard let food = context.liveModel(id, as: Food.self) else { return nil }
            RestaurantFoodStore.update(food, from: result.item)
            return food
        case .existing(let id):
            return context.liveModel(id, as: Food.self)
        }
    }

    /// The same without a log, as one undoable change, with the Undo banner
    /// to offer (iOS) when it replaced a food's values.
    @MainActor
    func apply(_ use: RestaurantFoodUse, in context: ModelContext, undoManager: UndoManager?) -> (food: Food, offer: UndoOffer?)? {
        if case .existing = use {
            return food(for: use, in: context).map { ($0, nil) }
        }
        guard let food = context.edit(undoManager: undoManager, { food(for: use, in: context) }) else { return nil }
        guard case .update = use else {
            undoManager?.setActionName(String(localized: "Add to My Foods"))
            return (food, nil)
        }
        let offer = UndoOffer.after(
            actionName: String(localized: "Update My Food"),
            message: String(localized: "Updated \(food.name)"),
            undoManager: undoManager,
            systemImage: "checkmark.circle.fill"
        )
        return (food, offer)
    }
}

/// Shows a restaurant food's nutrition before its first use, or both sets
/// of values when its copy in My Foods differs. It writes nothing: `onUse`
/// gets what the user chose. Laid out like Scan Food's Product Found.
struct RestaurantFoodConfirmation: View {
    /// What the food is chosen for.
    enum Purpose {
        /// Add Food: an amount comes next.
        case log
        /// Foods and a restaurant's menu.
        case addToMyFoods
    }

    let food: RestaurantFoodToConfirm
    let purpose: Purpose
    let onUse: (RestaurantFoodUse) -> Void
    /// The menu, or the copy being compared, was deleted meanwhile.
    let onGone: () -> Void

    @Environment(\.modelContext) private var modelContext
    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #endif
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query private var menus: [RestaurantMenu]
    @Query private var foods: [Food]
    @State private var name: String
    @State private var matches: [DuplicateFood] = []
    @State private var searchedForMatches = false

    init(
        food: RestaurantFoodToConfirm, purpose: Purpose,
        onUse: @escaping (RestaurantFoodUse) -> Void, onGone: @escaping () -> Void
    ) {
        self.food = food
        self.purpose = purpose
        self.onUse = onUse
        self.onGone = onGone
        _name = State(initialValue: food.result.item.name)
    }

    private var isGone: Bool {
        let menuGone = !menus.contains { !$0.isDeleted && $0.identifier == food.result.menuIdentifier }
        guard let copy = food.copy else { return menuGone }
        return menuGone || !foods.contains { !$0.isDeleted && $0.persistentModelID == copy.id }
    }

    var body: some View {
        Form {
            Section {
                // Labelled, as in Product Found: an iOS form otherwise shows
                // a text field's label only while it's empty.
                LabeledContent("Name") {
                    TextField("Name", text: $name)
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                        .accessibilityIdentifier("restaurant-confirm-name")
                }
                LabeledContent("Restaurant", value: food.result.menuName)
                    .accessibilityIdentifier("restaurant-confirm-restaurant")
                LabeledContent("Serving", value: RestaurantFoodText.serving(food.result.item.labelBasis))
                    .accessibilityIdentifier("restaurant-confirm-serving")
            } footer: {
                if food.copy == nil, purpose == .log {
                    Text("Logging this food also adds it to My Foods.")
                }
            }
            if let copy = food.copy {
                differences(copy)
                #if os(iOS)
                Section {
                    updateButton(copy, fullWidth: true)
                    addAsNewButton(fullWidth: true)
                }
                .listRowBackground(Color.clear)
                #endif
            }
            // Below the name, which drives it: on the Mac a section that
            // comes or goes above a text field takes the focus from it.
            ProductMatchesSection(
                matches: matches,
                footer: "Use Existing uses your food as it is and takes nothing from the menu.",
                identifierPrefix: "restaurant-confirm"
            ) { match in
                onUse(.existing(match.persistentModelID))
            }
            RestaurantFoodNutritionSections(item: food.result.item, energyUnit: energyUnit)
            RestaurantMenuOriginSection(origin: food.origin)
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("restaurant-confirm")
        #if os(macOS)
        // Pinned on the Mac, as in Check Label, where the rows run past the
        // sheet's height.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let copy = food.copy {
                VStack(spacing: 0) {
                    Divider()
                    HStack {
                        Spacer()
                        addAsNewButton(fullWidth: false)
                        updateButton(copy, fullWidth: false)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                }
                .background(.bar)
            }
        }
        #endif
        // Not inline: between Cancel and Add to My Foods the title is cut off.
        .navigationTitle("Check Nutrition")
        #if os(iOS)
        // At accessibility text sizes the large title is cut too. The inline
        // one fits when Cancel is alone, as for a copy that differs.
        .navigationBarTitleDisplayMode(food.copy != nil && dynamicTypeSize.isAccessibilitySize ? .inline : .automatic)
        #endif
        .toolbar {
            if food.copy == nil {
                ToolbarItem(placement: .confirmationAction) {
                    Button(purpose == .log ? "Use This Food" : "Add to My Foods") { onUse(.add(name: name)) }
                        .accessibilityIdentifier("restaurant-confirm-use")
                }
            }
        }
        .task(id: name) { await findMatches() }
        .onChange(of: isGone) { _, gone in
            if gone { onGone() }
        }
    }

    // MARK: A copy that differs

    private func differences(_ copy: RestaurantFoodToConfirm.Copy) -> some View {
        Section {
            if copy.comparison.servingDiffers {
                differenceRow(
                    String(localized: "Serving"),
                    mine: RestaurantFoodText.serving(copy.basis), menu: RestaurantFoodText.serving(food.result.item.labelBasis),
                    identifier: "restaurant-confirm-difference-serving")
            }
            ForEach(copy.comparison.nutrients, id: \.nutrient) { difference in
                differenceRow(
                    difference.nutrient.name,
                    mine: value(difference.food, difference.nutrient), menu: value(difference.menu, difference.nutrient),
                    identifier: "restaurant-confirm-difference-\(difference.nutrient.rawValue)")
            }
        } header: {
            Text("My Foods → Menu")
                .accessibilityLabel("Differences between My Foods and the menu")
                .accessibilityIdentifier("restaurant-confirm-differences")
        } footer: {
            Text("“\(copy.name)” in My Foods and the menu have different values. Update My Food replaces that food’s values and keeps its name. Add as New Food keeps both. Past logged foods don’t change.")
        }
    }

    private func differenceRow(_ title: String, mine: String?, menu: String?, identifier: String) -> some View {
        LabeledContent {
            Text(verbatim: "\(mine ?? "—") → \(menu ?? "—")")
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        } label: {
            Text(verbatim: title)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(differenceDescription(title, mine: mine, menu: menu))
        .accessibilityIdentifier(identifier)
    }

    /// The row as VoiceOver reads it: "Energy: My Foods 390 kcal, menu 360
    /// kcal".
    private func differenceDescription(_ title: String, mine: String?, menu: String?) -> String {
        switch (mine, menu) {
        case (let mine?, let menu?): String(localized: "\(title): My Foods \(mine), menu \(menu)")
        case (nil, let menu): String(localized: "\(title): not stated in My Foods, menu \(menu ?? "—")")
        case (let mine?, nil): String(localized: "\(title): My Foods \(mine), not stated on the menu")
        }
    }

    private func value(_ amount: Double?, _ nutrient: Nutrient) -> String? {
        amount.map { nutrient == .energy ? energyUnit.format(kilocalories: $0) : nutrient.format($0) }
    }

    private func updateButton(_ copy: RestaurantFoodToConfirm.Copy, fullWidth: Bool) -> some View {
        Button {
            onUse(.update(copy.id))
        } label: {
            Text("Update My Food")
                .frame(maxWidth: fullWidth ? .infinity : nil)
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("restaurant-confirm-update")
    }

    private func addAsNewButton(fullWidth: Bool) -> some View {
        Button {
            onUse(.addAsNew(name: name))
        } label: {
            Text("Add as New Food")
                .frame(maxWidth: fullWidth ? .infinity : nil)
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("restaurant-confirm-add-new")
    }

    /// Searches at once for the menu's name, then after a pause in typing.
    private func findMatches() async {
        if searchedForMatches {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
        }
        searchedForMatches = true
        guard let menu = food.result.menu(in: modelContext) else { return }
        matches = RestaurantFoodStore.existingFoods(
            like: food.result.item, in: menu, named: name.trimmed.isEmpty ? nil : name.trimmed, context: modelContext)
    }
}

/// Add Food's steps for a restaurant food: its confirmation, then the
/// amount. Nothing is written until `onLog`.
struct RestaurantFoodLogSteps: View {
    let food: RestaurantFoodToConfirm
    let onLog: (RestaurantFoodUse, EntryAmount) -> Void
    let onGone: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var use: RestaurantFoodUse?

    var body: some View {
        RestaurantFoodConfirmation(food: food, purpose: .log, onUse: { use = $0 }, onGone: onGone)
            .navigationDestination(item: $use) { use in amountForm(use) }
            // Use This Food is a toolbar button; see `observes(_:)`.
            .observes(use)
    }

    @ViewBuilder
    private func amountForm(_ use: RestaurantFoodUse) -> some View {
        let item = food.result.item
        switch use {
        case .add(let name), .addAsNew(let name):
            AmountForm(
                title: name.trimmed.isEmpty ? item.name : name.trimmed,
                brand: food.result.menuName,
                basis: item.labelBasis,
                servings: [],
                labelNutrients: NutrientValues(item.nutrients),
                confirmTitle: "Log"
            ) { onLog(use, $0) }
        case .update(let id):
            // The label the update will give the food.
            if let mine = modelContext.liveModel(id, as: Food.self) {
                AmountForm(
                    title: mine.name,
                    brand: mine.brand,
                    basis: RestaurantFoodStore.updatedBasis(of: mine, from: item),
                    servings: mine.servingSizes,
                    labelNutrients: NutrientValues(item.nutrients),
                    initial: mine.suggestedAmount,
                    confirmTitle: "Log"
                ) { onLog(use, $0) }
            }
        case .existing(let id):
            if let mine = modelContext.liveModel(id, as: Food.self) {
                AmountForm(
                    title: mine.name,
                    brand: mine.brand,
                    basis: mine.labelBasis,
                    servings: mine.servingSizes,
                    labelNutrients: mine.nutrients,
                    initial: mine.suggestedAmount,
                    confirmTitle: "Log"
                ) { onLog(use, $0) }
            }
        }
    }
}

/// The confirmation as a sheet, for Foods and a restaurant's menu. The
/// presenter closes it from `onUse` or `onGone`.
struct RestaurantFoodSheet: View {
    let food: RestaurantFoodToConfirm
    let onUse: (RestaurantFoodUse) -> Void
    let onGone: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RestaurantFoodConfirmation(food: food, purpose: .addToMyFoods, onUse: onUse, onGone: onGone)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                            .accessibilityIdentifier("restaurant-confirm-cancel")
                    }
                }
        }
        #if os(macOS)
        .frame(minWidth: 440, idealWidth: 480, minHeight: 480, idealHeight: 600)
        #endif
    }
}

/// The inspector's view of a selected restaurant food, with Add to My
/// Foods…, which opens the confirmation.
struct RestaurantFoodInspector: View {
    let result: RestaurantMenuSearch.Result
    let onAdd: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query private var menus: [RestaurantMenu]

    var body: some View {
        InspectorPane(title: result.item.name, summary: result.menuName) {
            Section {
                Button("Add to My Foods…", systemImage: "plus", action: onAdd)
                    .accessibilityIdentifier("inspector-restaurant-add")
            }
            RestaurantFoodNutritionSections(item: result.item, energyUnit: energyUnit)
            if let menu = menus.first(where: { !$0.isDeleted && $0.identifier == result.menuIdentifier }) {
                RestaurantMenuOriginSection(origin: RestaurantMenuOrigin(menu))
            }
        }
    }
}

/// What to check in a restaurant food's values, then every value the menu
/// states, as `Section`s for a `Form`.
struct RestaurantFoodNutritionSections: View {
    let item: RestaurantMenuItem
    let energyUnit: EnergyUnit

    var body: some View {
        let flags = item.valueFlags
        if !flags.isEmpty {
            Section("To Check") {
                ForEach(flags, id: \.self) { flag in
                    Label {
                        Text(verbatim: MenuPreview.reason(for: flag, energyUnit: energyUnit))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    .accessibilityIdentifier("restaurant-food-check")
                }
            }
        }
        Section {
            if item.nutrients[.energy] == nil {
                LabeledContent("Energy", value: "—")
                    .accessibilityIdentifier("restaurant-food-energy")
            }
            let nutrients = NutrientValues(item.nutrients)
            ForEach(nutrients.knownNutrients) { nutrient in
                InspectorNutrientRow(nutrient: nutrient, amount: nutrients[nutrient] ?? 0, energyUnit: energyUnit)
                    .accessibilityIdentifier("restaurant-food-\(nutrient.rawValue)")
            }
        } header: {
            Text("Per \(RestaurantFoodText.serving(item.labelBasis))")
        }
    }
}

/// Where a menu's values came from and when.
private struct RestaurantMenuOriginSection: View {
    let origin: RestaurantMenuOrigin

    var body: some View {
        Section("Menu") {
            if let text = origin.text {
                LabeledContent("Source") {
                    if let url = origin.url {
                        Link(url.host() ?? text, destination: url)
                    } else {
                        Text(verbatim: text)
                            .multilineTextAlignment(.trailing)
                    }
                }
                .accessibilityIdentifier("restaurant-food-source")
            }
            if let date = origin.importedAt {
                LabeledContent("Imported", value: date.formatted(date: .abbreviated, time: .omitted))
                    .accessibilityIdentifier("restaurant-food-imported")
            }
        }
    }
}

private enum RestaurantFoodText {
    /// What a label's values are for: "219 g", "1 steak (219 g)", "100 g".
    static func serving(_ basis: LabelBasis) -> String {
        switch basis {
        case .serving(let serving): PortionText.withMeasure(serving)
        case .per100Grams: String(localized: "100 g")
        case .per100Milliliters: String(localized: "100 ml")
        }
    }
}
