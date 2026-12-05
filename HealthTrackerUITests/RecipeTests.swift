import XCTest

/// Recipes with seeded foods (`-seed-recipes`): lentils, crushed tomatoes,
/// spaghetti and olive oil, a tomato lentil soup logged for yesterday's
/// dinner, and a taco seasoning whose cumin was deleted. Builds a recipe,
/// nests it in a second one, checks the loop rule, logs the outer recipe,
/// then edits an ingredient: the recipes change and Today doesn't. On macOS
/// it uses File > New Recipe, ⇧⌘N and undo.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from these screenshots in order.
final class RecipeTests: XCTestCase {
    private let sauce = "Lentil sauce"
    private let pasta = "Lentil spaghetti"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(appearance: String, seed: String = "-seed-recipes") -> XCUIApplication {
        launchApp(arguments: [seed, "YES", "-ui-appearance", appearance])
    }

    @MainActor
    func testBuildNestedRecipesLogAndRecalculate() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(displayedText("food-row-Tomato lentil soup", in: app).contains("Recipe · 3 servings · 150 kcal per serving"))
        attachScreenshot(named: "Recipes 01 Foods with recipes", app: app)

        // A recipe that kept a deleted ingredient.
        openForEditing("Taco seasoning", app: app)
        _ = element("recipe-ingredient-Ground cumin", in: app)
        attachScreenshot(named: "Recipes 02 Recipe with a deleted ingredient", app: app)
        cancelSheet(app)

        // 1. Lentil sauce: 1 cup of lentils and ½ cup of tomatoes, 2
        // servings, so (230 + 50) ÷ 2 = 140 kcal per serving.
        openNewRecipe(app, viaShortcut: true)
        _ = element("recipe-empty", in: app)
        attachScreenshot(named: "Recipes 03 New recipe", app: app)
        type("2", into: "recipe-servings", in: app)
        typeName(sauce, app: app)
        addIngredient("Lentils, cooked", app: app, screenshot: "Recipes 04 Ingredient picker")
        addIngredient("Crushed tomatoes", app: app)
        XCTAssertEqual(energyPerServing(app), "140 kcal")
        attachScreenshot(named: "Recipes 05 Lentil sauce", app: app)
        press("recipe-save", in: app)
        XCTAssertTrue(displayedText("food-row-\(sauce)", in: app).contains("140 kcal per serving"))

        // 2. Lentil spaghetti: a cup of spaghetti and a serving of the sauce,
        // 1 serving: 220 + 140 = 360 kcal.
        openNewRecipe(app, viaShortcut: false)
        type("1", into: "recipe-servings", in: app)
        typeName(pasta, app: app)
        addIngredient("Spaghetti, cooked", app: app)
        addIngredient(sauce, app: app)
        XCTAssertEqual(energyPerServing(app), "360 kcal")
        attachScreenshot(named: "Recipes 06 Nested recipe", app: app)
        press("recipe-save", in: app)
        XCTAssertTrue(displayedText("food-row-\(pasta)", in: app).contains("360 kcal per serving"))

        // 3. The sauce can't take the spaghetti (which contains it) or
        // itself. Adding olive oil makes it (230 + 50 + 120) ÷ 2 = 200, and
        // the spaghetti 220 + 200 = 420.
        openForEditing(sauce, app: app)
        press("recipe-add-ingredient", in: app)
        _ = element("ingredient-food-Olive oil", in: app)
        XCTAssertFalse(app.descendants(matching: .any)["ingredient-food-\(pasta)"].exists, "the picker offers a recipe that contains this one")
        XCTAssertFalse(app.descendants(matching: .any)["ingredient-food-\(sauce)"].exists, "the picker offers the recipe itself")
        attachScreenshot(named: "Recipes 07 Picker without loops", app: app)
        press("ingredient-food-Olive oil", in: app)
        press("entry-save", in: app)
        XCTAssertEqual(energyPerServing(app), "200 kcal")
        press("recipe-save", in: app)
        XCTAssertTrue(waitForText("420 kcal per serving", in: "food-row-\(pasta)", app: app), "the nested recipe wasn't recalculated")

        // 4. Log a serving of the spaghetti into today's empty Lunch, which
        // saves the meal with it: Today's food is 420 kcal.
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-food-\(pasta)", in: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        _ = element("entry-row-\(pasta)", in: app)
        attachScreenshot(named: "Recipes 08 Log with a recipe portion", app: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(shownValue("today-food", app: app), "420 kcal")

        // 5. The tomatoes turn out to be 70 kcal per ½ cup. Both recipes
        // change: the sauce to 210, the spaghetti to 430. Today doesn't.
        select(section: "foods", title: "Foods", in: app)
        openForEditing("Crushed tomatoes", app: app)
        replaceText(with: "70", in: "food-energy", app: app)
        press("food-save", in: app)
        XCTAssertTrue(waitForText("430 kcal per serving", in: "food-row-\(pasta)", app: app), "editing an ingredient didn't reach the nested recipe")
        XCTAssertTrue(displayedText("food-row-\(sauce)", in: app).contains("210 kcal per serving"))
        attachScreenshot(named: "Recipes 09 Recipes after an ingredient edit", app: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(shownValue("today-food", app: app), "420 kcal")

        #if os(macOS)
        // One undo reverts the edit and its whole recalculation chain.
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-\(pasta)", in: app)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("420 kcal per serving", in: "food-row-\(pasta)", app: app), "undo didn't revert the recalculation")
        XCTAssertTrue(displayedText("food-row-\(sauce)", in: app).contains("200 kcal per serving"))
        #endif
    }

    /// Overnight oats (`-seed-stale-recipe`) keeps 80 g of oats whose new
    /// label has no weight, so Foods names the oats until the amount is
    /// fixed in the recipe editor. Removing the chia seeds' serving weight
    /// in Edit Food flags the recipe again without a relaunch; on macOS
    /// undo clears it. A separate seed keeps the other recipe tests' Foods
    /// list short enough to fit an iPhone screen.
    @MainActor
    func testStaleIngredientIsFlaggedUntilFixed() {
        let oats = "food-row-Overnight oats"
        let app = launch(appearance: "light", seed: "-seed-stale-recipe")
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(waitForText("Check amount: Rolled oats", in: oats, app: app), "the stale ingredient isn't flagged")
        attachScreenshot(named: "Recipes 10 Foods with a stale ingredient", app: app)

        // The editor marks the same ingredient. Its amount form starts from
        // the one unit the new label offers: 1 packet.
        openForEditing("Overnight oats", app: app)
        XCTAssertTrue(displayedText("recipe-ingredient-Rolled oats", in: app).contains("can't be converted"))
        attachScreenshot(named: "Recipes 11 Stale ingredient in the editor", app: app)
        press("recipe-ingredient-Rolled oats", in: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        XCTAssertTrue(waitForText("1 packet", in: "recipe-ingredient-Rolled oats", app: app), "the amount didn't change")
        attachScreenshot(named: "Recipes 12 Stale ingredient fixed in the editor", app: app)
        press("recipe-save", in: app)
        XCTAssertTrue(waitForText("Check amount", in: oats, app: app, absent: true), "fixing the amount didn't clear the flag")
        attachScreenshot(named: "Recipes 13 Foods after the fix", app: app)

        // The chia seeds' serving loses its weight, so the recipe's 24 g
        // of chia no longer converts.
        openForEditing("Chia seeds", app: app)
        clearText(in: "food-serving-grams", app: app)
        press("food-save", in: app)
        XCTAssertTrue(waitForText("Check amount: Chia seeds", in: oats, app: app), "a label edit didn't flag the recipe")
        attachScreenshot(named: "Recipes 14 Flagged after a label edit", app: app)

        #if os(macOS)
        // Undo restores the weight, and the flag goes.
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("Check amount", in: oats, app: app, absent: true), "undo didn't clear the flag")
        #endif
    }

    /// The flagged recipe in dark mode, for the PR's evidence.
    @MainActor
    func testStaleIngredientDarkModeScreenshots() {
        let app = launch(appearance: "dark", seed: "-seed-stale-recipe")
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(waitForText("Check amount: Rolled oats", in: "food-row-Overnight oats", app: app))
        attachScreenshot(named: "Dark Foods with a stale ingredient", app: app)
        openForEditing("Overnight oats", app: app)
        _ = element("recipe-ingredient-Rolled oats", in: app)
        attachScreenshot(named: "Dark stale ingredient in the editor", app: app)
    }

    /// The recipe screens in dark mode, for the PR's evidence.
    @MainActor
    func testDarkModeScreenshots() {
        let app = launch(appearance: "dark")
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-Tomato lentil soup", in: app)
        attachScreenshot(named: "Dark Foods with recipes", app: app)

        openForEditing("Tomato lentil soup", app: app)
        _ = scrolled(to: "recipe-energy-per-serving", in: app)
        attachScreenshot(named: "Dark recipe editor", app: app)
        cancelSheet(app)

        openForEditing("Taco seasoning", app: app)
        _ = element("recipe-ingredient-Ground cumin", in: app)
        attachScreenshot(named: "Dark recipe with a deleted ingredient", app: app)
        cancelSheet(app)

        openNewRecipe(app, viaShortcut: false)
        _ = element("recipe-empty", in: app)
        attachScreenshot(named: "Dark new recipe", app: app)
        press("recipe-add-ingredient", in: app)
        _ = element("ingredient-food-Olive oil", in: app)
        attachScreenshot(named: "Dark ingredient picker", app: app)
        press("ingredient-food-Olive oil", in: app)
        press("entry-save", in: app)
        _ = element("recipe-ingredient-Olive oil", in: app)
        cancelSheet(app)

        select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-Tomato lentil soup", in: app)
        attachScreenshot(named: "Dark Log with a recipe portion", app: app)
    }

    // MARK: Helpers

    /// ⇧⌘N or File > New Recipe on macOS; the Foods toolbar on iOS.
    @MainActor
    private func openNewRecipe(_ app: XCUIApplication, viaShortcut: Bool) {
        #if os(macOS)
        if viaShortcut {
            app.typeKey("n", modifierFlags: [.command, .shift])
        } else {
            app.menuBars.menuBarItems["File"].click()
            let item = app.menuBars.menuItems["New Recipe"]
            XCTAssertTrue(item.waitForExistence(timeout: 10), "File > New Recipe missing")
            item.click()
        }
        #else
        pressToolbarButton("add-recipe", label: "New Recipe", in: app)
        #endif
        _ = element("recipe-name", in: app)
    }

    /// Adds one of the food's first serving size from the editor.
    @MainActor
    private func addIngredient(_ name: String, app: XCUIApplication, screenshot: String? = nil) {
        press(scrolled(to: "recipe-add-ingredient", in: app))
        let row = element("ingredient-food-\(name)", in: app)
        if let screenshot {
            attachScreenshot(named: screenshot, app: app)
        }
        press(row)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        _ = element("recipe-ingredient-\(name)", in: app)
    }

    /// Edit… from a Foods row's context menu.
    @MainActor
    private func openForEditing(_ name: String, app: XCUIApplication) {
        let row = element("food-row-\(name)", in: app)
        #if os(macOS)
        row.rightClick()
        let item = app.menuItems.matching(NSPredicate(format: "title == %@", "Edit…")).firstMatch
        #else
        row.press(forDuration: 1)
        let item = app.buttons["Edit…"].firstMatch
        #endif
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Edit… missing for \(name)")
        press(item)
    }

    /// Types the recipe's name. On iOS it ends with Return, which closes
    /// the keyboard: on iPad the keyboard pushes the sheet up, and a tap
    /// meant for the form can land outside the sheet and dismiss it.
    @MainActor
    private func typeName(_ name: String, app: XCUIApplication) {
        #if os(macOS)
        type(name, into: "recipe-name", in: app)
        #else
        type(name + "\n", into: "recipe-name", in: app)
        #endif
    }

    /// The editor's energy per serving, scrolled into view.
    @MainActor
    private func energyPerServing(_ app: XCUIApplication) -> String {
        _ = scrolled(to: "recipe-energy-per-serving", in: app)
        return shownValue("recipe-energy-per-serving", app: app)
    }

    /// A `LabeledContent` value's text. iOS reads the row's label with it
    /// ("Energy, 140 kcal"), so keep what follows the last ", " (numbers
    /// group with a comma but no space, as in "1,850 kcal").
    @MainActor
    private func shownValue(_ identifier: String, app: XCUIApplication) -> String {
        let text = displayedText(identifier, in: app)
        guard let range = text.range(of: ", ", options: .backwards) else { return text }
        return String(text[range.upperBound...])
    }

    /// The element, after scrolling the sheet's form on iOS until it can
    /// be tapped. A form loads its rows lazily, and an iPad sheet is short,
    /// so lower rows aren't there until scrolled to. `save` is the sheet's
    /// Save button. macOS scrolls in `press` (`reveal`).
    @MainActor
    private func scrolled(to identifier: String, in app: XCUIApplication, save saveIdentifier: String = "recipe-save") -> XCUIElement {
        #if os(iOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        // Drag up from inside the form, below the sheet's Save button,
        // which stays in the navigation bar.
        let save = element(saveIdentifier, in: app)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let lower = origin.withOffset(CGVector(dx: save.frame.minX - 150, dy: save.frame.maxY + 360))
        let upper = origin.withOffset(CGVector(dx: save.frame.minX - 150, dy: save.frame.maxY + 80))
        for _ in 0..<8 where !(target.exists && target.isHittable) {
            // Back down if an earlier scroll went past it; otherwise on.
            if target.exists, target.frame.midY < save.frame.maxY {
                upper.press(forDuration: 0.05, thenDragTo: lower)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper)
            }
        }
        #endif
        return element(identifier, in: app)
    }

    @MainActor
    private func cancelSheet(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 30), "the sheet didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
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

    /// Replaces a number field's contents in the food form.
    @MainActor
    private func replaceText(with text: String, in identifier: String, app: XCUIApplication) {
        let field = scrolled(to: identifier, in: app, save: "food-save")
        press(field)
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeText(text)
        #else
        // A tap doesn't reliably put the cursor at the end, so select the
        // number with a double tap and type over it, until it reads right.
        for _ in 0..<3 where (field.value as? String) != text {
            field.doubleTap()
            field.typeText(text)
        }
        XCTAssertEqual(field.value as? String, text, "couldn't replace \(identifier)")
        #endif
    }

    /// Clears a number field in the food form.
    @MainActor
    private func clearText(in identifier: String, app: XCUIApplication) {
        let field = scrolled(to: identifier, in: app, save: "food-save")
        press(field)
        let original = field.value as? String
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeKey(.delete, modifierFlags: [])
        #else
        // Select the number with a double tap and delete it, until it's gone.
        for _ in 0..<3 where (field.value as? String) == original {
            field.doubleTap()
            field.typeText(XCUIKeyboardKey.delete.rawValue)
        }
        #endif
        XCTAssertNotEqual(field.value as? String, original, "couldn't clear \(identifier)")
    }

    /// Waits until the element's text contains `text`, or with `absent`,
    /// until it doesn't.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, timeout: TimeInterval = 10, absent: Bool = false) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if displayedText(identifier, in: app).contains(text) != absent { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }
}
