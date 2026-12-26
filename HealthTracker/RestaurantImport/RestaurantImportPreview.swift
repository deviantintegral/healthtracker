import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// What an import found, to check before the menu is saved: the restaurant's
/// name, what each column was read as, and the foods. Nothing is saved until
/// the user chooses Save Restaurant, Add to Menu or Replace Menu.
///
/// Present it inside a `NavigationStack`, which shows its save button; the
/// presenter adds Cancel and dismisses in `onSave`.
struct RestaurantImportPreview: View {
    @Binding var draft: MenuDraft
    let source: RestaurantMenuSource
    /// The menu being updated, from Import Newer Menu…; nil for a new import,
    /// which the name matches to a saved menu.
    let restaurant: RestaurantMenu?
    /// Apple Intelligence couldn't suggest what unnamed columns hold.
    let suggestionsUnavailable: Bool
    /// The presenting window's undo manager, so ⌘Z there undoes the save.
    let windowUndoManager: UndoManager?
    /// Called after a save, on iOS with the Undo to offer in a banner after
    /// Add to Menu or Replace Menu.
    let onSave: (UndoOffer?) -> Void

    @State private var name: String
    @State private var replacement: Replacement?
    @State private var isSaved = false
    /// Only so a menu saved or synced elsewhere re-checks the name.
    @Query private var menus: [RestaurantMenu]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var sheetUndoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    init(
        draft: Binding<MenuDraft>,
        source: RestaurantMenuSource,
        restaurant: RestaurantMenu? = nil,
        suggestionsUnavailable: Bool = false,
        undoManager: UndoManager? = nil,
        onSave: @escaping (UndoOffer?) -> Void
    ) {
        _draft = draft
        self.source = source
        self.restaurant = restaurant
        self.suggestionsUnavailable = suggestionsUnavailable
        self.windowUndoManager = undoManager
        self.onSave = onSave
        _name = State(initialValue: draft.wrappedValue.suggestedName)
    }

    private struct Replacement {
        let menu: RestaurantMenu
        let name: String
        let savedCount: Int
        let newCount: Int
    }

    /// The saved menu an import would change.
    private enum Target {
        case new
        case existing(RestaurantMenu)
        /// The fixed restaurant was deleted while the preview was open.
        case deleted
    }

    private var target: Target {
        if let restaurant {
            guard let live = modelContext.liveModel(restaurant.persistentModelID, as: RestaurantMenu.self) else {
                return .deleted
            }
            return .existing(live)
        }
        guard !isSaved, !menus.isEmpty, let match = try? RestaurantMenuStore.menu(named: name, in: modelContext) else {
            return .new
        }
        return .existing(match)
    }

    var body: some View {
        let preview = MenuPreview(draft: draft)
        let target = self.target
        let blocker = blocker(for: target, foodCount: preview.foodCount)
        // A grouped form, not a list: a Mac list cuts its footers off after
        // one line.
        Form {
            restaurantSection(preview, target: target, blocker: blocker)
            columnSections
            if !preview.toCheck.isEmpty {
                checkSection(preview.toCheck)
            }
            foodSections(preview)
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("restaurant-preview")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                saveButton(target: target)
                    .disabled(blocker != nil || isSaved)
            }
        }
        .alert(
            replacement.map { String(localized: "Replace \($0.name)’s menu?") } ?? "",
            isPresented: Binding(get: { replacement != nil }, set: { if !$0 { replacement = nil } }),
            presenting: replacement
        ) { replacement in
            Button("Replace Menu", role: .destructive) { replace(replacement) }
                .accessibilityIdentifier("restaurant-preview-replace-confirm")
            Button("Cancel", role: .cancel) {}
        } message: { replacement in
            if replacement.savedCount == 1 {
                Text("Its 1 food is replaced with the \(replacement.newCount) in this import. Foods in My Foods stay.")
            } else {
                Text("Its \(replacement.savedCount) foods are replaced with the \(replacement.newCount) in this import. Foods in My Foods stay.")
            }
        }
        // Set by a button in the list; see `observes(_:)` (issue #34).
        .observes(replacement != nil)
    }

    // MARK: Restaurant

    private enum Blocker {
        case save(MenuSaveBlocker)
        case restaurantDeleted
    }

    private func blocker(for target: Target, foodCount: Int) -> Blocker? {
        let savedName: String
        switch target {
        case .deleted: return .restaurantDeleted
        case .existing(let menu) where restaurant != nil: savedName = menu.name
        case .new, .existing: savedName = name
        }
        return MenuSaveBlocker(name: savedName, foodCount: foodCount).map(Blocker.save)
    }

    private func restaurantSection(_ preview: MenuPreview, target: Target, blocker: Blocker?) -> some View {
        Section {
            if restaurant == nil {
                TextField("Name", text: $name, prompt: Text("Restaurant name"))
                    .accessibilityIdentifier("restaurant-preview-name")
            } else if case .existing(let menu) = target {
                Text(menu.name)
                    .accessibilityIdentifier("restaurant-preview-fixed-name")
            }
            VStack(alignment: .leading, spacing: 4) {
                if preview.toCheck.isEmpty {
                    Text("^[\(preview.foodCount) food](inflect: true) found.")
                } else {
                    Text("^[\(preview.foodCount) food](inflect: true) found, \(preview.toCheck.count) to check.")
                }
                if preview.foodsWithoutServingWeight > 0 {
                    Group {
                        if preview.foodsWithoutServingWeight == preview.foodCount {
                            Text("The menu gives no serving weights, so its foods can only be logged in servings.")
                        } else {
                            Text("No serving weight for ^[\(preview.foodsWithoutServingWeight) food](inflect: true): logged in servings only.")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("restaurant-preview-summary")
            if case .existing(let menu) = target {
                Button("Replace Menu…", role: .destructive) {
                    replacement = Replacement(
                        menu: menu, name: menu.name, savedCount: menu.items.count, newCount: draft.items.count)
                }
                .disabled(blocker != nil || isSaved)
                .accessibilityIdentifier("restaurant-preview-replace")
            }
        } header: {
            Text("Restaurant")
        } footer: {
            // No footer without a note: the Mac shows an empty one as a row.
            if savedName(for: target) != nil || blocker != nil {
                VStack(alignment: .leading, spacing: 4) {
                    if let savedName = savedName(for: target) {
                        Text("\(savedName) is already saved. Add to Menu keeps its other foods; Replace Menu removes them.")
                            .accessibilityIdentifier("restaurant-preview-already-saved")
                    }
                    if let blocker {
                        reason(blocker)
                            .accessibilityIdentifier("restaurant-preview-blocker")
                    }
                }
            }
        }
    }

    /// The saved restaurant the typed name matches.
    private func savedName(for target: Target) -> String? {
        guard restaurant == nil, case .existing(let menu) = target else { return nil }
        return menu.name
    }

    private func reason(_ blocker: Blocker) -> Text {
        switch blocker {
        case .save(.noName): Text("Enter the restaurant’s name to save.")
        case .save(.noFoods): Text("No foods were found, so there’s nothing to save.")
        case .restaurantDeleted: Text("This restaurant was deleted, so its menu can’t be updated.")
        }
    }

    // MARK: Columns

    private var columnSections: some View {
        ForEach(Array(draft.tables.enumerated()), id: \.offset) { table, content in
            Section {
                ForEach(Array(content.columns.enumerated()), id: \.offset) { index, column in
                    RestaurantImportPreviewColumnRow(table: table, index: index, column: column) { role in
                        draft.setRole(role, table: table, column: index, source: .user)
                    }
                }
            } header: {
                if draft.tables.count == 1 {
                    Text("Columns")
                } else {
                    Text("Columns, Table \(table + 1)")
                }
            } footer: {
                if table == draft.tables.count - 1, hasGuess || showsUnread {
                    columnsFooter
                }
            }
        }
    }

    private var hasGuess: Bool {
        draft.tables.contains { $0.columns.contains { $0.roleSource == .modelGuess } }
    }

    private var showsUnread: Bool { suggestionsUnavailable && !draft.unrecognisedHeaders.isEmpty }

    private var columnsFooter: some View {
        VStack(alignment: .leading, spacing: 4) {
            if hasGuess {
                Text("Check each column marked Guess.")
            }
            if showsUnread {
                let unread = draft.unrecognisedHeaders.map { "“\($0.headerText)”" }
                Text("Apple Intelligence isn’t available, so some columns weren’t read: \(unread.formatted(.list(type: .and))). Choose what they hold, or leave them as Not Used.")
                    .accessibilityIdentifier("restaurant-preview-unread")
            }
        }
    }

    // MARK: Foods

    private func checkSection(_ checks: [MenuPreview.Check]) -> some View {
        Section {
            ForEach(checks, id: \.item.key) { check in
                RestaurantImportPreviewFoodRow(
                    item: check.item,
                    reasons: check.flags.map { MenuPreview.reason(for: $0, energyUnit: energyUnit) },
                    needsCheck: false,
                    energyUnit: energyUnit
                )
                .accessibilityIdentifier("restaurant-preview-check-\(check.item.key)")
            }
        } header: {
            Text("To Check")
                .accessibilityIdentifier("restaurant-preview-to-check")
        }
    }

    private func foodSections(_ preview: MenuPreview) -> some View {
        let flagged = Set(preview.toCheck.map(\.item.key))
        return ForEach(Array(preview.sections.enumerated()), id: \.offset) { _, section in
            Section {
                ForEach(section.items, id: \.key) { item in
                    RestaurantImportPreviewFoodRow(
                        item: item, reasons: [], needsCheck: flagged.contains(item.key), energyUnit: energyUnit
                    )
                    .accessibilityIdentifier("restaurant-preview-food-\(item.key)")
                }
            } header: {
                if let title = section.title {
                    Text(title)
                } else {
                    Text("Foods")
                }
            }
        }
    }

    // MARK: Saving

    @ViewBuilder
    private func saveButton(target: Target) -> some View {
        if case .existing(let menu) = target {
            Button("Add to Menu") { add(to: menu) }
                .accessibilityIdentifier("restaurant-preview-add")
        } else if restaurant != nil {
            Button("Add to Menu") {}
                .accessibilityIdentifier("restaurant-preview-add")
        } else {
            Button("Save Restaurant", action: save)
                .accessibilityIdentifier("restaurant-preview-save")
        }
    }

    private var undoManager: UndoManager? { windowUndoManager ?? sheetUndoManager }

    private func save() {
        let undoManager = self.undoManager
        guard (try? modelContext.edit(undoManager: undoManager, {
            try RestaurantMenuStore.save(name: name, items: draft.items, source: source, in: modelContext)
        })) != nil else { return }
        undoManager?.setActionName(String(localized: "Save Restaurant"))
        finish(offer: nil)
    }

    private func add(to menu: RestaurantMenu) {
        // Deleted elsewhere since this was drawn: the preview says so next.
        guard let menu = modelContext.liveModel(of: menu) else { return }
        let undoManager = self.undoManager
        modelContext.edit(undoManager: undoManager) {
            RestaurantMenuStore.add(draft.items, to: menu, source: source)
        }
        finish(offer: offer(String(localized: "Add to Menu"), menu: menu, undoManager: undoManager))
    }

    private func replace(_ replacement: Replacement) {
        // The menu can be deleted elsewhere while the question is open.
        guard let menu = modelContext.liveModel(of: replacement.menu) else {
            return
        }
        let undoManager = self.undoManager
        modelContext.edit(undoManager: undoManager) {
            RestaurantMenuStore.replace(draft.items, in: menu, source: source)
        }
        finish(offer: offer(String(localized: "Replace Menu"), menu: menu, undoManager: undoManager))
    }

    private func offer(_ actionName: String, menu: RestaurantMenu, undoManager: UndoManager?) -> UndoOffer? {
        UndoOffer.after(
            actionName: actionName,
            message: String(localized: "Updated \(menu.name)"),
            undoManager: undoManager,
            systemImage: "checkmark.circle"
        )
    }

    private func finish(offer: UndoOffer?) {
        isSaved = true
        onSave(offer)
    }
}

#if DEBUG
private struct RestaurantImportPreviewHost: View {
    @State var draft: MenuDraft
    var suggestionsUnavailable = false

    var body: some View {
        NavigationStack {
            RestaurantImportPreview(
                draft: $draft, source: .file(name: "juniper-lane.pdf"),
                suggestionsUnavailable: suggestionsUnavailable
            ) { _ in }
        }
    }
}

#Preview("All columns recognised") {
    RestaurantImportPreviewHost(draft: RestaurantImportPreviewSamples.draft())
        .modelContainer(AppStore.makeContainer(.inMemory))
}

#Preview("Guessed column") {
    RestaurantImportPreviewHost(draft: RestaurantImportPreviewSamples.draft(extraColumn: true, guessed: true))
        .modelContainer(AppStore.makeContainer(.inMemory))
}

#Preview("Flagged food, unread column") {
    RestaurantImportPreviewHost(
        draft: RestaurantImportPreviewSamples.draft(extraColumn: true, flagged: true), suggestionsUnavailable: true
    )
    .modelContainer(AppStore.makeContainer(.inMemory))
}

#Preview("Saved restaurant") {
    RestaurantImportPreviewHost(draft: RestaurantImportPreviewSamples.draft())
        .modelContainer(RestaurantImportPreviewSamples.containerWithSavedMenu())
}
#endif
