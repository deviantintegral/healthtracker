import Observation
import SwiftData
import SwiftUI

/// The copied meal, shared by every window. It holds only the meal's
/// identifier, in memory: it never touches the system pasteboard, so iOS
/// never asks to allow pasting and meals can't be pasted into other apps.
@MainActor
@Observable
final class MealClipboard {
    static let shared = MealClipboard()

    var mealID: PersistentIdentifier?

    private init() {}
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
}

/// Copy and Paste of meals in the focused window's Log. `nil` actions are
/// disabled.
struct MealPasteboardActions {
    let copy: (() -> Void)?
    let paste: (() -> Void)?
}

extension FocusedValues {
    /// The focused window's Log selection, if it has one.
    @Entry var logSelectionActions: LogSelectionActions?
    /// Set while a Log is shown with no sheet open.
    @Entry var mealPasteboard: MealPasteboardActions?
}

/// Edit > Copy Meal (⌘C) and Paste Meal (⌘V), enabled only while the focused
/// window shows a Log with no sheet open and no inspector field focused
/// (Copy Meal also needs a meal, or entries in one meal, selected).
/// Anywhere else they are disabled and the system's
/// Copy and Paste handle ⌘C and ⌘V, so text fields in Foods, Settings,
/// sheets and inspectors copy and paste text as usual.
///
/// The menu bar sends a shortcut to the first item that has it, even a
/// disabled one, which then swallows it. So the items come before the
/// system's Cut, Copy and Paste (after them, the system's Copy took ⌘C in
/// the Log), and each has its shortcut only while it is enabled (otherwise
/// it took ⌘C and ⌘V from text fields). A view-scoped focused value on the
/// Log list was tried first, but a clicked row doesn't give the list
/// keyboard focus, so the items stayed disabled.
struct MealPasteboardCommands: Commands {
    @FocusedValue(\.mealPasteboard) private var pasteboard

    var body: some Commands {
        CommandGroup(before: .pasteboard) {
            item("Copy Meal", key: "c", action: pasteboard?.copy)
            item("Paste Meal", key: "v", action: pasteboard?.paste)
            Divider()
        }
    }

    private func item(_ title: LocalizedStringKey, key: KeyEquivalent, action: (() -> Void)?) -> some View {
        Button(title) { action?() }
            .keyboardShortcut(action == nil ? nil : KeyboardShortcut(key, modifiers: .command))
            .disabled(action == nil)
    }
}

/// The Food menu: repeat logged food, save a meal as a recipe, favourite
/// foods and review scans in the focused window. ⌘D follows the Mac's Duplicate convention; ⇧⌘L
/// matches Mail's Flag.
struct FoodCommands: Commands {
    @FocusedValue(\.logSelectionActions) private var log
    @FocusedValue(\.favoriteTarget) private var favorites
    @FocusedValue(\.referenceTarget) private var reference
    @FocusedValue(\.reviewScan) private var reviewScan
    @FocusedValue(\.rescanScans) private var rescanScans

    var body: some Commands {
        CommandMenu("Food") {
            Button("Log Again Today") { log?.logAgain?() }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(log?.logAgain == nil)
            Button("Log Meal Again Today") { log?.logMealAgain?() }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(log?.logMealAgain == nil)
            // ⌥⇧⌘R: next to Review Scan… (⇧⌘R) and Rescan (⌥⌘R).
            Button("Save Meal as Recipe…") { log?.saveAsRecipe?() }
                .keyboardShortcut("r", modifiers: [.command, .option, .shift])
                .disabled(log?.saveAsRecipe == nil)
            Divider()
            Button(favorites.map { Favorites.title(for: $0.foods) } ?? String(localized: "Add to Favourites")) {
                favorites?.toggle()
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])
            .disabled(favorites == nil)
            Button("Add to My Foods") { reference?.add() }
                .keyboardShortcut("k", modifiers: [.command, .option])
                .disabled(reference == nil)
            Divider()
            // Opens the first finished scan in Foods' To Review.
            Button("Review Scan…") { reviewScan?.review() }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(reviewScan == nil)
            Button("Rescan") { rescanScans?.rescan() }
                .keyboardShortcut("r", modifiers: [.command, .option])
                .disabled(rescanScans == nil)
        }
    }
}
