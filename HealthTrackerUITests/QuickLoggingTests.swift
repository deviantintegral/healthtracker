import XCTest

/// Quick logging with seeded sample data (`-seed-quick-logging`): everyday
/// foods, yesterday's breakfast and lunch, and Greek yogurt as a favourite.
/// Covers the Add Food picker's Favourites and Recent sections with a
/// prefilled amount, Log Again, Copy and Paste of a meal, and favourites in
/// Foods. On macOS it drives the menu bar and keyboard shortcuts.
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

    @MainActor
    func testRecentsLogAgainCopyPasteAndFavourites() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        // 1. A new meal's Add Food picker shows Favourites and Recent, and a
        // recent food opens with its last amount.
        openNewMeal(app)
        press("meal-save", in: app)
        press("add-entry", in: app)
        _ = element("entry-favorite-\(yogurt)", in: app)
        _ = element("entry-recent-\(bread)", in: app)
        attachScreenshot(named: "01 Add Food with Favourites and Recent", app: app)
        press("entry-recent-\(bread)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).value as? String, "2")
        attachScreenshot(named: "02 Amount prefilled from last time", app: app)
        press("entry-save", in: app)
        _ = element("entry-row-\(bread)", in: app)

        // 2. Log Meal Again Today on yesterday's breakfast: the Log stays on
        // yesterday and confirms, and Show Today goes to today.
        previousDay(app)
        _ = element("entry-row-Rolled oats", in: app)
        attachScreenshot(named: "03 Yesterday", app: app)
        logMealAgain("Breakfast", app: app)
        _ = element("log-again-confirmation", in: app)
        attachScreenshot(named: "04 Log Again confirmation", app: app)
        press("log-again-show-today", in: app)
        _ = element("entry-row-Rolled oats", in: app)
        _ = element("entry-row-Banana", in: app)
        XCTAssertTrue(waitForCount(0, of: "log-again-confirmation", in: app), "Show Today left the confirmation up")
        attachScreenshot(named: "05 Today after Log Again", app: app)

        // Log Again on one of today's entries adds a second copy to its meal.
        logEntryAgain("Banana", app: app)
        XCTAssertTrue(waitForCount(2, of: "entry-row-Banana", in: app), "second Banana not added")
        // Today's meals can't be logged again as a whole.
        XCTAssertFalse(mealMenuHas("Breakfast", item: "Log Meal Again Today", app: app))
        attachScreenshot(named: "06 Today with a second banana", app: app)

        // 3. Copy yesterday's lunch and paste it two days ago; undo removes it.
        previousDay(app)
        copyMeal("Lunch", entry: peanutButter, app: app)
        previousDay(app)
        XCTAssertFalse(app.descendants(matching: .any)["entry-row-\(peanutButter)"].exists)
        pasteMeal(app)
        _ = element("entry-row-\(peanutButter)", in: app)
        attachScreenshot(named: "07 Lunch pasted onto an earlier day", app: app)
        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForCount(0, of: "entry-row-\(peanutButter)", in: app), "Undo didn't remove the pasted meal")
        #endif

        // 4. Favourites in Foods, with the filter and its empty state.
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-favorite-\(yogurt)", in: app)
        toggleFavorite("Apple", app: app)
        _ = element("food-favorite-Apple", in: app)
        press("foods-favorites-filter", in: app)
        XCTAssertTrue(waitForCount(0, of: "food-row-Banana", in: app), "filter still shows non-favourites")
        attachScreenshot(named: "08 Foods filtered to favourites", app: app)
        toggleFavorite("Apple", app: app)
        toggleFavorite(yogurt, app: app)
        _ = element("foods-no-favorites", in: app)
        attachScreenshot(named: "09 No favourites", app: app)
        press("foods-favorites-filter", in: app)
        _ = element("food-row-Banana", in: app)
    }

    /// The new screens in dark mode, for the PR's evidence.
    @MainActor
    func testDarkModeScreenshots() {
        let app = launch(appearance: "dark")
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-Rolled oats", in: app)
        logMealAgain("Lunch", app: app)
        _ = element("log-again-confirmation", in: app)
        attachScreenshot(named: "Dark Log Again confirmation", app: app)
        // The confirmation has no timer: Dismiss closes it and the Log
        // stays on yesterday.
        press("log-again-dismiss", in: app)
        XCTAssertTrue(waitForCount(0, of: "log-again-confirmation", in: app), "Dismiss left the confirmation up")
        _ = element("entry-row-Rolled oats", in: app)
        logMealAgain("Breakfast", app: app)
        press("log-again-show-today", in: app)
        press("add-entry", in: app)
        _ = element("entry-recent-\(bread)", in: app)
        attachScreenshot(named: "Dark Add Food with Favourites and Recent", app: app)
        press("entry-recent-\(peanutButter)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Dark amount prefilled", app: app)
        press("entry-save", in: app)

        select(section: "foods", title: "Foods", in: app)
        _ = element("food-favorite-\(yogurt)", in: app)
        attachScreenshot(named: "Dark Foods with a favourite", app: app)
        press("foods-favorites-filter", in: app)
        toggleFavorite(yogurt, app: app)
        _ = element("foods-no-favorites", in: app)
        attachScreenshot(named: "Dark No favourites", app: app)
    }

    #if os(macOS)
    /// The Food menu's shortcuts act on the Log and Foods selection and
    /// undo; ⌘C and ⌘V copy a meal in the Log but still copy and paste
    /// text in the Foods search field.
    @MainActor
    func testMacMenuCommandsAndShortcuts() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        app.typeKey("[", modifierFlags: .command)
        press("entry-row-Banana", in: app)

        // The Food menu, with the selection's commands enabled.
        app.menuBars.menuBarItems["Food"].click()
        let logAgainItem = app.menuBars.menuItems["Log Again Today"]
        XCTAssertTrue(logAgainItem.waitForExistence(timeout: 10), "Food > Log Again Today missing")
        XCTAssertTrue(logAgainItem.isEnabled)
        XCTAssertTrue(app.menuBars.menuItems["Log Meal Again Today"].isEnabled)
        XCTAssertTrue(app.menuBars.menuItems["Add to Favourites"].exists)
        attachScreen(named: "10 Food menu")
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

        // ⌘C copies the selected entry's meal; ⌘V pastes it onto the day
        // shown.
        app.typeKey("[", modifierFlags: .command)
        press("entry-row-\(peanutButter)", in: app)
        app.typeKey("c", modifierFlags: .command)
        XCTAssertTrue(element("log-paste-meal", in: app).isEnabled, "⌘C didn't copy the meal")
        app.typeKey("[", modifierFlags: .command)
        app.typeKey("v", modifierFlags: .command)
        _ = element("entry-row-\(peanutButter)", in: app)
        attachScreenshot(named: "11 Pasted with Command-V", app: app)

        // ⇧⌘L favourites the selected entry's food, and undoes.
        press("entry-row-\(peanutButter)", in: app)
        app.typeKey("l", modifierFlags: [.command, .shift])
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-favorite-\(peanutButter)", in: app)
        press("food-row-\(peanutButter)", in: app)
        app.typeKey("l", modifierFlags: [.command, .shift])
        XCTAssertTrue(waitForCount(0, of: "food-favorite-\(peanutButter)", in: app), "⇧⌘L didn't unfavourite in Foods")
        app.typeKey("z", modifierFlags: .command)
        _ = element("food-favorite-\(peanutButter)", in: app)

        // Text copy and paste in the search field still work.
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.click()
        search.typeText("oats")
        app.typeKey("a", modifierFlags: .command)
        app.typeKey("c", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        app.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(search.value as? String, "oats")
    }
    #endif

    // MARK: Helpers

    /// File > New Meal on macOS (the toolbar button sometimes doesn't
    /// present its sheet there, issue #34); the toolbar on iOS.
    @MainActor
    private func openNewMeal(_ app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["New Meal"]
        XCTAssertTrue(item.waitForExistence(timeout: 10), "File > New Meal missing")
        item.click()
        #else
        press("add-meal", in: app)
        #endif
    }

    @MainActor
    private func previousDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        press(app.buttons["Previous Day"].firstMatch)
        #endif
    }

    /// Opens a meal's header menu and returns the item with `title`.
    @MainActor
    private func mealMenuItem(_ meal: String, item title: String, app: XCUIApplication) -> XCUIElement {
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
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Log Meal Again Today missing for \(meal)")
        press(item)
    }

    @MainActor
    private func mealMenuHas(_ meal: String, item title: String, app: XCUIApplication) -> Bool {
        let copy = mealMenuItem(meal, item: "Copy Meal", app: app)
        XCTAssertTrue(copy.waitForExistence(timeout: 10), "\(meal) menu didn't open")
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
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Copy Meal missing for \(meal)")
        press(item)
    }

    @MainActor
    private func pasteMeal(_ app: XCUIApplication) {
        let paste = element("log-paste-meal", in: app)
        XCTAssertTrue(paste.isEnabled, "Paste Meal is disabled")
        press(paste)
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
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Log Again Today missing")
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
        XCTAssertTrue(item.waitForExistence(timeout: 10), "favourite item missing for \(name)")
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
