import XCTest

/// Plan 72: on iPhone and iPad an Undo banner after every delete and
/// destructive edit, a question before deleting a food that a recipe or the
/// log uses (every platform), and a question before discarding unsaved
/// changes in the food form and the recipe editor (every platform).
///
/// Seeds: `-seed-empty-meals` (today's Breakfast of Greek Yogurt, Lunch of
/// Chicken Caesar Salad, and an unused Salmon with Rice), `-seed-recipes`
/// (lentils in a soup, unused spaghetti) and `-seed-weight-goal sparse` (one
/// weight, 80.4 kg).
final class UndoTests: XCTestCase {
    private let unused = "Salmon with Rice"
    private let anotherUnused = "Spaghetti, cooked"
    /// In the Tomato lentil soup, never logged.
    private let inRecipe = "Lentils, cooked"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        launchApp(arguments: [
            "-seed-empty-meals", "YES", "-seed-recipes", "YES", "-seed-weight-goal", "sparse",
            "-ui-appearance", "light",
        ] + extra)
    }

    #if os(iOS)
    /// Every banner's Undo restores exactly its change, the banner goes
    /// once anything else changes, and a food in use asks first.
    @MainActor
    func testUndoBannersAndFoodInUse() {
        let app = launch()

        // Foods: an unused food deletes at once, and Undo brings it back.
        select(section: "foods", title: "Foods", in: app)
        swipeDelete(foodRow(unused, in: app), in: app)
        XCTAssertTrue(banner(in: app).wait(for: \.[showing: "Deleted \(unused)"], toEqual: true, timeout: 10), "No Deleted banner")
        XCTAssertTrue(waitForCount(0, of: "food-row-\(unused)", in: app), "\(unused) wasn't deleted")
        pressSettled("undo-banner-undo", in: app)
        _ = foodRow(unused, in: app)
        XCTAssertTrue(waitUntilGone("undo-banner", in: app), "The banner stayed after Undo")

        // Another change hides the banner, so its Undo can't undo it.
        swipeDelete(foodRow(unused, in: app), in: app)
        _ = banner(in: app)
        let other = foodRow(anotherUnused, in: app)
        other.swipeRight()
        let favourite = app.buttons["Add to Favourites"].firstMatch
        XCTAssertTrue(favourite.waitToExist(timeout: 10), "No Add to Favourites swipe action")
        press(favourite)
        _ = element("food-favorite-\(anotherUnused)", in: app)
        XCTAssertTrue(waitUntilGone("undo-banner", in: app), "The banner stayed after another change")
        XCTAssertFalse(exists("food-row-\(unused)", in: app), "The deleted food came back")

        // A food in a recipe asks first; Cancel keeps it.
        swipeDelete(foodRow(inRecipe, in: app), in: app)
        let confirm = element("confirm-delete-food", in: app)
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "in 1 recipe")).firstMatch.waitToExist(timeout: 10),
            "The question doesn't name the recipe"
        )
        XCTAssertEqual(confirm.label, "Delete Food")
        cancelDialog(confirm, in: app)
        _ = foodRow(inRecipe, in: app)
        // Delete Food deletes it, with the banner.
        swipeDelete(foodRow(inRecipe, in: app), in: app)
        press("confirm-delete-food", in: app)
        XCTAssertTrue(waitForCount(0, of: "food-row-\(inRecipe)", in: app), "Delete Food didn't delete it")
        XCTAssertTrue(banner(in: app).wait(for: \.[showing: "Deleted \(inRecipe)"], toEqual: true, timeout: 10))
        pressSettled("undo-banner-undo", in: app)
        _ = foodRow(inRecipe, in: app)

        // Weight: deleting a weight offers Undo.
        select(section: "weight", title: "Weight", in: app)
        swipeDelete(element("weight-row-value", in: app), in: app)
        XCTAssertTrue(banner(in: app).wait(for: \.[showing: "Deleted Weight"], toEqual: true, timeout: 10), "No Deleted Weight banner")
        XCTAssertTrue(waitForCount(0, of: "weight-row-value", in: app), "The weight wasn't deleted")
        pressSettled("undo-banner-undo", in: app)
        _ = element("weight-row-value", in: app)

        // Log: Delete Meal still asks, then offers Undo in the Log's banner.
        select(section: "log", title: "Log", in: app)
        deleteMeal("Breakfast", in: app)
        XCTAssertTrue(element("log-deleted", in: app).wait(for: \.[showing: "Deleted Breakfast"], toEqual: true, timeout: 10), "No Deleted Breakfast banner")
        XCTAssertTrue(waitUntilGone("meal-actions-Breakfast", in: app), "The meal wasn't deleted")
        pressSettled("log-deleted-undo", in: app)
        _ = element("meal-actions-Breakfast", in: app)
        _ = element("entry-row-Greek Yogurt", in: app)
    }

    /// A food form or recipe with changes can't be swiped away, and Cancel
    /// asks; Keep Editing keeps the text, Discard Changes saves nothing. An
    /// untouched form closes at once.
    @MainActor
    func testDiscardChangesInTheFoodFormAndRecipeEditor() {
        let app = launch()
        select(section: "foods", title: "Foods", in: app)

        // Untouched: Cancel closes at once.
        pressToolbarButton("add-food", label: "New Food", in: app)
        _ = element("food-name", in: app)
        press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
        XCTAssertTrue(waitUntilGone("food-name", in: app), "An untouched New Food didn't close")

        // Typed in: the sheet springs back, and Cancel asks.
        pressToolbarButton("add-food", label: "New Food", in: app)
        type("Test pasta", into: "food-name", in: app)
        app.navigationBars["New Food"].swipeDown(velocity: .fast)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "food-name").firstMatch.waitToDisappear(timeout: 3),
            "The dirty sheet was swiped away"
        )
        press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
        cancelDialog(element("discard-changes", in: app), in: app)
        XCTAssertEqual(element("food-name", in: app).value as? String, "Test pasta", "Keep Editing lost the text")
        press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
        press("discard-changes", in: app)
        XCTAssertTrue(waitUntilGone("food-name", in: app), "Discard Changes didn't close New Food")
        XCTAssertFalse(exists("food-row-Test pasta", in: app), "Discard Changes saved the food")

        // The recipe editor: untouched closes, typed in asks.
        pressToolbarButton("add-recipe", label: "New Recipe", in: app)
        _ = element("recipe-name", in: app)
        press(app.navigationBars["New Recipe"].buttons["Cancel"].firstMatch)
        XCTAssertTrue(waitUntilGone("recipe-name", in: app), "An untouched New Recipe didn't close")
        pressToolbarButton("add-recipe", label: "New Recipe", in: app)
        type("Test stew", into: "recipe-name", in: app)
        press(app.navigationBars["New Recipe"].buttons["Cancel"].firstMatch)
        press("discard-changes", in: app)
        XCTAssertTrue(waitUntilGone("recipe-name", in: app), "Discard Changes didn't close New Recipe")
        XCTAssertFalse(exists("food-row-Test stew", in: app), "Discard Changes saved the recipe")
    }
    #endif

    #if os(macOS)
    /// Deleting a food in a recipe asks, Delete Food deletes it, and Edit >
    /// Undo restores it. Cancel in a food form with changes asks too.
    @MainActor
    func testMacFoodInUseAndDiscardChanges() {
        let app = launch()
        select(section: "foods", title: "Foods", in: app)
        macDelete("food-row-\(inRecipe)", in: app)
        press("confirm-delete-food", in: app)
        XCTAssertTrue(waitForCount(0, of: "food-row-\(inRecipe)", in: app), "Delete Food didn't delete it")
        app.menuBars.menuBarItems["Edit"].click()
        // XCTest reads the item's title as plain "Undo" (as in
        // ReferenceFoodsTests), so the restored food is checked instead.
        let undo = visibleMenuItem(startingWith: "Undo", in: app)
        XCTAssertTrue(undo.exists, "Edit > Undo missing")
        undo.click()
        _ = foodRow(inRecipe, in: app)

        // An unused food deletes without asking.
        macDelete("food-row-\(unused)", in: app)
        XCTAssertTrue(waitForCount(0, of: "food-row-\(unused)", in: app), "Delete didn't delete the unused food")
        XCTAssertFalse(exists("confirm-delete-food", in: app), "An unused food asked first")

        // Cancel in New Food with a name typed asks. (Not Escape: in a
        // focused text field, AppKit's Escape first offers completions.)
        pressToolbarButton("add-food", label: "New Food", in: app)
        type("Test pasta", into: "food-name", in: app)
        press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
        press("discard-changes", in: app)
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "Discard Changes didn't close New Food")
        XCTAssertFalse(exists("food-row-Test pasta", in: app), "Discard Changes saved the food")

        XCTContext.runActivity(named: "savingAFoodDeletedInAnotherWindowSaysSo") { _ in
            savingAFoodDeletedInAnotherWindowSaysSo(in: app)
        }
    }

    /// Issue #426: a food deleted in a second window while its editor is
    /// open here. The editor stays, with what was typed, and Save says the
    /// food was deleted. Once the second window undoes the deletion, Save
    /// saves. The same for a recipe, left with Cancel.
    @MainActor
    private func savingAFoodDeletedInAnotherWindowSaysSo(in app: XCUIApplication) {
        element("food-row-\(anotherUnused)", in: app).doubleClick()
        appendText(" kept", to: "food-name", in: app)
        deleteInNewWindow(anotherUnused, in: app)
        app.typeKey("`", modifierFlags: .command)
        press("food-save", in: app)
        acknowledgeAlert("This Food Was Deleted", in: app)
        XCTAssertEqual(element("food-name", in: app).value as? String, "\(anotherUnused) kept", "The alert lost the text")

        // Undo in the second window, then close it.
        app.typeKey("`", modifierFlags: .command)
        app.typeKey("z", modifierFlags: .command)
        _ = element("food-row-\(anotherUnused)", in: app)
        app.typeKey("w", modifierFlags: .command)
        press("food-save", in: app)
        XCTAssertTrue(waitUntilGone("food-name", in: app), "Save didn't close Edit Food after the undo")
        _ = element("food-row-\(anotherUnused) kept", in: app)

        let soup = "Tomato lentil soup"
        element("food-row-\(soup)", in: app).doubleClick()
        appendText(" kept", to: "recipe-name", in: app)
        deleteInNewWindow(soup, in: app)
        app.typeKey("w", modifierFlags: .command)
        press("recipe-save", in: app)
        attachScreenshot(named: "Recipe deleted in another window", app: app)
        acknowledgeAlert("This Recipe Was Deleted", in: app)
        XCTAssertEqual(element("recipe-name", in: app).value as? String, "\(soup) kept", "The alert lost the text")
        press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
        press("discard-changes", in: app)
        XCTAssertTrue(waitUntilGone("recipe-name", in: app), "Cancel didn't close Edit Recipe")
    }

    /// Types `text` at the end of a field.
    @MainActor
    private func appendText(_ text: String, to identifier: String, in app: XCUIApplication) {
        press(identifier, in: app)
        app.typeKey(.rightArrow, modifierFlags: .command)
        app.typeText(text)
    }

    /// Opens a second window and deletes the food named `name` in its
    /// Foods. Leaves that window in front.
    @MainActor
    private func deleteInNewWindow(_ name: String, in app: XCUIApplication) {
        app.typeKey("n", modifierFlags: [.command, .option])
        // It opens on Today, in front of the window showing Foods.
        _ = element("today-food", in: app)
        hittable("section-foods", in: app).click()
        hittable("food-row-\(name)", in: app).rightClick()
        let delete = visibleMenuItem(startingWith: "Delete", in: app)
        XCTAssertTrue(delete.exists, "No Delete in \(name)'s menu")
        delete.click()
        // A food in use asks first.
        let confirm = app.descendants(matching: .any).matching(identifier: "confirm-delete-food").firstMatch
        if confirm.waitToExist(timeout: 3) { press(confirm) }
        XCTAssertTrue(waitForCount(0, of: "food-row-\(name)", in: app), "\(name) wasn't deleted")
    }

    /// The element with `identifier` in the front window: the window behind
    /// has one too, covered by it.
    @MainActor
    private func hittable(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let query = app.descendants(matching: .any).matching(identifier: identifier)
        let deadline = Date.now.addingTimeInterval(40)
        repeat {
            if let found = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return found }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        XCTFail("No \(identifier) in the front window")
        return query.firstMatch
    }

    /// Checks the alert with `title` is shown, and closes it with OK.
    @MainActor
    private func acknowledgeAlert(_ title: String, in app: XCUIApplication) {
        let text = app.staticTexts.matching(NSPredicate(format: "value == %@ OR label == %@", title, title)).firstMatch
        XCTAssertTrue(text.waitToExist(timeout: 10), "No “\(title)” alert")
        let message = NSPredicate(format: "value BEGINSWITH %@ OR label BEGINSWITH %@", "Your changes can’t be saved.", "Your changes can’t be saved.")
        XCTAssertTrue(app.staticTexts.matching(message).firstMatch.waitToExist(timeout: 5), "The alert doesn't say the changes can't be saved")
        press(app.buttons["OK"].firstMatch)
        XCTAssertTrue(text.waitToDisappear(timeout: 10), "OK didn't close the alert")
    }
    #endif

    /// For the PR: the banners (iOS), the food-in-use question and the
    /// discard question, in light and dark, and the banner at an
    /// accessibility text size. An evidence test: it only takes screenshots.
    @MainActor
    func testEvidenceUndoAndDiscard() {
        var app = launch()
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            select(section: "foods", title: "Foods", in: app)
            #if os(iOS)
            swipeDelete(foodRow(unused, in: app), in: app)
            waitUntilSettled(element("undo-banner-undo", in: app))
            waitForBannerAnimation()
            attachScreenshot(named: "Undo 1 Foods banner, \(appearance)", app: app)
            pressSettled("undo-banner-undo", in: app)
            swipeDelete(foodRow(inRecipe, in: app), in: app)
            #else
            macDelete("food-row-\(inRecipe)", in: app)
            #endif
            let confirm = element("confirm-delete-food", in: app)
            waitUntilSettled(confirm)
            attachScreenshot(named: "Undo 2 Food in use, \(appearance)", app: app)
            cancelDialog(confirm, in: app)

            pressToolbarButton("add-food", label: "New Food", in: app)
            type("Test pasta", into: "food-name", in: app)
            #if os(iOS)
            press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
            #else
            press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
            #endif
            let discard = element("discard-changes", in: app)
            waitUntilSettled(discard)
            attachScreenshot(named: "Undo 3 Discard changes, \(appearance)", app: app)
            press(discard)
            XCTAssertTrue(waitUntilGone("food-name", in: app), "Discard Changes didn't close New Food")

            #if os(iOS)
            select(section: "weight", title: "Weight", in: app)
            swipeDelete(element("weight-row-value", in: app), in: app)
            waitUntilSettled(element("undo-banner-undo", in: app))
            waitForBannerAnimation()
            attachScreenshot(named: "Undo 4 Weight banner, \(appearance)", app: app)
            pressSettled("undo-banner-undo", in: app)

            select(section: "log", title: "Log", in: app)
            deleteMeal("Breakfast", in: app)
            waitUntilSettled(element("log-deleted-undo", in: app))
            waitForBannerAnimation()
            attachScreenshot(named: "Undo 5 Log banner, \(appearance)", app: app)
            pressSettled("log-deleted-undo", in: app)
            _ = element("meal-actions-Breakfast", in: app)
            #endif
        }

        #if os(iOS)
        // Larger text needs its launch argument.
        app.terminate()
        app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        select(section: "foods", title: "Foods", in: app)
        swipeDelete(foodRow(unused, in: app), in: app)
        waitUntilSettled(element("undo-banner-undo", in: app))
        waitForBannerAnimation()
        attachScreenshot(named: "Undo 6 Foods banner, accessibility text size", app: app)
        #endif
    }

    // MARK: Helpers

    /// A Foods row, scrolled into view on iOS (the seeded list is longer
    /// than the screen).
    @MainActor
    private func foodRow(_ name: String, in app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any).matching(identifier: "food-row-\(name)").firstMatch
        #if os(iOS)
        if !(row.exists && row.isHittable) {
            scroll(to: row, in: app, maxDrags: 20)
        }
        if !(row.exists && row.isHittable) {
            scroll(to: row, in: app, direction: .up, maxDrags: 20)
        }
        #endif
        return element("food-row-\(name)", in: app)
    }

    @MainActor
    private func banner(in app: XCUIApplication) -> XCUIElement {
        element("undo-banner", in: app)
    }

    /// Presses a banner button once it has slid into place.
    @MainActor
    private func pressSettled(_ identifier: String, in app: XCUIApplication) {
        let button = element(identifier, in: app)
        waitUntilSettled(button)
        press(button)
    }

    #if os(iOS)
    /// Swipes `row` left and presses Delete (a full swipe deletes at once).
    @MainActor
    private func swipeDelete(_ row: XCUIElement, in app: XCUIApplication) {
        row.swipeLeft()
        let delete = app.buttons["Delete"].firstMatch
        if delete.waitToExist(timeout: 3) {
            press(delete)
        }
    }

    /// The meal's menu, Delete Meal…, then the question's Delete Meal.
    @MainActor
    private func deleteMeal(_ meal: String, in app: XCUIApplication) {
        press("meal-actions-\(meal)", in: app)
        let item = app.buttons["Delete Meal…"].firstMatch
        XCTAssertTrue(item.waitToExist(timeout: 10), "Delete Meal… missing")
        press(item)
        let confirm = app.buttons["Delete Meal"].firstMatch
        XCTAssertTrue(confirm.waitToExist(timeout: 10), "Delete Meal's question missing")
        press(confirm)
    }
    #endif

    /// Leaves a confirmation without acting: its Cancel or Keep Editing
    /// button, or a tap outside where iOS shows it as a popover without
    /// one. Waits until `button` (one of its actions) is gone.
    @MainActor
    private func cancelDialog(_ button: XCUIElement, in app: XCUIApplication) {
        // The dialog's own Cancel, never the form's (in its navigation bar).
        let candidates = [
            app.buttons.matching(identifier: "keep-editing").firstMatch,
            app.sheets.buttons["Keep Editing"].firstMatch,
            app.sheets.buttons["Cancel"].firstMatch,
            app.buttons["Keep Editing"].firstMatch,
        ]
        if let found = candidates.first(where: { $0.exists && $0.isHittable }) {
            press(found)
        } else {
            closeDialogWithoutAnswering(in: app)
        }
        XCTAssertTrue(button.waitToDisappear(timeout: 10), "The question didn't close")
    }

    #if os(macOS)
    /// Deletes a Foods row from its context menu, the route ⌫ and Edit >
    /// Delete share (`requestDelete`). Not ⌫ itself: the search field can
    /// keep the keyboard focus after a row is clicked, and take the key.
    @MainActor
    private func macDelete(_ identifier: String, in app: XCUIApplication) {
        element(identifier, in: app).rightClick()
        // The visible item: a plain query finds Edit > Delete first.
        let delete = visibleMenuItem(startingWith: "Delete", in: app)
        XCTAssertTrue(delete.exists, "No Delete in \(identifier)'s menu")
        delete.click()
    }

    /// The open menu's visible item whose title starts with `prefix`, or an
    /// element that doesn't exist.
    @MainActor
    private func visibleMenuItem(startingWith prefix: String, in app: XCUIApplication) -> XCUIElement {
        let query = app.menuItems.matching(NSPredicate(format: "title BEGINSWITH %@", prefix))
        let deadline = Date.now.addingTimeInterval(10)
        repeat {
            if let item = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return item }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return app.menuItems["\(prefix) (not shown)"]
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

    /// Closes a confirmation dialog without answering it: Escape on macOS;
    /// on iOS, where a dialog shows as a popover with no Cancel button, a
    /// tap on the half of the screen the popover isn't in (clear of the
    /// status bar, which ignores taps).
    @MainActor
    private func closeDialogWithoutAnswering(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        let popover = app.popovers.firstMatch
        XCTAssertTrue(popover.waitToExist(timeout: 5), "No popover to close")
        let inTopHalf = popover.frame.midY < app.windows.firstMatch.frame.midY
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: inTopHalf ? 0.7 : 0.15)).tap()
        #endif
    }
}

