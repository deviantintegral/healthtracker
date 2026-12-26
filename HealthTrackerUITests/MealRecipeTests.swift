import XCTest

/// Save as Recipe… on a logged meal, with quick logging's sample data
/// (`-seed-quick-logging`: yesterday's lunch of bread, peanut butter and
/// coffee), a dinner whose granola was deleted after logging
/// (`-seed-deleted-food-meal`), and the stubbed scanner, whose name
/// suggester answers "Peanut Butter Toast Plate" after
/// `-stub-recipe-name-delay` seconds.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from these screenshots in order.
final class MealRecipeTests: XCTestCase {
    private let bread = "Whole wheat bread"
    private let peanutButter = "Natural peanut butter"
    private let coffee = "Coffee with 2% milk"
    private let suggested = "Peanut Butter Toast Plate"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    /// - Parameter intelligenceOff: the stub reports Apple Intelligence as
    ///   turned off, so no name is ever suggested.
    private func launch(appearance: String = "light", nameDelay: Int = 0, intelligenceOff: Bool = false) -> XCUIApplication {
        var arguments = [
            "-seed-quick-logging", "YES", "-seed-deleted-food-meal", "YES", "-stub-label-scanner", "YES",
            "-stub-recipe-name-delay", "\(nameDelay)", "-ui-appearance", appearance,
        ]
        if intelligenceOff { arguments += ["-stub-apple-intelligence-off", "YES"] }
        return launchApp(arguments: arguments)
    }

    /// The whole meal becomes a recipe: its foods in logged order, one
    /// serving, and the suggested name in place of the default. Saving adds
    /// it to Foods and leaves the meal as it was; on the Mac, ⌘Z removes it.
    @MainActor
    func testSaveMealAsRecipeWithSuggestedName() {
        let app = launch()
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-\(bread)", in: app)
        attachScreenshot(named: "Meal Recipe 01 Yesterday's lunch", app: app)

        saveAsRecipe("Lunch", app: app, screenshot: "Meal Recipe 02 Meal menu with Save as Recipe")
        let name = element("recipe-name", in: app)
        XCTAssertTrue(name.wait(for: \.[showing: suggested], toEqual: true, timeout: 15), "the suggested name didn't replace the default")
        XCTAssertEqual(element("recipe-servings", in: app).value as? String, "1")
        for food in [bread, peanutButter, coffee] {
            _ = scrolled(to: "recipe-ingredient-\(food)", in: app)
        }
        attachScreenshot(named: "Meal Recipe 03 Editor pre-filled from the meal", app: app)

        press("recipe-save", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "recipe-save").firstMatch.waitToDisappear(timeout: 30),
            "the editor didn't close"
        )
        // The meal is unchanged.
        for food in [bread, peanutButter, coffee] {
            _ = element("entry-row-\(food)", in: app)
        }
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(displayedText("food-row-\(suggested)", in: app).contains("Recipe · "))
        attachScreenshot(named: "Meal Recipe 04 The recipe in Foods", app: app)
        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "food-row-\(suggested)").firstMatch.waitToDisappear(timeout: 10),
            "Undo didn't remove the recipe"
        )
        #endif
    }

    /// Without Apple Intelligence the default name (the meal's type and
    /// date) stays, with no message. A food deleted since logging stays as
    /// "(deleted)" and doesn't block Save. Cancel saves nothing.
    @MainActor
    func testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel() {
        let app = launch(intelligenceOff: true)
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = logRow("entry-row-Homemade granola", in: app)

        saveAsRecipe("Dinner", app: app)
        let name = element("recipe-name", in: app)
        XCTAssertTrue((name.value as? String ?? "").hasPrefix("Dinner, "), "default name was \(String(describing: name.value))")
        XCTAssertFalse(name.wait(for: \.[showing: suggested], toEqual: true, timeout: 3), "a name was suggested without Apple Intelligence")

        let granola = scrolled(to: "recipe-ingredient-Homemade granola", in: app)
        XCTAssertTrue(granola.label.contains("Homemade granola (deleted)") || displayedText("recipe-ingredient-Homemade granola", in: app).contains("(deleted)"))
        _ = scrolled(to: "recipe-ingredient-Blueberries", in: app)
        XCTAssertTrue(element("recipe-save", in: app).isEnabled, "a deleted food blocked Save")
        attachScreenshot(named: "Meal Recipe 05 Default name and a deleted food", app: app)

        cancelSheet(app)
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-Blueberries", in: app)
        let saved = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "food-row-Dinner, "))
        XCTAssertEqual(saved.count, 0, "Cancel saved a recipe")
    }

    /// A typed name is kept. Whether the stub's suggestion (after 4
    /// seconds, under the 5-second timeout) arrives before the typing (then
    /// it is selected and typing replaces it) or after (then it is
    /// dropped), the typed name stays; HealthCore's tests cover the rule.
    @MainActor
    func testTypedNameIsKept() {
        let app = launch(nameDelay: 4)
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = logRow("entry-row-Homemade granola", in: app)

        saveAsRecipe("Dinner", app: app)
        let name = element("recipe-name", in: app)
        // The name is focused and selected, so typing replaces it.
        #if os(iOS)
        XCTAssertTrue(app.keyboards.firstMatch.waitToExist(timeout: 10), "the name field didn't take focus")
        #endif
        name.typeText("Granola bowl")
        XCTAssertTrue(name.wait(for: \.[showing: "Granola bowl"], toEqual: true, timeout: 10))
        XCTAssertFalse(name.wait(for: \.[showing: suggested], toEqual: true, timeout: 8), "the suggestion overwrote the typed name")
        XCTAssertEqual(name.value as? String, "Granola bowl")
        cancelSheet(app)
    }

    #if os(macOS)
    /// Selected foods of one meal: ⌥⇧⌘R uses only those. A selection in
    /// two meals disables the Food menu item and the context menu item.
    @MainActor
    func testMacSelectedFoodsAndShortcut() {
        let app = launch()
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        press("entry-row-\(bread)", in: app)
        commandClick(element("entry-row-\(peanutButter)", in: app))

        app.typeKey("r", modifierFlags: [.command, .option, .shift])
        _ = element("recipe-ingredient-\(bread)", in: app)
        _ = element("recipe-ingredient-\(peanutButter)", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "recipe-ingredient-\(coffee)").firstMatch.exists, "an unselected food was added")
        cancelSheet(app)

        // Foods from breakfast and lunch.
        press("entry-row-Banana", in: app)
        commandClick(element("entry-row-\(bread)", in: app))
        app.menuBars.menuBarItems["Food"].click()
        let item = app.menuBars.menuItems["Save Meal as Recipe…"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Food > Save Meal as Recipe… missing")
        XCTAssertFalse(item.isEnabled, "Save Meal as Recipe… is enabled for two meals")
        app.typeKey(.escape, modifierFlags: [])
        openContextMenu(of: element("entry-row-\(bread)", in: app))
        let contextItem = visibleMenuItem("Save as Recipe…", in: app)
        XCTAssertTrue(contextItem.exists, "Save as Recipe… missing from the context menu")
        XCTAssertFalse(contextItem.isEnabled, "Save as Recipe… is enabled for two meals")
        app.typeKey(.escape, modifierFlags: [])
    }
    #endif

    /// Screenshots of the menus and the pre-filled editor, light and dark.
    @MainActor
    func testEvidenceMenusAndEditor() {
        let app = launch()
        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-\(bread)", in: app)
        #if os(macOS)
        press("entry-row-\(bread)", in: app)
        commandClick(element("entry-row-\(peanutButter)", in: app))
        openContextMenu(of: element("entry-row-\(peanutButter)", in: app))
        _ = visibleMenuItem("Save as Recipe…", in: app)
        attachFullScreenshot(named: "Meal Recipe Selection context menu")
        app.typeKey(.escape, modifierFlags: [])
        app.menuBars.menuBarItems["Food"].click()
        _ = app.menuBars.menuItems["Save Meal as Recipe…"].waitToExist(timeout: 10)
        attachFullScreenshot(named: "Meal Recipe Food menu")
        app.typeKey(.escape, modifierFlags: [])
        #endif
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            saveAsRecipe("Lunch", app: app, screenshot: "Meal Recipe \(appearance) meal menu")
            XCTAssertTrue(element("recipe-name", in: app).wait(for: \.[showing: suggested], toEqual: true, timeout: 15))
            attachScreenshot(named: "Meal Recipe \(appearance) editor", app: app)
            _ = scrolled(to: "recipe-energy-per-serving", in: app)
            attachScreenshot(named: "Meal Recipe \(appearance) editor nutrition", app: app)
            cancelSheet(app)
        }
    }

    // MARK: Helpers

    /// Moves the Log from today to yesterday, and checks that it did.
    ///
    /// On the iPhone simulator the tap is sometimes lost straight after the
    /// tab switch (about 1 run in 10 on the Mac VMs). So when the Log still
    /// shows today after 5 seconds, the button is tapped once more. If that
    /// does nothing either, the button is broken and the test fails.
    @MainActor
    private func previousDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        let previous = app.buttons["Previous Day"].firstMatch
        press(previous)
        if !showsYesterday(app) {
            print("previousDay: the first tap was lost; tapping again")
            press(previous)
        }
        #endif
        XCTAssertTrue(showsYesterday(app), "The Log shows \(element("log-day-label", in: app).label), not yesterday")
    }

    /// Whether the Log's day bar says Yesterday within 5 seconds.
    @MainActor
    private func showsYesterday(_ app: XCUIApplication) -> Bool {
        let label = element("log-day-label", in: app)
        let deadline = Date.now.addingTimeInterval(5)
        repeat {
            if label.label.hasPrefix("Yesterday,") { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }

    /// Save as Recipe… from a meal's three-dot menu, with a screenshot of
    /// the open menu.
    @MainActor
    private func saveAsRecipe(_ meal: String, app: XCUIApplication, screenshot: String? = nil) {
        press("meal-actions-\(meal)", in: app)
        #if os(macOS)
        let item = visibleMenuItem("Save as Recipe…", in: app)
        #else
        let item = app.buttons["Save as Recipe…"].firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "Save as Recipe… missing for \(meal)")
        if let screenshot {
            // Not mid-animation: iOS draws a menu opening as a blur.
            waitUntilSettled(item)
            attachFullScreenshot(named: screenshot)
        }
        press(item)
        _ = element("recipe-name", in: app)
    }

    /// Cancel, then Discard Changes: an editor started from a meal holds
    /// its foods, so Cancel asks first.
    @MainActor
    private func cancelSheet(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        discardChanges(app)
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "the sheet didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        discardChanges(app)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "recipe-save").firstMatch.waitToDisappear(timeout: 10), "the sheet didn't close")
        #endif
    }

    /// Answers Cancel's "Discard …?" question (plan 72) with Discard
    /// Changes.
    @MainActor
    private func discardChanges(_ app: XCUIApplication) {
        let discard = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "discard-changes", "Discard Changes")).firstMatch
        XCTAssertTrue(discard.waitToExist(timeout: 10), "Cancel didn't ask before discarding")
        press(discard)
    }

    /// A Log row, scrolled to on iOS: meals are listed by time, so
    /// yesterday's Dinner can start below the iPhone's screen.
    @MainActor
    private func logRow(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        #if os(iOS)
        _ = scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: app)
        #endif
        return element(identifier, in: app)
    }

    /// The element, after scrolling the editor's form on iOS until it's
    /// below the sheet's navigation bar (as `RecipeTests` does: the form
    /// loads rows lazily). macOS scrolls in `press` (`reveal`).
    @MainActor
    private func scrolled(to identifier: String, in app: XCUIApplication) -> XCUIElement {
        #if os(iOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        let save = element("recipe-save", in: app)
        let barBottom = save.frame.maxY + 16
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let lower = origin.withOffset(CGVector(dx: save.frame.minX - 150, dy: save.frame.maxY + 360))
        let upper = origin.withOffset(CGVector(dx: save.frame.minX - 150, dy: save.frame.maxY + 80))
        for _ in 0..<8 {
            if target.exists && target.isHittable && target.frame.minY >= barBottom { break }
            let up = target.exists && target.frame.minY < barBottom
            if up {
                upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.2)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .slow, thenHoldForDuration: 0.2)
            }
        }
        waitUntilSettled(target)
        #endif
        return element(identifier, in: app)
    }

    #if os(macOS)
    /// Adds a row to the Log's selection.
    @MainActor
    private func commandClick(_ element: XCUIElement) {
        XCUIElement.perform(withKeyModifiers: .command) { element.click() }
    }

    /// The open menu's item titled `title`. The Food menu has items with
    /// similar titles, so a plain query can find a closed menu-bar item.
    @MainActor
    private func visibleMenuItem(_ title: String, in app: XCUIApplication, timeout: TimeInterval = 10) -> XCUIElement {
        let query = app.menuItems.matching(NSPredicate(format: "title == %@", title))
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if let item = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return item }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return app.menuItems["\(title) (not shown)"]
    }
    #endif
}
