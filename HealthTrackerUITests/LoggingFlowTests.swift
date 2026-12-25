import XCTest

/// The core flow: set a goal, create a food, log it, check remaining
/// calories, log a weight, then switch to kJ and lb.
final class LoggingFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// One launch: the core flow, then (on the Mac) File > New. The File
    /// menu stage comes last, so every screenshot of the flow is taken
    /// before it.
    @MainActor
    func testLogFoodAndSeeRemainingCaloriesInBothUnits() {
        // The stub camera: the real one asks for access when Scan Food
        // opens, and that alert covers its Cancel button.
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])
        XCTContext.runActivity(named: "testLogFoodAndSeeRemainingCaloriesInBothUnits") { _ in
            logFoodAndSeeRemainingCaloriesInBothUnits(in: app)
        }
        #if os(macOS)
        XCTContext.runActivity(named: "testFileMenuOpensNewItemForms") { _ in
            fileMenuOpensNewItemForms(in: app)
        }
        XCTContext.runActivity(named: "testOpenFormStaysWhenMenuCommandsAreUsed") { _ in
            openFormStaysWhenMenuCommandsAreUsed(in: app)
        }
        #endif
    }

    @MainActor
    private func logFoodAndSeeRemainingCaloriesInBothUnits(in app: XCUIApplication) {
        // Goal: 2000 kcal (en_CA defaults to kcal and kg), saved when
        // Settings closes.
        openSettings("myGoals", in: app)
        type("2000", into: "goal-value", in: app)
        // On iOS the last keystroke can still be on its way when typeText
        // returns; closing Settings before it lands would save "200".
        let goal = element("goal-value", in: app)
        XCTAssertTrue(goal.wait(for: \.stringValue, toEqual: "2000", timeout: 10), "The goal field doesn't show 2000")
        attachScreenshot(named: "Settings", app: app)
        closeSettings(in: app)

        // Food: 150 kcal per serving. With no foods yet, the list offers
        // Scan Food and New Food.
        select(section: "foods", title: "Foods", in: app)
        waitUntilSettled(element("foods-empty-scan-food", in: app))
        attachScreenshot(named: "Logging flow 00 No Foods", app: app)
        press("foods-empty-scan-food", in: app)
        press("capture-cancel", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "capture-cancel").firstMatch.waitToDisappear(timeout: 30),
            "Cancel didn't close Scan Food"
        )
        press("foods-empty-new-food", in: app)
        #if os(macOS)
        type("Test Oats", into: "food-name", in: app)
        #else
        // Done closes the keyboard, then the form scrolls to Energy: the
        // form loads its rows lazily, and Energy is below the first screen.
        type("Test Oats", into: "food-name", in: app)
        press("keyboard-done", in: app)
        scroll(
            to: app.descendants(matching: .any).matching(identifier: "food-energy").firstMatch,
            in: app.collectionViews.matching(identifier: "food-form").firstMatch
        )
        #endif
        type("150", into: "food-energy", in: app)
        press("food-save", in: app)
        _ = element("food-row-Test Oats", in: app)
        attachScreenshot(named: "Foods", app: app)

        // Log one serving into today's empty Lunch, which saves the meal
        // with it.
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-food-Test Oats", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-Test Oats", in: app)
        let header = displayedText("meal-header", in: app)
        XCTAssertTrue(header.hasPrefix("Lunch ·"), "The saved meal isn't lunch: \(header)")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "empty-meal-Lunch").firstMatch.exists, "The empty Lunch is still shown")
        attachScreenshot(named: "Log", app: app)

        // Today: 2000 − 150 + 0 active.
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,850 kcal")
        attachScreenshot(named: "Today kcal", app: app)

        // Weight: 80 kg.
        select(section: "weight", title: "Weight", in: app)
        press("add-weight", in: app)
        // The form opens with the field focused: type without tapping it.
        _ = element("weight-value", in: app)
        XCTAssertTrue(waitForKeyboardFocus("weight-value", in: app), "Log Weight didn't focus the weight field")
        app.typeText("80")
        press("weight-save", in: app)
        XCTAssertEqual(displayedText("weight-row-value", in: app), "80.0 kg")
        #if os(macOS)
        // The first weight adds the header and its own row to an empty list,
        // which must make them tall enough for what they show (issue #388).
        for identifier in ["weight.setGoal", "weight-row-value"] {
            waitUntilSettled(element(identifier, in: app))
            let row = app.outlines.outlineRows.containing(.any, identifier: identifier).firstMatch
            let bottom = row.descendants(matching: .any).allElementsBoundByIndex.map(\.frame.maxY).max() ?? .infinity
            XCTAssertLessThanOrEqual(bottom, row.frame.maxY + 1, "\(identifier)'s row \(row.frame) cuts off its content, which ends at \(bottom)")
        }
        attachScreenshot(named: "First weight", app: app)
        #endif

        // Switch units and check the conversions.
        openSettings("units", in: app)
        choose("Kilojoules (kJ)", in: "units-energy", app: app)
        choose("Pounds (lb)", in: "units-weight", app: app)
        closeSettings(in: app)

        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), "7,740 kJ")
        attachScreenshot(named: "Today kJ", app: app)

        select(section: "weight", title: "Weight", in: app)
        XCTAssertEqual(displayedText("weight-row-value", in: app), "176.4 lb")
        attachScreenshot(named: "Weight lb", app: app)
    }

    #if os(macOS)
    /// Each section's File > New command opens its form, New Food and Log
    /// Weight… by their ⌃⌘ shortcuts. Each starts in another section (the
    /// flow above ends in Weight). The flow above uses the toolbar + buttons.
    @MainActor
    private func fileMenuOpensNewItemForms(in app: XCUIApplication) {
        for (menuItem, key, field) in [("New Food", "n", "food-name"), ("New Meal", nil, "meal-save"), ("Log Weight…", "w", "weight-value")] {
            if let key {
                app.typeKey(key, modifierFlags: [.command, .control])
            } else {
                app.menuBars.menuBarItems["File"].click()
                let item = app.menuBars.menuItems[menuItem]
                XCTAssertTrue(item.waitToExist(timeout: 10), "File > \(menuItem) missing")
                item.click()
            }
            _ = element(field, in: app)
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "\(menuItem) form didn't close")
        }
    }

    /// With New Food open and a name typed, the commands that would replace
    /// the form are disabled and their shortcuts do nothing (issue #436).
    /// New Window stays on. Once the form closes, they work again.
    @MainActor
    private func openFormStaysWhenMenuCommandsAreUsed(in app: XCUIApplication) {
        app.typeKey("n", modifierFlags: [.command, .control])
        type("Kept Name", into: "food-name", in: app)

        app.typeKey("n", modifierFlags: .command)
        app.typeKey("1", modifierFlags: .command)
        app.typeKey("e", modifierFlags: [.command, .option])
        // Opening the menu also gives a form that wrongly opened time to
        // take this one's place.
        app.menuBars.menuBarItems["File"].click()
        let newMeal = app.menuBars.menuItems["New Meal"]
        XCTAssertTrue(newMeal.waitToExist(timeout: 10), "File > New Meal missing")
        for title in ["New Meal", "Log Weight…", "Export Backup…"] {
            XCTAssertFalse(app.menuBars.menuItems[title].isEnabled, "File > \(title) is on while a form is open")
        }
        XCTAssertTrue(app.menuBars.menuItems["New Window"].isEnabled, "File > New Window is off while a form is open")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertEqual(element("food-name", in: app).stringValue, "Kept Name", "The open form lost its text")

        // Not Escape: AppKit's text field takes it for completions.
        press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
        press("discard-changes", in: app)
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "New Food didn't close")
        app.typeKey("n", modifierFlags: .command)
        _ = element("meal-save", in: app)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "New Meal didn't close")
    }
    #endif

    /// Picks `option` from the picker with `identifier`.
    @MainActor
    private func choose(_ option: String, in identifier: String, app: XCUIApplication) {
        #if os(iOS)
        // Scroll the picker into view if the list is lazily loaded.
        scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: app)
        #endif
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
