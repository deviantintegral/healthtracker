import XCTest
#if os(iOS)
import UIKit
#endif

/// The inspector on the Mac and iPad: the Log edits the selected entry's
/// amount and meal's time, type and note in place, with undo; other
/// sections show the shared empty state. iPhone keeps the Edit Amount and
/// Edit Meal sheets.
///
/// `-seed-empty-meals` logs today's Breakfast (Greek Yogurt, 146 kcal at
/// 8:00) and Lunch (Chicken Caesar Salad, 1 bowl, 470 kcal at 12:00), so
/// Dinner and Snack are empty.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class InspectorTests: XCTestCase {
    private let salad = "Chicken Caesar Salad"
    private let yogurt = "Greek Yogurt"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Mac and iPad in regular width have the inspector.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    @MainActor
    private func launch(appearance: String, adding arguments: [String] = []) -> XCUIApplication {
        launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", appearance] + arguments)
    }

    #if os(macOS)
    /// The inspector's Show/Hide button, once it reads `label`, and
    /// checks it's the only one. Hide Inspector is in the open column's
    /// toolbar and Show Inspector in the window's, never both at once.
    @MainActor
    @discardableResult
    private func inspectorButton(_ label: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let buttons = app.buttons.matching(identifier: "toggle-inspector")
        let button = buttons.firstMatch
        XCTAssertTrue(button.wait(for: \.[showing: label], toEqual: true, timeout: 10), "No \(label) button", file: file, line: line)
        // The old button can linger for a moment while the column slides.
        let deadline = Date.now.addingTimeInterval(5)
        while buttons.count != 1, Date.now < deadline {
            RunLoop.current.run(until: .now.addingTimeInterval(0.2))
        }
        XCTAssertEqual(buttons.count, 1, "More than one inspector button", file: file, line: line)
        return button
    }
    #endif

    /// Select an entry, change its amount in place, see the Log and Today
    /// follow, then undo; an invalid amount isn't saved.
    @MainActor
    func testEditEntryAmountInPlace() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        // Shown by default, with nothing selected.
        _ = element("inspector-empty", in: app)
        attachScreenshot(named: "01 Log inspector with nothing selected", app: app)

        press("entry-row-\(salad)", in: app)
        XCTAssertTrue(waitForText(salad, in: "inspector-title", app: app), "The inspector doesn't show the selected entry")
        let amount = element("inspector-amount", in: app)
        // Shown as stored: one bowl.
        XCTAssertEqual(amount.value as? String, "1")
        attachScreenshot(named: "02 Entry selected", app: app)

        // 2 bowls: 940 kcal, saved without a Save button.
        replaceText(in: amount, with: "2")
        XCTAssertTrue(waitForText("940 kcal", in: "entry-row-\(salad)", app: app), "The Log row didn't update")
        attachScreenshot(named: "03 Amount changed to 2 bowls", app: app)

        // An invalid amount shows an error and isn't saved.
        replaceText(in: amount, with: "0")
        _ = element("inspector-amount-error", in: app)
        XCTAssertTrue(waitForText("940 kcal", in: "entry-row-\(salad)", app: app), "An invalid amount was saved")
        attachScreenshot(named: "04 Invalid amount", app: app)
        replaceText(in: amount, with: "2")

        // Today's Food: 146 + 940.
        select(section: "today", title: "Today", in: app)
        XCTAssertTrue(waitForText("1,086 kcal", in: "today-food", app: app), "Today's Food didn't include the new amount")
        _ = element("inspector-empty", in: app)
        attachScreenshot(named: "05 Today with the shared empty inspector", app: app)

        #if os(macOS)
        // One undo puts both back.
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("616 kcal", in: "today-food", app: app), "Undo didn't restore Today's Food")
        select(section: "log", title: "Log", in: app)
        XCTAssertTrue(waitForText("470 kcal", in: "entry-row-\(salad)", app: app), "Undo didn't restore the Log row")
        press("entry-row-\(salad)", in: app)
        XCTAssertEqual(element("inspector-amount", in: app).value as? String, "1")
        attachScreenshot(named: "06 Amount change undone", app: app)
        #endif
    }

    /// Select a saved meal's header and change its type: it moves and stays
    /// selected, and undo puts it back. An empty meal's change keeps it
    /// selected under its new identity.
    @MainActor
    func testEditMealInPlace() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        // The first saved meal's header is Breakfast.
        press("meal-header", in: app)
        XCTAssertTrue(waitForText("Breakfast", in: "inspector-title", app: app), "The inspector doesn't show the selected meal")
        _ = element("inspector-meal-time", in: app)
        attachScreenshot(named: "07 Saved meal selected", app: app)

        choose("Snack", in: "inspector-meal-type", app: app)
        _ = element("meal-actions-Snack", in: app)
        XCTAssertTrue(waitForText("Snack", in: "inspector-title", app: app), "The changed meal isn't still selected")
        attachScreenshot(named: "08 Meal type changed to Snack", app: app)

        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        _ = element("meal-actions-Breakfast", in: app)
        XCTAssertTrue(waitForText("Breakfast", in: "inspector-title", app: app), "Undo didn't restore the meal in the inspector")
        attachScreenshot(named: "09 Meal type change undone", app: app)
        #endif

        // Today's empty Dinner: changed to Snack, it stays selected.
        press("empty-meal-Dinner", in: app)
        XCTAssertTrue(waitForText("Dinner", in: "inspector-title", app: app), "The inspector doesn't show the empty meal")
        XCTAssertTrue(waitForText("Nothing logged", in: "inspector-summary", app: app))
        attachScreenshot(named: "10 Empty meal selected", app: app)
        choose("Snack", in: "inspector-meal-type", app: app)
        XCTAssertTrue(waitForText("Snack", in: "inspector-title", app: app), "The empty meal lost its selection")
        _ = element("empty-meal-Dinner", in: app)
    }

    /// Several selected, the inspector hidden and shown again, and the
    /// "open for editing" actions that show it.
    @MainActor
    func testSelectionStatesAndShowHide() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        #if os(macOS)
        // Open: Hide Inspector is above the inspector column, in Log and
        // Foods alike.
        inspectorButton("Hide Inspector", in: app)
        attachScreenshot(named: "11 Log with the inspector open", app: app)
        select(section: "foods", title: "Foods", in: app)
        _ = element("foods-favorites-filter", in: app)
        inspectorButton("Hide Inspector", in: app)
        attachScreenshot(named: "11 Foods with the inspector open", app: app)
        select(section: "log", title: "Log", in: app)

        // One of the two foods is a favourite before both are selected.
        press("entry-row-\(yogurt)", in: app)
        chooseFavourite("Add to Favourites", on: yogurt, in: app)

        // ⌘-click adds to the selection.
        let saladRow = element("entry-row-\(salad)", in: app)
        XCUIElement.perform(withKeyModifiers: .command) {
            saladRow.click()
        }
        _ = element("inspector-multiple", in: app)
        attachScreenshot(named: "11 Several selected", app: app)

        // Add to Favourites adds the salad and keeps the yogurt, rather than
        // swapping them.
        chooseFavourite("Add to Favourites", on: salad, in: app)
        chooseFavourite("Remove from Favourites", on: salad, in: app)

        XCTContext.runActivity(named: "A quick right-click acts on the food left selected") { _ in
            checkQuickRightClick(in: app)
        }

        // ⌃⌘I hides it; selecting doesn't bring it back.
        app.typeKey("i", modifierFlags: [.command, .control])
        XCTAssertTrue(waitUntilGone("inspector-multiple", in: app), "⌃⌘I didn't hide the inspector")
        press("entry-row-\(yogurt)", in: app)
        XCTAssertFalse(exists("inspector-amount", in: app), "Selecting opened the hidden inspector")
        // Hidden: Show Inspector is in the window's toolbar instead.
        inspectorButton("Show Inspector", in: app)
        attachScreenshot(named: "12 Inspector hidden", app: app)
        select(section: "foods", title: "Foods", in: app)
        _ = element("foods-favorites-filter", in: app)
        // The toolbar buttons show and hide it too.
        press(inspectorButton("Show Inspector", in: app))
        _ = element("inspector-empty", in: app)
        press(inspectorButton("Hide Inspector", in: app))
        XCTAssertTrue(waitUntilGone("inspector-empty", in: app), "Hide Inspector didn't hide it")
        inspectorButton("Show Inspector", in: app)
        // Off the toolbar, so no help tag covers it in the screenshot.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.6)).hover()
        RunLoop.current.run(until: .now.addingTimeInterval(1.5))
        attachScreenshot(named: "12 Foods with the inspector hidden", app: app)
        select(section: "log", title: "Log", in: app)

        // Double-click opens it with the amount field focused, not a sheet.
        element("entry-row-\(yogurt)", in: app).doubleClick()
        let amount = element("inspector-amount", in: app)
        XCTAssertTrue(waitForFocus(amount), "Double-click didn't focus the amount")
        XCTAssertFalse(exists("entry-save", in: app), "Double-click opened the Edit Amount sheet")

        // Edit Meal… opens the inspector, not a sheet.
        app.typeKey("i", modifierFlags: [.command, .control])
        press("meal-actions-Lunch", in: app)
        press(app.menuItems["Edit Meal…"].firstMatch)
        _ = element("inspector-meal-time", in: app)
        XCTAssertTrue(waitForText("Lunch", in: "inspector-title", app: app))
        XCTAssertFalse(exists("meal-save", in: app), "Edit Meal… opened its sheet")
        #else
        // The toolbar button hides it; selecting doesn't bring it back.
        pressToolbarButton("toggle-inspector", label: "Hide Inspector", in: app)
        XCTAssertTrue(waitUntilGone("inspector-empty", in: app), "Hide Inspector didn't hide it")
        press("entry-row-\(yogurt)", in: app)
        XCTAssertFalse(exists("inspector-amount", in: app), "Selecting opened the hidden inspector")
        attachScreenshot(named: "12 Inspector hidden", app: app)

        // The menu favourites the food (issue #308).
        chooseFavourite("Add to Favourites", on: yogurt, in: app)
        chooseFavourite("Remove from Favourites", on: yogurt, in: app)

        // Edit Amount… opens it, not a sheet.
        element("entry-row-\(yogurt)", in: app).press(forDuration: 1)
        let edit = app.buttons["Edit Amount…"].firstMatch
        XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit Amount… missing")
        press(edit)
        _ = element("inspector-amount", in: app)
        XCTAssertFalse(exists("entry-save", in: app), "Edit Amount… opened its sheet")
        attachScreenshot(named: "13 Edit Amount opens the inspector", app: app)
        #endif
    }

    /// The Log inspector in dark mode, for the PR's evidence.
    @MainActor
    func testEvidenceDarkModeScreenshots() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launch(appearance: "dark")
        select(section: "log", title: "Log", in: app)
        _ = element("inspector-empty", in: app)
        attachScreenshot(named: "Dark nothing selected", app: app)
        press("entry-row-\(salad)", in: app)
        _ = element("inspector-amount", in: app)
        attachScreenshot(named: "Dark entry selected", app: app)
        press("meal-header", in: app)
        _ = element("inspector-meal-time", in: app)
        attachScreenshot(named: "Dark saved meal selected", app: app)
        press("empty-meal-Dinner", in: app)
        XCTAssertTrue(waitForText("Dinner", in: "inspector-title", app: app))
        attachScreenshot(named: "Dark empty meal selected", app: app)
    }

    #if os(iOS)
    /// iPhone has no inspector: an entry opens the Edit Amount sheet, which
    /// also favourites, edits and deletes (issue #308), and Edit Meal… its
    /// sheet, as before. `-seed-recipes` adds a recipe, Tomato lentil soup
    /// (3 servings, 150 kcal each), logged for yesterday's dinner.
    @MainActor
    func testPhoneKeepsTheSheets() throws {
        try XCTSkipIf(hasInspector, "iPad uses the inspector")
        let app = launch(appearance: "light", adding: ["-seed-recipes", "YES"])
        select(section: "log", title: "Log", in: app)
        XCTAssertFalse(exists("toggle-inspector", in: app), "iPhone shows the inspector button")

        press("entry-row-\(salad)", in: app)
        _ = element("entry-save", in: app)

        XCTContext.runActivity(named: "Favourite the food from the sheet") { _ in
            // Its food isn't a favourite yet; the button follows the change.
            let favourite = editorButton("entry-editor-favorite", in: app)
            XCTAssertEqual(favourite.label, "Add to Favourites")
            press(favourite)
            XCTAssertTrue(favourite.wait(for: \.label, toEqual: "Remove from Favourites", timeout: 10), "The food wasn't favourited")
            attachScreenshot(named: "Phone Edit Amount with its actions", app: app)
        }

        XCTContext.runActivity(named: "Edit the food from the sheet, with an unsaved amount") { _ in
            setAmount("2", in: app)
            press("keyboard-done", in: app)

            // The food's editor opens over the sheet, and Save closes back
            // to it.
            press(editorButton("entry-editor-edit-food", in: app))
            XCTAssertEqual(element("food-name", in: app).value as? String, salad)
            let energy = foodEnergy(in: app)
            XCTAssertEqual(energy.stringValue, "470")
            setAmount("500", identifier: "food-energy", in: app)
            XCTAssertTrue(energy.wait(for: \.stringValue, toEqual: "500", timeout: 10), "The energy reads \(energy.stringValue ?? "nothing")")
            press("food-save", in: app)
            XCTAssertTrue(waitUntilGone("food-name", in: app), "Save didn't close Edit Food")

            // The typed amount is still there, and counts with the label the
            // food was logged with: 2 × 470.
            let amount = app.descendants(matching: .any).matching(identifier: "entry-amount").firstMatch
            scroll(to: amount, in: app, direction: .up)
            XCTAssertEqual(amount.stringValue, "2")
            XCTAssertTrue(waitForText("940 kcal", in: "amount-energy", app: app), "Editing the food changed the logged one")

            // The food itself has the new value. Cancel closes back too.
            press(editorButton("entry-editor-edit-food", in: app))
            XCTAssertEqual(foodEnergy(in: app).stringValue, "500")
            press(app.navigationBars["Edit Food"].buttons["Cancel"].firstMatch)
            XCTAssertTrue(waitUntilGone("food-form", in: app), "Edit Food didn't close")

            press("entry-save", in: app)
            XCTAssertTrue(waitUntilGone("entry-save", in: app), "Save didn't close the sheet")
            XCTAssertTrue(waitForText("940 kcal", in: "entry-row-\(salad)", app: app), "The amount wasn't saved")
        }

        XCTContext.runActivity(named: "Delete from the sheet, then Undo") { _ in
            press("entry-row-\(salad)", in: app)
            press(editorButton("entry-editor-delete", in: app))
            XCTAssertTrue(waitUntilGone("entry-save", in: app), "Delete from Log didn't close the sheet")
            XCTAssertTrue(waitForText("Deleted \(salad)", in: "log-deleted", app: app), "No Deleted banner")
            XCTAssertTrue(waitUntilGone("entry-row-\(salad)", in: app), "The food wasn't deleted")
            press("log-deleted-undo", in: app)
            XCTAssertTrue(waitForText("940 kcal", in: "entry-row-\(salad)", app: app), "Undo didn't restore the food as it was")
        }

        press("meal-actions-Breakfast", in: app)
        let edit = app.buttons["Edit Meal…"].firstMatch
        XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit Meal… missing")
        press(edit)
        _ = element("meal-save", in: app)
        press(app.buttons["Cancel"].firstMatch)
        XCTAssertTrue(waitUntilGone("meal-save", in: app), "Edit Meal didn't close")

        XCTContext.runActivity(named: "Edit a recipe from the sheet") { _ in
            let soup = "Tomato lentil soup"
            press(app.buttons["Previous Day"].firstMatch)
            press("entry-row-\(soup)", in: app)
            let editRecipe = editorButton("entry-editor-edit-food", in: app)
            XCTAssertEqual(editRecipe.label, "Edit Recipe…")
            press(editRecipe)
            XCTAssertEqual(element("recipe-name", in: app).value as? String, soup)
            let servings = recipeServings(in: app)
            XCTAssertEqual(servings.stringValue, "3")
            setAmount("2", identifier: "recipe-servings", in: app)
            XCTAssertTrue(servings.wait(for: \.stringValue, toEqual: "2", timeout: 10), "The servings read \(servings.stringValue ?? "nothing")")
            press("recipe-save", in: app)
            XCTAssertTrue(waitUntilGone("recipe-save", in: app), "Save didn't close Edit Recipe")

            // A serving is now 225 kcal; the one logged stays 150.
            XCTAssertTrue(waitForText("150 kcal", in: "amount-energy", app: app), "Editing the recipe changed the logged one")
            press(editorButton("entry-editor-edit-food", in: app))
            XCTAssertEqual(recipeServings(in: app).stringValue, "2", "The recipe wasn't saved")
            press(app.navigationBars["Edit Recipe"].buttons["Cancel"].firstMatch)
            XCTAssertTrue(waitUntilGone("recipe-save", in: app), "Edit Recipe didn't close")
        }
    }

    /// The end of iPhone's Edit Amount sheet and a logged food's context
    /// menu, in light and dark mode, for the PR's evidence.
    @MainActor
    func testEvidencePhoneFoodActions() throws {
        try XCTSkipIf(hasInspector, "iPad uses the inspector")
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            let name = appearance == "dark" ? "Dark" : "Light"
            press("entry-row-\(salad)", in: app)
            _ = editorButton("entry-editor-delete", in: app)
            attachScreenshot(named: "\(name) phone Edit Amount actions", app: app)
            press(app.buttons["Cancel"].firstMatch)
            XCTAssertTrue(waitUntilGone("entry-save", in: app), "The sheet didn't close")

            element("entry-row-\(salad)", in: app).press(forDuration: 1)
            let item = app.buttons["Add to Favourites"].firstMatch
            XCTAssertTrue(item.waitToExist(timeout: 10), "Add to Favourites missing")
            attachFullScreenshot(named: "\(name) phone food menu with Favourites")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
            XCTAssertTrue(item.waitToDisappear(timeout: 10), "The menu didn't close")
        }
    }
    #endif

    // MARK: Helpers

    #if os(iOS)
    /// One of the Edit Amount sheet's action rows, scrolled into view.
    @MainActor
    private func editorButton(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let button = app.buttons.matching(identifier: identifier).firstMatch
        scroll(to: button, in: app)
        XCTAssertTrue(button.waitToExist(timeout: 10), "\(identifier) missing")
        return button
    }

    /// Edit Food's Energy field, scrolled into view.
    @MainActor
    private func foodEnergy(in app: XCUIApplication) -> XCUIElement {
        let field = app.descendants(matching: .any).matching(identifier: "food-energy").firstMatch
        // From the margin: a drag in Notes scrolls the field.
        return scroll(to: field, in: element("food-form", in: app), x: 0.02)
    }

    /// Edit Recipe's Servings field, scrolled into view.
    @MainActor
    private func recipeServings(in app: XCUIApplication) -> XCUIElement {
        let field = app.descendants(matching: .any).matching(identifier: "recipe-servings").firstMatch
        return scroll(to: field, in: element("recipe-form", in: app), x: 0.02)
    }
    #endif

    /// Chooses `title` (Add to or Remove from Favourites) in the context
    /// menu of `food`'s row.
    @MainActor
    private func chooseFavourite(_ title: String, on food: String, in app: XCUIApplication) {
        openContextMenu(of: element("entry-row-\(food)", in: app))
        #if os(macOS)
        // The Food menu, closed, has an item with the same title.
        let query = app.menuItems.matching(NSPredicate(format: "title == %@", title))
        let deadline = Date.now.addingTimeInterval(10)
        var item: XCUIElement?
        repeat {
            item = query.allElementsBoundByIndex.first { $0.isHittable }
        } while item == nil && Date.now < deadline
        guard let item else { return XCTFail("\(title) missing from \(food)'s menu") }
        press(item)
        #else
        let item = app.buttons[title].firstMatch
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(title) missing from \(food)'s menu")
        press(item)
        XCTAssertTrue(item.waitToDisappear(timeout: 10), "The menu didn't close")
        #endif
    }

    #if os(macOS)
    /// Issue #425, with both foods selected: a click on the yogurt selects
    /// it alone only once the double-click interval has passed, so a
    /// right-click before then opens the menu for both. Its Delete must
    /// delete only the yogurt, the one food selected by the time it's
    /// chosen. Leaves both selected again.
    ///
    /// XCTest waits about that interval after a click, so not every
    /// right-click is early enough. This tries three times, and checks
    /// nothing when none is (`SelectionMenuTargetTests` always runs).
    @MainActor
    private func checkQuickRightClick(in app: XCUIApplication) {
        // The elements, not coordinates: a coordinate is looked up again
        // for each click, which makes the right-click later.
        let saladRow = element("entry-row-\(salad)", in: app)
        let yogurtRow = element("entry-row-\(yogurt)", in: app)
        var openedForBoth = false
        var tries = 0
        while !openedForBoth, tries < 3 {
            tries += 1
            _ = element("inspector-multiple", in: app)
            yogurtRow.click()
            yogurtRow.rightClick()
            // Disabled when the menu opened for more than one food.
            guard let edit = menuItem("Edit Amount…", in: app) else { return XCTFail("Edit Amount… missing from the menu") }
            openedForBoth = !edit.isEnabled
            if !openedForBoth {
                // Too late: the menu is the yogurt's. Select both again.
                app.typeKey(.escape, modifierFlags: [])
                XCUIElement.perform(withKeyModifiers: .command) {
                    saladRow.click()
                }
            }
        }
        guard openedForBoth else {
            return XCTContext.runActivity(named: "No right-click was early enough: issue #425 not checked") { _ in }
        }
        // Under the open menu, the click's selection arrives.
        _ = element("inspector-amount", in: app)
        guard let delete = menuItem("Delete", in: app) else { return XCTFail("Delete missing from the menu") }
        press(delete)
        XCTAssertTrue(waitUntilGone("entry-row-\(yogurt)", in: app), "Delete didn't delete the selected food")
        XCTAssertTrue(exists("entry-row-\(salad)", in: app), "Delete also deleted a food that was no longer selected")
        // Back to both foods, selected.
        app.typeKey("z", modifierFlags: .command)
        press("entry-row-\(yogurt)", in: app)
        XCUIElement.perform(withKeyModifiers: .command) {
            saladRow.click()
        }
        _ = element("inspector-multiple", in: app)
    }

    /// The item titled `title` in the open context menu. The Mac's closed
    /// menu bar menus have items with the same titles.
    @MainActor
    private func menuItem(_ title: String, in app: XCUIApplication) -> XCUIElement? {
        let query = app.menuItems.matching(NSPredicate(format: "title == %@", title))
        let deadline = Date.now.addingTimeInterval(10)
        var item: XCUIElement?
        repeat {
            item = query.allElementsBoundByIndex.first { $0.isHittable }
        } while item == nil && Date.now < deadline
        return item
    }
    #endif

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.waitToDisappear(timeout: timeout)
    }

    /// Waits until the element's label or value contains `text`. It finds
    /// the element by identifier and then reads its text: a predicate on
    /// label and value makes XCTest read them from every element, which
    /// timed out on iPad.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        let found = element(identifier, in: app)
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if found.label.contains(text) || (found.value as? String)?.contains(text) == true { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        print("waitForText: \(identifier) shows label \"\(found.label)\", value \"\(found.value ?? "")\"")
        return false
    }

    @MainActor
    private func waitForFocus(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if element.value(forKey: "hasKeyboardFocus") as? Bool == true { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }

    /// Replaces a field's text and presses Return, which saves it.
    @MainActor
    private func replaceText(in field: XCUIElement, with text: String) {
        #if os(macOS)
        press(field)
        field.typeKey("a", modifierFlags: .command)
        field.typeText(text + XCUIKeyboardKey.return.rawValue)
        #else
        // A tap doesn't reliably put the cursor at the end of the
        // right-aligned field, so select the number (a single word in these
        // tests) with a double tap and type over it.
        press(field)
        field.doubleTap()
        field.typeText(text + XCUIKeyboardKey.return.rawValue)
        #endif
    }

    /// Picks `option` in a picker.
    @MainActor
    private func choose(_ option: String, in identifier: String, app: XCUIApplication) {
        press(identifier, in: app)
        #if os(macOS)
        let item = app.menuItems[option].firstMatch
        #else
        let item = app.buttons[option].firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(option) option missing")
        press(item)
    }
}
