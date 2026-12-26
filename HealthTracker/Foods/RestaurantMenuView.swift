import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// One restaurant's menu: where it came from, then its foods under the
/// menu's own headings. Choosing a food adds it to My Foods after the same
/// check as search does, or opens the copy that's there.
struct RestaurantMenuView: View {
    let id: PersistentIdentifier
    /// Leaves the screen, and says that the restaurant was deleted before its
    /// new name could be saved.
    let onGone: () -> Void
    /// Leaves the screen once the restaurant is gone, with the Undo to offer
    /// after a delete here.
    let onClose: (UndoOffer?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @Query private var menus: [RestaurantMenu]
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    /// The menu's foods, decoded once per change: decoding is slow.
    @State private var items: [RestaurantMenuItem] = []
    @State private var searchText = ""
    /// The selected food, by its key.
    @State private var selection: String?
    @State private var renaming: RestaurantRename?
    @State private var deleting: RestaurantDeletion?
    @State private var sheet: MenuSheet?
    @State private var undoOffer: UndoOffer?

    private enum MenuSheet: Identifiable {
        case confirm(RestaurantFoodToConfirm)
        case editFood(Food)
        case importNewer(RestaurantMenu)

        var id: AnyHashable {
            switch self {
            case .confirm(let food): AnyHashable("confirm-\(food.id)")
            case .editFood(let food): AnyHashable(food.persistentModelID)
            case .importNewer: AnyHashable("import")
            }
        }
    }

    private var menu: RestaurantMenu? {
        menus.first { !$0.isDeleted && $0.persistentModelID == id }
    }

    private var isPresenting: Bool { sheet != nil || renaming != nil || deleting != nil }

    private var searchPlacement: SearchFieldPlacement {
        #if os(iOS)
        horizontalSizeClass == .compact ? .navigationBarDrawer(displayMode: .always) : .automatic
        #else
        .automatic
        #endif
    }

    var body: some View {
        let sections = RestaurantMenuListing.sections(of: items, matching: searchText)
        List(selection: $selection) {
            if searchText.trimmed.isEmpty, let menu {
                originSection(RestaurantMenuOrigin(menu))
            }
            ForEach(sections, id: \.title) { section in
                Section {
                    ForEach(section.items, id: \.key) { item in
                        row(item)
                            .tag(item.key)
                    }
                } header: {
                    if let title = section.title {
                        Text(verbatim: title)
                    }
                }
            }
        }
        .contextMenu(forSelectionType: String.self) { keys in
            if let key = keys.first {
                Button("Add to My Foods…", systemImage: "plus") { choose(key) }
                    .accessibilityIdentifier("saved-menu-add")
            }
        } primaryAction: { keys in
            if let key = keys.first { choose(key) }
        }
        .searchable(text: $searchText, placement: searchPlacement, prompt: "Search Menu")
        .overlay {
            if sections.isEmpty && !searchText.trimmed.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .navigationTitle(menu?.name ?? "")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Restaurant Actions", systemImage: "ellipsis") {
                    Button("Rename…", systemImage: "pencil", action: rename)
                        .accessibilityIdentifier("restaurant-rename")
                    Button("Import Newer Menu…", systemImage: "square.and.arrow.down", action: importNewer)
                        .accessibilityIdentifier("restaurant-import-newer")
                    Button("Delete Restaurant…", systemImage: "trash", role: .destructive, action: askToDelete)
                        .accessibilityIdentifier("restaurant-delete")
                }
                .accessibilityIdentifier("restaurant-actions")
            }
        }
        .undoBanner($undoOffer, undoManager: undoManager)
        .restaurantQuestions(renaming: $renaming, deleting: $deleting, onGone: onGone, onDeleted: onClose)
        .sheet(item: $sheet, onDismiss: leaveIfGone) { sheet in
            Group {
                switch sheet {
                case .confirm(let food):
                    RestaurantFoodSheet(food: food) { use in
                        finish(food, use)
                    } onGone: {
                        self.sheet = nil
                    }
                case .editFood(let food):
                    EditFoodSheet(food: food, undoManager: undoManager)
                case .importNewer(let menu):
                    RestaurantImportSheet(into: menu, undoManager: undoManager) { offer in
                        self.sheet = nil
                        undoOffer = offer
                    }
                }
            }
            .countsAsOpenForm()
        }
        .focusedSceneValue(\.restaurantActions, menu.map { menu in
            RestaurantActions(
                id: .init(restaurant: menu.persistentModelID, isOpen: true),
                rename: rename, importNewer: importNewer, delete: askToDelete)
        })
        // Food > Add to My Foods…, for the selected food.
        .focusedSceneValue(\.referenceTarget, selection.map { key in
            ReferenceTarget(asksFirst: true) { choose(key) }
        })
        .task(id: menu?.modifiedAt) { items = menu?.items ?? [] }
        // The questions too, and Check Nutrition handing over to the editor.
        .countsAsOpenForm(while: isPresenting)
        // Deleted in another window or by sync, or its import undone.
        .onChange(of: menu == nil) { leaveIfGone() }
        .onChange(of: renaming == nil && deleting == nil) { leaveIfGone() }
        // The toolbar's menu sets these; see `observes(_:)`.
        .observes(sheet == nil)
        .observes(renaming?.id)
        .observes(deleting?.id)
    }

    /// The file's name or the link, and the date of the import.
    private func originSection(_ origin: RestaurantMenuOrigin) -> some View {
        Section {
            if let url = origin.url {
                Link(destination: url) {
                    Label("Open Link", systemImage: "safari")
                }
                .accessibilityIdentifier("saved-menu-open-link")
            } else if let text = origin.text {
                LabeledContent("Source") {
                    Text(verbatim: text)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityIdentifier("saved-menu-source")
            }
            if let date = origin.importedAt {
                LabeledContent("Imported", value: date.formatted(date: .abbreviated, time: .omitted))
                    .accessibilityIdentifier("saved-menu-imported")
            }
        }
        .selectionDisabled()
    }

    private func row(_ item: RestaurantMenuItem) -> some View {
        let energy = item.nutrients[.energy].map { energyUnit.format(kilocalories: $0) }
            ?? String(localized: "Energy unknown")
        return VStack(alignment: .leading, spacing: 2) {
            Text(item.name)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: [item.servingText ?? "", energy].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("saved-menu-food-\(item.key)")
    }

    /// Leaves once the restaurant is gone, but never from under a form or
    /// question, which would close with what was typed: it waits for that to
    /// close.
    private func leaveIfGone() {
        if menu == nil, !isPresenting { onClose(nil) }
    }

    private func choose(_ key: String) {
        guard let menu, let item = items.first(where: { $0.key == key }) else { return }
        let result = RestaurantMenuSearch.Result(menuIdentifier: menu.identifier, menuName: menu.name, item: item)
        switch result.start(in: modelContext) {
        case .use(let food): sheet = .editFood(food)
        case .confirm(let food): sheet = .confirm(food)
        case .gone: break
        }
    }

    /// Does what the confirmation's user chose. A new food opens in its
    /// editor, since this screen has nowhere to show it.
    private func finish(_ confirmed: RestaurantFoodToConfirm, _ use: RestaurantFoodUse) {
        guard let done = confirmed.apply(use, in: modelContext, undoManager: undoManager) else {
            sheet = nil
            return
        }
        switch use {
        case .add, .addAsNew:
            sheet = .editFood(done.food)
        case .update, .existing:
            sheet = nil
            undoOffer = done.offer
        }
    }

    private func rename() {
        if let menu { renaming = RestaurantRename(menu: menu) }
    }

    private func importNewer() {
        if let menu { sheet = .importNewer(menu) }
    }

    private func askToDelete() {
        if let menu { deleting = RestaurantDeletion(menu: menu, foodCount: menu.items.count) }
    }
}
