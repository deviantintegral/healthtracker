import HealthCore
import SwiftUI

/// Something the File menu (or, on iOS, a tapped reminder) can create in
/// the focused window.
enum NewItem: Hashable, Identifiable {
    case meal
    case food
    /// Scan Food (File > Scan Food…): a barcode first, then the label.
    case scanFood
    case recipe
    /// A recipe imported from a link or photos (File > Import Recipe…).
    case importRecipe
    /// A recipe shared as a `.htrecipe` file (File > Import Recipe File…).
    case importRecipeFile
    /// A restaurant's menu from a link or PDF (File > Import Restaurant
    /// Menu…).
    case importMenu
    case weight
    /// Add Food for today's meal of this type, or for a new meal of this
    /// type when there's none yet. Requested by a meal reminder.
    case addFood(MealType)
    /// Quick Calories (Food > Log Quick Calories…) for the Log's selected
    /// meal, else the meal for the current hour.
    case quickCalories

    var id: Self { self }

    /// The section that shows the new item.
    var section: AppSection {
        switch self {
        case .meal, .addFood, .quickCalories: .log
        case .food, .scanFood, .recipe, .importRecipe, .importRecipeFile, .importMenu: .foods
        case .weight: .weight
        }
    }
}

extension View {
    /// Runs `action` when the File menu requests `item`, then clears the
    /// request. Also runs on appear, because choosing the command can switch
    /// to this section in the same update.
    func onNewItem(_ item: NewItem, request: Binding<NewItem?>, perform action: @escaping () -> Void) -> some View {
        task(id: request.wrappedValue) {
            guard request.wrappedValue == item else { return }
            request.wrappedValue = nil
            action()
        }
    }
}

extension FocusedValues {
    /// Set by the focused window; a command sets it to open that item's
    /// form.
    @Entry var newItem: Binding<NewItem?>?
    /// Set while the focused window shows the Log, or on the Mac Today:
    /// File > Add Food to ‹Meal›….
    @Entry var logAddFood: LogAddFoodAction?
}

/// File > Add Food to ‹Meal›…: opens Add Food for the meal the + menu
/// names (the current hour's type on the day shown).
struct LogAddFoodAction {
    let mealName: String
    let perform: () -> Void
}

/// File menu: New Meal takes ⌘N as the primary action (as New Message does
/// in Mail), so New Window moves to ⌥⌘N. New Recipe takes ⇧⌘N, and Import
/// Recipe… ⌥⇧⌘N. Import Recipe File… takes ⌘O, as Open does elsewhere,
/// since the app has no documents to open. Scan Food… takes ⇧⌘O and Import
/// Restaurant Menu… ⌥⌘O. Add Food to ‹Meal›… takes ⇧⌘A and acts only on a
/// window showing the Log or, on the Mac, Today. New Food takes ⌃⌘N and Log
/// Weight… ⌃⌘W.
struct NewItemCommands: Commands {
    @FocusedValue(\.newItem) private var newItem
    @FocusedValue(\.logAddFood) private var addFood
    @FocusedValue(\.openForms) private var openForms
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Meal") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .meal } }
                .keyboardShortcut("n", modifiers: .command)
                .disabled(newItem == nil)
            Button(addFood.map { String(localized: "Add Food to \($0.mealName)…") } ?? String(localized: "Add Food to Meal…")) {
                openForms.ifNoFormIsOpen { addFood?.perform() }
            }
            .keyboardShortcut("a", modifiers: [.command, .shift])
            .disabled(addFood == nil)
            Button("New Food") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .food } }
                .keyboardShortcut("n", modifiers: [.command, .control])
                .disabled(newItem == nil)
            Button("Scan Food…") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .scanFood } }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .disabled(newItem == nil)
            Button("New Recipe") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .recipe } }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                .disabled(newItem == nil)
            Button("Import Recipe…") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .importRecipe } }
                .keyboardShortcut("n", modifiers: [.command, .shift, .option])
                .disabled(newItem == nil)
            Button("Import Recipe File…") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .importRecipeFile } }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(newItem == nil)
            Button("Import Restaurant Menu…") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .importMenu } }
                .keyboardShortcut("o", modifiers: [.command, .option])
                .disabled(newItem == nil)
            Button("Log Weight…") { openForms.ifNoFormIsOpen { newItem?.wrappedValue = .weight } }
                .keyboardShortcut("w", modifiers: [.command, .control])
                .disabled(newItem == nil)
            Divider()
            Button("New Window") { openWindow(id: HealthTrackerApp.mainWindowID) }
                .keyboardShortcut("n", modifiers: [.command, .option])
        }
    }
}
