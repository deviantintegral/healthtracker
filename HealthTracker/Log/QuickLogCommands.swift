import HealthCore
import HealthStore
import Observation
import SwiftData
import SwiftUI

/// The Log's clipboard: a copied meal, or copied or cut foods, shared by
/// every window. It holds only identifiers, in memory: it never touches the
/// system pasteboard, so iOS never asks to allow pasting and foods can't be
/// pasted into other apps. The rules are HealthCore's `LogClipboardContent`.
@MainActor
@Observable
final class LogClipboard {
    static let shared = LogClipboard()

    var content: LogClipboardContent<PersistentIdentifier>?

    /// Bumped when meals or foods change in the store while the clipboard
    /// holds something. Deleting what was copied (here, in another window,
    /// by undo or through iCloud) changes nothing a view observes, so
    /// without this Paste would stay enabled with nothing to paste.
    private var storeRevision = 0
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private init() {
        let center = NotificationCenter.default
        // Any context, so the Health engine's and restores' saves count.
        observers.append(center.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] notification in
            guard LogClipboard.touchesLog(notification.userInfo) else { return }
            MainActor.assumeIsolated { self?.storeDidChange() }
        })
        // iCloud merges.
        observers.append(center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.storeDidChange() }
        })
    }

    /// The entries Paste would use now, in order; empty disables Paste.
    /// A view calling this in its body follows the clipboard and the
    /// store.
    func entriesToPaste(in context: ModelContext) -> [FoodEntry] {
        guard let content else { return [] }
        _ = storeRevision
        return Meal.entriesToPaste(content, in: context)
    }

    private func storeDidChange() {
        if content != nil { storeRevision &+= 1 }
    }

    /// Whether a `ModelContext.didSave` notification inserted, updated or
    /// deleted a meal or a logged food.
    private nonisolated static func touchesLog(_ userInfo: [AnyHashable: Any]?) -> Bool {
        guard let userInfo else { return false }
        let keys: [ModelContext.NotificationKey] = [.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
        let names: Set<String> = [Schema.entityName(for: Meal.self), Schema.entityName(for: FoodEntry.self)]
        return keys.contains { key in
            let identifiers = userInfo[key.rawValue] as? [PersistentIdentifier] ?? []
            return identifiers.contains { names.contains($0.entityName) }
        }
    }
}

/// What the Food menu's Log Again and Save Meal as Recipe items do with the
/// focused window's Log selection (`nil` when nothing is selected).
/// `logAgain` is `nil` when no entries are selected (only a meal),
/// `logMealAgain` when the selection spans meals or its meal is on today,
/// and `saveAsRecipe` when it spans meals or has no foods.
struct LogSelectionActions {
    let logAgain: (() -> Void)?
    let logMealAgain: (() -> Void)?
    /// Opens the recipe editor with the selected meal's foods (all of
    /// them when its header is selected).
    let saveAsRecipe: (() -> Void)?
    /// Food > Move To for the selected foods: the day's meals, the foods'
    /// own one disabled. Empty when no foods are selected.
    var moveTo: [MoveToItem] = []
}

/// Copy, Cut and Paste in the focused window's Log. A `nil` item is
/// disabled.
struct LogPasteboardActions {
    struct Item {
        let title: String
        let perform: () -> Void
    }

    /// The selected foods, or else the selected meal.
    let copy: Item?
    /// The selected foods.
    let cut: Item?
    /// Into the one meal the selection is in.
    let paste: Item?
}

extension FocusedValues {
    /// The focused window's Log selection, if it has one.
    @Entry var logSelectionActions: LogSelectionActions?
    /// Set while a Log is shown with no sheet open.
    @Entry var logPasteboard: LogPasteboardActions?
}

/// Edit > Copy (⌘C), Cut (⌘X) and Paste (⌘V) for the Log, enabled only
/// while the focused window shows a Log with no sheet open and no inspector
/// field focused, and the selection gives them something to act on: Copy
/// and Cut need selected foods (Copy also takes a selected meal), and Paste
/// needs a selection in one meal and something on the clipboard. Anywhere
/// else they are disabled and the system's Cut, Copy and Paste handle ⌘X,
/// ⌘C and ⌘V, so text fields in Foods, Settings, sheets and inspectors
/// edit text as usual. Their titles say what they act on ("Copy 2 Foods",
/// "Paste into Lunch"), which also keeps them apart from the system's items
/// just below.
///
/// The menu bar sends a shortcut to the first item that has it, even a
/// disabled one, which then swallows it. So the items come before the
/// system's Cut, Copy and Paste (after them, the system's Copy took ⌘C in
/// the Log), and each has its shortcut only while it is enabled (otherwise
/// it took ⌘C and ⌘V from text fields). A view-scoped focused value on the
/// Log list was tried first, but a clicked row doesn't give the list
/// keyboard focus, so the items stayed disabled.
struct LogPasteboardCommands: Commands {
    @FocusedValue(\.logPasteboard) private var pasteboard

    var body: some Commands {
        CommandGroup(before: .pasteboard) {
            item(pasteboard?.cut, placeholder: String(localized: "Cut Food"), key: "x")
            item(pasteboard?.copy, placeholder: String(localized: "Copy Food"), key: "c")
            item(pasteboard?.paste, placeholder: String(localized: "Paste into Meal"), key: "v")
            Divider()
        }
    }

    private func item(_ item: LogPasteboardActions.Item?, placeholder: String, key: KeyEquivalent) -> some View {
        Button(item?.title ?? placeholder) { item?.perform() }
            .keyboardShortcut(item == nil ? nil : KeyboardShortcut(key, modifiers: .command))
            .disabled(item == nil)
    }
}

/// The Food menu: log quick calories, repeat logged food, log the food
/// selected in Foods, save a meal as a recipe, favourite foods and review scans in the focused window. ⌘D follows the Mac's
/// Duplicate convention. Favourites use ⌥⌘L, not Mail's Flag (⇧⌘L): that is
/// the system's Search With Google service, which a menu item here would
/// take over even while disabled (issue #52). Services' default shortcuts
/// are ⌘ or ⇧⌘, so ⌥⌘L doesn't clash with one.
struct FoodCommands: Commands {
    @FocusedValue(\.newItem) private var newItem
    @FocusedValue(\.logSelectionActions) private var log
    @FocusedValue(\.logFood) private var logFood
    @FocusedValue(\.favoriteTarget) private var favorites
    @FocusedValue(\.referenceTarget) private var reference
    @FocusedValue(\.reviewScan) private var reviewScan
    @FocusedValue(\.rescanScans) private var rescanScans
    @FocusedValue(\.restaurantActions) private var restaurant
    @FocusedValue(\.openForms) private var openForms

    var body: some Commands {
        CommandMenu("Food") {
            // ⌥⌘E (E for energy): ⌥⌘ keeps clear of the system Services'
            // ⌘ and ⇧⌘ shortcuts (issue #52). It opens the form for the
            // Log's selected meal, else the current hour's.
            Button("Log Quick Calories…") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .quickCalories } }
                .keyboardShortcut("e", modifiers: [.command, .option])
                .disabled(newItem == nil)
            Divider()
            Button("Log Again Today") { log?.logAgain?() }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(log?.logAgain == nil)
            Button("Log Meal Again Today") { log?.logMealAgain?() }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(log?.logMealAgain == nil)
            // Foods' one selected food or recipe, to today. ⌘L isn't one of
            // the system Services' shortcuts (issue #52).
            Button("Log…") { openForms.ifNoFormIsOpen { logFood?.perform() } }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(logFood == nil)
            // ⌥⇧⌘R: next to Review Scan… (⇧⌘R) and Rescan (⌥⌘R).
            Button("Save Meal as Recipe…") { openForms.ifNoFormIsOpen { log?.saveAsRecipe?() } }
                .keyboardShortcut("r", modifiers: [.command, .option, .shift])
                .disabled(log?.saveAsRecipe == nil)
            moveToMenu
            Divider()
            Button(favorites.map { Favorites.title(for: $0.foods) } ?? String(localized: "Add to Favourites")) {
                favorites?.toggle()
            }
            .keyboardShortcut("l", modifiers: [.command, .option])
            .disabled(favorites == nil)
            Button(reference?.asksFirst == true ? "Add to My Foods…" : "Add to My Foods") {
                // A restaurant food opens Check Nutrition.
                if reference?.asksFirst == true {
                    openForms.ifNoFormIsOpen { reference?.add() }
                } else {
                    reference?.add()
                }
            }
                .keyboardShortcut("k", modifiers: [.command, .option])
                .disabled(reference == nil)
            Divider()
            // Opens the first finished scan in Foods' To Review.
            Button("Review Scan…") { openForms.ifNoFormIsOpen { reviewScan?.review() } }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(reviewScan == nil)
            // Not while a form is open: a scan whose label then matches
            // is cleared, which closes its review.
            Button("Rescan") { openForms.ifNoFormIsOpen { rescanScans?.rescan() } }
                .keyboardShortcut("r", modifiers: [.command, .option])
                .disabled(rescanScans == nil)
            Divider()
            Button("Rename Restaurant…") { openForms.ifNoFormIsOpen { restaurant?.rename() } }
                .keyboardShortcut("e", modifiers: [.command, .control])
                .disabled(restaurant == nil)
            Button("Import Newer Menu…") { openForms.ifNoFormIsOpen { restaurant?.importNewer() } }
                .keyboardShortcut("o", modifiers: [.command, .control])
                .disabled(restaurant == nil)
            Button("Delete Restaurant…") { openForms.ifNoFormIsOpen { restaurant?.delete() } }
                .keyboardShortcut(.delete, modifiers: [.command, .control])
                .disabled(restaurant == nil)
        }
    }

    /// Move To for the selected foods. ⌃⌘1 Breakfast, ⌃⌘2 Lunch, ⌃⌘3
    /// Dinner and ⌃⌘4 Snack go to the day's latest meal of that type, else
    /// its empty meal (HealthCore's `MoveToRule`), so each means the same
    /// on every day. A second meal of a type has no shortcut.
    private var moveToMenu: some View {
        let items = log?.moveTo ?? []
        return Menu("Move To") {
            ForEach(items) { item in
                Button(item.title, action: item.perform)
                    .keyboardShortcut(item.shortcut.map(Self.shortcut(for:)))
                    .disabled(item.isCurrent)
            }
        }
        .disabled(items.isEmpty)
    }

    private static func shortcut(for type: MealType) -> KeyboardShortcut {
        let number = (MealType.allCases.firstIndex(of: type) ?? 0) + 1
        return KeyboardShortcut(KeyEquivalent(Character(String(number))), modifiers: [.command, .control])
    }
}
