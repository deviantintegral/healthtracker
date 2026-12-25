import XCTest

/// Quick logging with seeded sample data (`-seed-quick-logging`): everyday
/// foods, yesterday's breakfast and lunch, and Greek yogurt as a favourite.
/// Covers the Add Food picker's Favourites and Recent sections with a
/// prefilled amount, Log Again, Copy, Cut and Paste of meals and foods, and
/// favourites in Foods. On macOS it drives the menu bar and keyboard
/// shortcuts.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from these screenshots in order.
final class QuickLoggingTests: XCTestCase {
    private let yogurt = "Greek yogurt, plain 2%"
    private let bread = "Whole wheat bread"
    private let peanutButter = "Natural peanut butter"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(appearance: String) -> XCUIApplication {
        launchApp(arguments: ["-seed-quick-logging", "YES", "-ui-appearance", appearance])
    }

    #if os(iOS)
    /// A prefilled amount is selected when the field gains focus, so typing
    /// replaces it; the decimal pad can't add a second decimal separator or
    /// a third decimal place; and Done above the keypad ends editing.
    @MainActor
    func testAmountFieldTypesOverThePrefilledNumber() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-recent-\(bread)", in: app)
        let field = element("entry-amount", in: app)
        // Two slices were logged last, shown as logged.
        XCTAssertEqual(field.value as? String, "2")

        // A tap in the right-aligned field tends to leave the cursor before
        // the number, which would make "32".
        press(field)
        field.typeText("3")
        XCTAssertTrue(field.wait(for: \.stringValue, toEqual: "3", timeout: 10), "The amount reads \(field.stringValue ?? "nothing"), not 3")
        field.typeText(".5.25")
        XCTAssertTrue(field.wait(for: \.stringValue, toEqual: "3.52", timeout: 10), "The amount reads \(field.stringValue ?? "nothing"), not 3.52")

        press("keyboard-done", in: app)
        let editingEnded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasKeyboardFocus == false"), object: field)
        XCTAssertEqual(XCTWaiter().wait(for: [editingEnded], timeout: 10), .completed, "Done didn't end editing the amount")
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(bread)", in: app)
    }
    #endif

    @MainActor
    func testRecentsLogAgainCopyPasteAndFavourites() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        // 1. Today's empty Lunch: its Add Food picker shows Favourites and
        // Recent, and a recent food opens with its last amount.
        press("empty-meal-add-Lunch", in: app)
        _ = element("entry-favorite-\(yogurt)", in: app)
        _ = element("entry-recent-\(bread)", in: app)
        attachScreenshot(named: "01 Add Food with Favourites and Recent", app: app)
        press("entry-recent-\(bread)", in: app)
        // Two slices were logged last, shown as logged.
        XCTAssertEqual(element("entry-amount", in: app).value as? String, "2")
        attachScreenshot(named: "02 Amount prefilled from last time", app: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(bread)", in: app)

        // 2. Log Meal Again Today on yesterday's breakfast: the Log stays on
        // yesterday and confirms, and Show Today goes to today.
        previousDay(app)
        _ = element("entry-row-Rolled oats", in: app)
        attachScreenshot(named: "03 Yesterday", app: app)
        logMealAgain("Breakfast", app: app)
        _ = element("log-again-confirmation", in: app)
        waitForBannerAnimation()
        attachScreenshot(named: "04 Log Again confirmation", app: app)
        pressConfirmationButton("log-again-show-today", app: app)
        _ = element("entry-row-Rolled oats", in: app)
        _ = element("entry-row-Banana", in: app)
        XCTAssertTrue(waitForCount(0, of: "log-again-confirmation", in: app), "Show Today left the confirmation up")
        attachScreenshot(named: "05 Today after Log Again", app: app)

        // Log Again on one of today's entries adds a second copy to its meal.
        logEntryAgain("Banana", app: app)
        XCTAssertTrue(waitForCount(2, of: "entry-row-Banana", in: app), "second Banana not added")
        // The food's favourite, from its entry's context menu and back.
        entryAction("Banana", item: "Add to Favourites", app: app)
        entryAction("Banana", item: "Remove from Favourites", app: app)
        // Today's meals can't be logged again as a whole.
        XCTAssertFalse(mealMenuHas("Breakfast", item: "Log Meal Again Today", app: app))
        attachScreenshot(named: "06 Today with a second banana", app: app)

        // 3. On yesterday, a copied food pastes from another food's menu
        // into that food's meal, as often as wanted. (First, while
        // Breakfast is at the top of the list on iPhone.)
        previousDay(app)
        // Swiping the confirmation away leaves the Log on yesterday. (Moved here from the dark-mode evidence test. It sits
        // here, after the screenshots of today, because logging Lunch again
        // adds its foods to today.)
        logMealAgain("Lunch", app: app)
        _ = element("log-again-confirmation", in: app)
        dismissConfirmation(app)
        _ = element("entry-row-Rolled oats", in: app)
        entryAction("Banana", item: "Copy", app: app)
        entryAction("Rolled oats", item: "Paste", app: app)
        XCTAssertTrue(waitForCount(2, of: "entry-row-Banana", in: app), "Banana wasn't pasted")
        entryAction("Rolled oats", item: "Paste", app: app)
        XCTAssertTrue(waitForCount(3, of: "entry-row-Banana", in: app), "Banana wasn't pasted again")
        attachScreenshot(named: "07 Banana pasted twice", app: app)

        // Copy yesterday's lunch and paste it into yesterday's empty
        // dinner: lunch keeps its foods. Undo removes the pasted dinner.
        copyMeal("Lunch", entry: peanutButter, app: app)
        pasteIntoEmptyMeal("Dinner", app: app)
        XCTAssertTrue(waitForCount(0, of: "empty-meal-Dinner", in: app), "Dinner is still empty")
        attachScreenshot(named: "08 Lunch pasted into Dinner", app: app)
        #if os(macOS)
        // On iPhone, Lunch may have scrolled out of the list's
        // accessibility tree, so the rows are counted on the Mac.
        XCTAssertTrue(waitForCount(2, of: "entry-row-\(peanutButter)", in: app), "Lunch wasn't pasted into Dinner")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForCount(1, of: "entry-row-\(peanutButter)", in: app), "Undo didn't remove the pasted dinner")
        #endif

        // 4. Favourites in Foods, with the filter and its empty state.
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-favorite-\(yogurt)", in: app)
        toggleFavorite("Apple", app: app)
        _ = element("food-favorite-Apple", in: app)
        pressToolbarButton("foods-favorites-filter", label: "Favourites", in: app)
        XCTAssertTrue(waitForCount(0, of: "food-row-Banana", in: app), "filter still shows non-favourites")
        attachScreenshot(named: "09 Foods filtered to favourites", app: app)
        toggleFavorite("Apple", app: app)
        toggleFavorite(yogurt, app: app)
        _ = element("foods-no-favorites", in: app)
        attachScreenshot(named: "10 No favourites", app: app)
        pressToolbarButton("foods-favorites-filter", label: "Favourites", in: app)
        _ = element("food-row-Banana", in: app)
    }

    /// Cut marks a food; Paste on another day moves it there, and Today's
    /// total follows although the food keeps its logged time from
    /// yesterday.
    @MainActor
    func testCutAndPasteMovesAFoodToAnotherDay() {
        let coffee = "Coffee with 2% milk"
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-seed-today-goal", "2000", "-ui-appearance", "light"])
        // Today is shown first, so its view is live while the Log changes.
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), "2,000 kcal")

        select(section: "log", title: "Log", in: app)
        previousDay(app)
        // Nothing is on the clipboard yet.
        let paste = entryMenuItem(coffee, item: "Paste", app: app)
        XCTAssertTrue(paste.waitToExist(timeout: 10), "Paste missing from the food menu")
        XCTAssertFalse(paste.isEnabled, "Paste is enabled with nothing copied")
        dismissMenu(app)
        entryAction(coffee, item: "Cut", app: app)
        // Cut changes nothing until pasted.
        XCTAssertTrue(waitForCount(1, of: "entry-row-\(coffee)", in: app), "Cut removed the food")

        nextDay(app)
        pasteIntoEmptyMeal("Breakfast", app: app)
        _ = element("entry-row-\(coffee)", in: app)
        previousDay(app)
        _ = element("entry-row-\(peanutButter)", in: app)
        XCTAssertTrue(waitForCount(0, of: "entry-row-\(coffee)", in: app), "The cut food stayed on yesterday")

        // Pasted once, the cut food leaves the clipboard.
        let again = entryMenuItem(peanutButter, item: "Paste", app: app)
        XCTAssertTrue(again.waitToExist(timeout: 10))
        XCTAssertFalse(again.isEnabled, "Cut foods can be pasted twice")
        dismissMenu(app)

        select(section: "today", title: "Today", in: app)
        XCTAssertTrue(element("today-remaining", in: app).wait(for: \.[showing: "1,955 kcal"], toEqual: true, timeout: 10), "Today's total didn't include the moved coffee")
    }

    /// The new screens in dark mode, for the PR's evidence. An evidence
    /// test: it only takes screenshots (dismissing the confirmation is
    /// checked in `testRecentsLogAgainCopyPasteAndFavourites`).
    @MainActor
    func testEvidenceDarkModeScreenshots() {
        let app = launch(appearance: "dark")
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-Rolled oats", in: app)
        logMealAgain("Lunch", app: app)
        _ = element("log-again-confirmation", in: app)
        waitForBannerAnimation()
        attachScreenshot(named: "Dark Log Again confirmation", app: app)
        dismissConfirmation(app)
        _ = element("entry-row-Rolled oats", in: app)
        logMealAgain("Breakfast", app: app)
        pressConfirmationButton("log-again-show-today", app: app)
        press("add-entry", in: app)
        // Peanut butter, not the bread below it: iPad's Add Food sheet is
        // too short to show the bread without scrolling (issue #335).
        _ = element("entry-recent-\(peanutButter)", in: app)
        attachScreenshot(named: "Dark Add Food with Favourites and Recent", app: app)
        press("entry-recent-\(peanutButter)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Dark amount prefilled", app: app)
        saveAndCloseAddFood(in: app)

        select(section: "foods", title: "Foods", in: app)
        _ = element("food-favorite-\(yogurt)", in: app)
        attachScreenshot(named: "Dark Foods with a favourite", app: app)
        pressToolbarButton("foods-favorites-filter", label: "Favourites", in: app)
        toggleFavorite(yogurt, app: app)
        _ = element("foods-no-favorites", in: app)
        attachScreenshot(named: "Dark No favourites", app: app)
    }

    /// Copy, Cut and Paste in the food and meal menus, a dimmed cut food and
    /// (on the Mac) the Edit menu, in light and dark mode, for the PR's
    /// evidence.
    @MainActor
    func testEvidenceClipboardMenus() {
        let coffee = "Coffee with 2% milk"
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-Rolled oats", in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            let name = appearance == "dark" ? "Dark" : "Light"
            entryAction(peanutButter, item: "Copy", app: app)

            _ = entryMenuItem(bread, item: "Paste", app: app).waitToExist(timeout: 10)
            attachFullScreenshot(named: "\(name) food menu with Copy, Cut and Paste")
            dismissMenu(app)

            _ = mealMenuItem("Lunch", item: "Paste", app: app).waitToExist(timeout: 10)
            attachFullScreenshot(named: "\(name) meal menu with Paste")
            dismissMenu(app)

            _ = emptyMealMenuItem("Dinner", item: "Paste", app: app).waitToExist(timeout: 10)
            attachFullScreenshot(named: "\(name) empty meal menu with Paste")
            dismissMenu(app)

            entryAction(coffee, item: "Cut", app: app)
            attachScreenshot(named: "\(name) cut food dimmed", app: app)

            #if os(macOS)
            press("entry-row-Rolled oats", in: app)
            app.menuBars.menuBarItems["Edit"].click()
            _ = app.menuBars.menuItems["Paste into Breakfast"].waitToExist(timeout: 10)
            attachFullScreenshot(named: "\(name) Edit menu")
            app.typeKey(.escape, modifierFlags: [])
            #endif
        }
    }

    #if os(macOS)
    /// The Food menu's shortcuts act on the Log and Foods selection and
    /// undo; ⌘C, ⌘X and ⌘V copy, cut and paste foods in the Log but still
    /// edit text in the Foods search field.
    @MainActor
    func testMacMenuCommandsAndShortcuts() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        app.typeKey("[", modifierFlags: .command)
        press("entry-row-Banana", in: app)

        // The Food menu, with the selection's commands enabled.
        app.menuBars.menuBarItems["Food"].click()
        let logAgainItem = app.menuBars.menuItems["Log Again Today"]
        XCTAssertTrue(logAgainItem.waitToExist(timeout: 10), "Food > Log Again Today missing")
        XCTAssertTrue(logAgainItem.isEnabled)
        XCTAssertTrue(app.menuBars.menuItems["Log Meal Again Today"].isEnabled)
        XCTAssertTrue(app.menuBars.menuItems["Add to Favourites"].exists)
        attachScreen(named: "11 Food menu")
        app.typeKey(.escape, modifierFlags: [])

        // ⇧⌘D logs the selected entry's whole meal again; ⌘Z undoes it.
        app.typeKey("d", modifierFlags: [.command, .shift])
        _ = element("log-again-confirmation", in: app)
        app.typeKey("t", modifierFlags: [.command, .shift])
        _ = element("entry-row-Rolled oats", in: app)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForCount(0, of: "entry-row-Rolled oats", in: app), "Undo didn't remove the re-logged breakfast")

        // ⌘D logs the selected entry again: twice puts two on today.
        app.typeKey("[", modifierFlags: .command)
        press("entry-row-Banana", in: app)
        app.typeKey("d", modifierFlags: .command)
        app.typeKey("d", modifierFlags: .command)
        app.typeKey("t", modifierFlags: [.command, .shift])
        XCTAssertTrue(waitForCount(2, of: "entry-row-Banana", in: app), "⌘D didn't add two bananas to today")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForCount(1, of: "entry-row-Banana", in: app), "Undo didn't remove one banana")

        // ⌘C copies the selected food (not its whole meal); ⌘V pastes it
        // into the selected food's meal.
        app.typeKey("[", modifierFlags: .command)
        press("entry-row-\(peanutButter)", in: app)
        app.typeKey("c", modifierFlags: .command)
        press("entry-row-\(bread)", in: app)
        app.typeKey("v", modifierFlags: .command)
        XCTAssertTrue(waitForCount(2, of: "entry-row-\(peanutButter)", in: app), "⌘V didn't paste the copied food")
        XCTAssertTrue(waitForCount(1, of: "entry-row-\(bread)", in: app), "⌘C copied more than the selected food")
        attachScreenshot(named: "12 Pasted with Command-V", app: app)

        // ⌘X cuts the selected food; ⌘V with a breakfast food selected
        // moves it into Breakfast, once.
        press("entry-row-Coffee with 2% milk", in: app)
        app.typeKey("x", modifierFlags: .command)
        press("entry-row-Rolled oats", in: app)
        app.menuBars.menuBarItems["Edit"].click()
        let pasteItem = app.menuBars.menuItems["Paste into Breakfast"]
        XCTAssertTrue(pasteItem.waitToExist(timeout: 10), "Edit > Paste into Breakfast missing")
        XCTAssertTrue(pasteItem.isEnabled)
        XCTAssertTrue(app.menuBars.menuItems["Cut Food"].isEnabled)
        XCTAssertTrue(app.menuBars.menuItems["Copy Food"].isEnabled)
        attachScreen(named: "13 Edit menu")
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey("v", modifierFlags: .command)
        XCTAssertTrue(waitForCount(1, of: "entry-row-Coffee with 2% milk", in: app), "⌘V copied the cut food")
        XCTAssertFalse(editMenuItemIsEnabled("Paste into Meal", app: app), "The cut food can be pasted again")

        // A copied food that's deleted has nothing to paste; undo restores
        // it with a new identifier, and Paste follows it (issue #52).
        press("entry-row-Banana", in: app)
        app.typeKey("c", modifierFlags: .command)
        element("entry-row-Banana", in: app).rightClick()
        press(visibleMenuItem("Delete", in: app))
        XCTAssertTrue(waitForCount(0, of: "entry-row-Banana", in: app), "Delete didn't delete the banana")
        press("entry-row-\(bread)", in: app)
        XCTAssertFalse(editMenuItemIsEnabled("Paste into Meal", app: app), "Paste is enabled after the copied food was deleted")
        app.typeKey("z", modifierFlags: .command)
        _ = element("entry-row-Banana", in: app)
        XCTAssertTrue(editMenuItemIsEnabled("Paste into Lunch", app: app), "Paste didn't follow the copied food undo restored")

        // With nothing selected (a day change clears the selection), Copy,
        // Cut and Paste are disabled.
        press("entry-row-\(peanutButter)", in: app)
        app.typeKey("c", modifierFlags: .command)
        app.typeKey("]", modifierFlags: .command)
        app.typeKey("[", modifierFlags: .command)
        _ = element("entry-row-\(peanutButter)", in: app)
        XCTAssertFalse(editMenuItemIsEnabled("Paste into Meal", app: app), "⌘V is enabled with nothing selected")
        XCTAssertFalse(editMenuItemIsEnabled("Copy Food", app: app), "⌘C is enabled with nothing selected")

        // ⌥⌘L favourites the selected entry's food, and undoes.
        press("entry-row-\(peanutButter)", in: app)
        app.typeKey("l", modifierFlags: [.command, .option])
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-favorite-\(peanutButter)", in: app)
        press("food-row-\(peanutButter)", in: app)
        app.typeKey("l", modifierFlags: [.command, .option])
        XCTAssertTrue(waitForCount(0, of: "food-favorite-\(peanutButter)", in: app), "⌥⌘L didn't unfavourite in Foods")
        app.typeKey("z", modifierFlags: .command)
        _ = element("food-favorite-\(peanutButter)", in: app)

        // Text cut, copy and paste in the search field still work.
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitToExist(timeout: 10))
        search.click()
        search.typeText("oats")
        app.typeKey("a", modifierFlags: .command)
        app.typeKey("c", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(search.value as? String, "oats")
        app.typeKey("a", modifierFlags: .command)
        app.typeKey("x", modifierFlags: .command)
        XCTAssertTrue(search.wait(for: \.stringValue, toEqual: "", timeout: 10), "⌘X didn't cut the search text")
        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(search.value as? String, "oats")

        // Deleting a copied meal disables Paste even though the selection
        // (in another meal) doesn't change.
        select(section: "log", title: "Log", in: app)
        app.typeKey("t", modifierFlags: [.command, .shift])
        app.typeKey("[", modifierFlags: .command)
        copyMeal("Breakfast", entry: "Rolled oats", app: app)
        press("entry-row-\(bread)", in: app)
        XCTAssertTrue(editMenuItemIsEnabled("Paste into Lunch", app: app), "Copy Meal left nothing to paste")
        press(mealMenuItem("Breakfast", item: "Delete Meal…", app: app))
        press(app.buttons["Delete Meal"].firstMatch)
        XCTAssertTrue(waitForCount(0, of: "entry-row-Rolled oats", in: app), "Breakfast wasn't deleted")
        XCTAssertFalse(editMenuItemIsEnabled("Paste into Meal", app: app), "Paste stayed enabled after the copied meal was deleted")
        XCTAssertTrue(editMenuItemIsEnabled("Copy Food", app: app), "Deleting the meal cleared the bread's selection")

        // Delete Meal is undoable, and undo brings the meal and its foods
        // back (issue #256).
        XCTAssertTrue(undoIsEnabled(app: app), "Delete Meal isn't undoable")
        app.typeKey("z", modifierFlags: .command)
        _ = element("entry-row-Rolled oats", in: app)
        XCTAssertTrue(undoIsEnabled(app: app), "Undo of Delete Meal left nothing earlier to undo")
    }

    /// Whether Edit > Undo is enabled; closes the menu again. XCUITest
    /// reads the item as plain "Undo" whatever the action's name (even for
    /// typing), so the name ("Undo Delete Meal") can't be checked here.
    @MainActor
    private func undoIsEnabled(app: XCUIApplication) -> Bool {
        app.menuBars.menuBarItems["Edit"].click()
        let item = app.menuBars.menuItems["undo:"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Edit > Undo missing")
        let enabled = item.isEnabled
        app.typeKey(.escape, modifierFlags: [])
        return enabled
    }

    /// Whether the Edit menu's item titled `title` is enabled; closes the
    /// menu again.
    @MainActor
    private func editMenuItemIsEnabled(_ title: String, app: XCUIApplication) -> Bool {
        app.menuBars.menuBarItems["Edit"].click()
        let item = app.menuBars.menuItems[title]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Edit > \(title) missing")
        let enabled = item.isEnabled
        app.typeKey(.escape, modifierFlags: [])
        return enabled
    }
    #endif

    // MARK: Helpers

    @MainActor
    private func previousDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        let previous = app.buttons["Previous Day"].firstMatch
        XCTAssertTrue(previous.waitToExist(timeout: 10), "No Previous Day button")
        assertMinimumHitTarget(previous)
        press(previous)
        #endif
    }

    /// Opens a meal's header menu and returns the item with `title`.
    @MainActor
    private func mealMenuItem(_ meal: String, item title: String, app: XCUIApplication) -> XCUIElement {
        #if os(iOS)
        // Pasted foods can push the meal below the fold on iPhone.
        scroll(to: app.descendants(matching: .any).matching(identifier: "meal-actions-\(meal)").firstMatch, in: app)
        #endif
        press("meal-actions-\(meal)", in: app)
        #if os(macOS)
        return visibleMenuItem(title, in: app)
        #else
        return app.buttons[title].firstMatch
        #endif
    }

    @MainActor
    private func dismissMenu(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        #endif
    }

    @MainActor
    private func logMealAgain(_ meal: String, app: XCUIApplication) {
        let item = mealMenuItem(meal, item: "Log Meal Again Today", app: app)
        XCTAssertTrue(item.waitToExist(timeout: 10), "Log Meal Again Today missing for \(meal)")
        press(item)
    }

    /// Presses Show Today or Dismiss on the Log Again confirmation once it
    /// has finished sliding in. Pressed as soon as it exists, the click
    /// can land below the button on macOS, where the button was mid-slide,
    /// and the confirmation stays up.
    @MainActor
    private func pressConfirmationButton(_ identifier: String, app: XCUIApplication) {
        let button = element(identifier, in: app)
        waitUntilSettled(button)
        press(button)
    }

    /// Closes Log Again's confirmation, staying on yesterday: a swipe down
    /// on iOS. The Mac has no swipe and UI tests no timer, so there it's
    /// Show Today and back.
    @MainActor
    private func dismissConfirmation(_ app: XCUIApplication) {
        #if os(iOS)
        let confirmation = element("log-again-confirmation", in: app)
        waitUntilSettled(confirmation)
        confirmation.swipeDown()
        #else
        pressConfirmationButton("log-again-show-today", app: app)
        #endif
        XCTAssertTrue(waitForCount(0, of: "log-again-confirmation", in: app), "The confirmation stayed up")
        #if os(macOS)
        previousDay(app)
        #endif
    }

    @MainActor
    private func mealMenuHas(_ meal: String, item title: String, app: XCUIApplication) -> Bool {
        let copy = mealMenuItem(meal, item: "Copy Meal", app: app)
        XCTAssertTrue(copy.waitToExist(timeout: 10), "\(meal) menu didn't open")
        #if os(macOS)
        let exists = visibleMenuItem(title, in: app, timeout: 0).exists
        #else
        let exists = app.buttons[title].exists
        #endif
        dismissMenu(app)
        return exists
    }

    @MainActor
    private func copyMeal(_ meal: String, entry: String, app: XCUIApplication) {
        _ = element("entry-row-\(entry)", in: app)
        let item = mealMenuItem(meal, item: "Copy Meal", app: app)
        XCTAssertTrue(item.waitToExist(timeout: 10), "Copy Meal missing for \(meal)")
        press(item)
    }

    /// Paste in an empty meal's header menu.
    @MainActor
    private func pasteIntoEmptyMeal(_ meal: String, app: XCUIApplication) {
        let item = emptyMealMenuItem(meal, item: "Paste", app: app)
        XCTAssertTrue(item.waitToExist(timeout: 10), "Paste missing for the empty \(meal)")
        XCTAssertTrue(item.isEnabled, "Paste is disabled for the empty \(meal)")
        press(item)
    }

    /// Opens an empty meal's header menu and returns the item with
    /// `title`. On iPhone the meal can be below the fold.
    @MainActor
    private func emptyMealMenuItem(_ meal: String, item title: String, app: XCUIApplication) -> XCUIElement {
        let button = app.descendants(matching: .any).matching(identifier: "empty-meal-actions-\(meal)").firstMatch
        #if os(iOS)
        scroll(to: button, in: app)
        #endif
        press(button)
        #if os(macOS)
        return visibleMenuItem(title, in: app)
        #else
        return app.buttons[title].firstMatch
        #endif
    }

    /// Opens a logged food's context menu and returns the item with
    /// `title`. On iPhone the food can be above the fold.
    @MainActor
    private func entryMenuItem(_ name: String, item title: String, app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any).matching(identifier: "entry-row-\(name)").firstMatch
        #if os(iOS)
        if !(row.exists && row.isHittable) {
            scroll(to: row, in: app, direction: .up)
        }
        #endif
        XCTAssertTrue(row.waitToExist(timeout: 10), "\(name) not found")
        openContextMenu(of: row)
        #if os(macOS)
        return visibleMenuItem(title, in: app)
        #else
        return app.buttons[title].firstMatch
        #endif
    }

    /// Presses an item in a logged food's context menu.
    @MainActor
    private func entryAction(_ name: String, item title: String, app: XCUIApplication) {
        let item = entryMenuItem(name, item: title, app: app)
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(title) missing for \(name)")
        XCTAssertTrue(item.isEnabled, "\(title) is disabled for \(name)")
        press(item)
    }

    @MainActor
    private func nextDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("]", modifierFlags: .command)
        #else
        let next = app.buttons["Next Day"].firstMatch
        XCTAssertTrue(next.waitToExist(timeout: 10), "No Next Day button")
        assertMinimumHitTarget(next)
        press(next)
        #endif
    }

    /// Log Again Today from an entry's context menu.
    @MainActor
    private func logEntryAgain(_ name: String, app: XCUIApplication) {
        let row = element("entry-row-\(name)", in: app)
        #if os(macOS)
        row.rightClick()
        let item = visibleMenuItem("Log Again Today", in: app)
        #else
        row.press(forDuration: 1)
        let item = app.buttons["Log Again Today"].firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "Log Again Today missing")
        press(item)
    }

    /// Add to or Remove from Favourites from a Foods row's context menu.
    @MainActor
    private func toggleFavorite(_ name: String, app: XCUIApplication) {
        let row = element("food-row-\(name)", in: app)
        let titles = ["Add to Favourites", "Remove from Favourites"]
        #if os(macOS)
        row.rightClick()
        let item = visibleMenuItem(titles, in: app)
        #else
        row.press(forDuration: 1)
        let item = app.buttons.matching(NSPredicate(format: "label IN %@", titles)).firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "favourite item missing for \(name)")
        press(item)
    }

    /// Waits until exactly `count` elements have `identifier`.
    @MainActor
    private func waitForCount(_ count: Int, of identifier: String, in app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        let query = app.descendants(matching: .any).matching(identifier: identifier)
        let deadline = Date.now.addingTimeInterval(timeout)
        while Date.now < deadline {
            if query.count == count { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        }
        return query.count == count
    }

    #if os(macOS)
    /// The open menu's item titled `title`. The Food and Edit menus have
    /// items with the same titles, so a plain query can find a closed
    /// menu-bar item instead.
    @MainActor
    private func visibleMenuItem(_ titles: [String], in app: XCUIApplication, timeout: TimeInterval = 10) -> XCUIElement {
        let query = app.menuItems.matching(NSPredicate(format: "title IN %@", titles))
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if let item = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return item }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        // Not shown: return an element that doesn't exist.
        return app.menuItems["\(titles.joined()) (not shown)"]
    }

    @MainActor
    private func visibleMenuItem(_ title: String, in app: XCUIApplication, timeout: TimeInterval = 10) -> XCUIElement {
        visibleMenuItem([title], in: app, timeout: timeout)
    }

    /// A whole-screen screenshot, so an open menu is included.
    @MainActor
    private func attachScreen(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    #endif
}
