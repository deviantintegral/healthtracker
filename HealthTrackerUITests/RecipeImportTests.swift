import XCTest

/// Recipe import with the stubbed pipeline (`-stub-label-scanner`): the
/// page loader returns a sample lentil soup page with a recipe block, and
/// the sample photos are read by a canned model. The seeded foods
/// (`-seed-recipes`) include olive oil, crushed tomatoes and cooked
/// lentils, so some lines match and others need a food.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// is shown with these screenshots in order.
final class RecipeImportTests: XCTestCase {
    private let soup = "Weeknight Lentil Soup"
    private let link = "https://example.com/recipes/lentil-soup"

    override func setUp() {
        continueAfterFailure = false
        // Seven minutes, not CI's default five. On many of CI's iPhone
        // runners, opening Import Recipe (a toolbar menu on Foods) leaves
        // one of UIKit's in-process animations stalled: the app's main
        // thread is idle, its `UIKit.inProcessAnimationManager` thread waits
        // on a semaphore, and XCTest waits its full 60 s for the animation
        // to end, once when the menu opens and again when its item is
        // tapped (#288). That adds 120 s to every test here that imports.
        // The steps themselves take up to about 190 s on a slow runner
        // (testImportFromALinkResolveAndSave: 95 s on a Mac VM, 110 s on a
        // fast runner), so 300 s left no room: runs 48487308463,
        // 48522423437 and 48549976493 failed there. The stall never happens
        // on the Mac VMs or on every runner, and nothing in the app's code
        // is running while it lasts.
        executionTimeAllowance = 420
    }

    @MainActor
    private func launch(appearance: String) -> XCUIApplication {
        launchApp(arguments: ["-seed-recipes", "YES", "-stub-label-scanner", "YES", "-ui-appearance", appearance])
    }

    /// Imports the sample page by link, resolves an unmatched line through
    /// the picker, removes the rest, saves, and reopens the recipe with its
    /// method and link.
    @MainActor
    func testImportFromALinkResolveAndSave() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        openImport(app, viaShortcut: true)
        attachScreenshot(named: "Recipe Import 01 Import sheet", app: app)

        // A link that isn't a web link can't be imported.
        type("ftp://example.com/soup", into: "recipe-import-link", in: app)
        _ = element("recipe-import-link-invalid", in: app)
        XCTAssertFalse(element("recipe-import-link-go", in: app).isEnabled)
        clearAndType("example.com/recipes/lentil-soup", into: "recipe-import-link", app: app)
        attachScreenshot(named: "Recipe Import 02 Link entered", app: app)
        press("recipe-import-link-go", in: app)

        // The pre-filled editor: matched rows, lines that need a food, and
        // nothing saved yet.
        let name = element("recipe-name", in: app)
        XCTAssertEqual(name.value as? String, soup)
        _ = element("recipe-import-notice", in: app)
        _ = scrolledTo("recipe-unmatched-1 cup lentils, rinsed", app: app)
        XCTAssertFalse(element("recipe-save", in: app).isEnabled, "Save is enabled with unmatched lines")
        attachScreenshot(named: "Recipe Import 03 Pre-filled editor", app: app)
        _ = scrolledTo("recipe-ingredient-Olive oil", app: app)
        attachScreenshot(named: "Recipe Import 04 Matched ingredients", app: app)

        // Choose a food for the lentils: the picker starts with the line's
        // food words and the amount with its "1 cup".
        press(scrolledTo("recipe-unmatched-1 cup lentils, rinsed", app: app, direction: .up))
        attachScreenshot(named: "Recipe Import 05 Picker for an unmatched line", app: app)
        press("ingredient-food-Lentils, cooked", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Recipe Import 06 Amount from the line", app: app)
        press("entry-save", in: app)
        _ = scrolledTo("recipe-ingredient-Lentils, cooked", app: app)

        // Remove the lines left without a food (listed above this footer).
        _ = scrolledTo("recipe-unmatched-footer", app: app, direction: .up)
        let removes = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "recipe-unmatched-remove-"))
        for _ in 0..<10 {
            if !removes.firstMatch.exists { break }
            press(removes.firstMatch)
        }
        XCTAssertFalse(removes.firstMatch.exists, "unmatched lines remain")

        // The method and link came along.
        let method = scrolledTo("recipe-method", app: app)
        XCTAssertTrue((method.value as? String ?? "").contains("Heat the oil"), "the method wasn't imported")
        XCTAssertEqual(scrolledTo("recipe-source", app: app).value as? String, link)
        _ = scrolledTo("recipe-source-open", app: app)
        attachScreenshot(named: "Recipe Import 07 Method and source", app: app)

        XCTAssertTrue(element("recipe-save", in: app).isEnabled, "Save is disabled after resolving every line")
        press("recipe-save", in: app)
        _ = element("food-row-\(soup)", in: app)
        attachScreenshot(named: "Recipe Import 08 Saved recipe", app: app)

        // Reopening shows the same method and link.
        openForEditing(soup, app: app)
        XCTAssertTrue((scrolledTo("recipe-method", app: app).value as? String ?? "").contains("Heat the oil"))
        XCTAssertEqual(scrolledTo("recipe-source", app: app).value as? String, link)
        cancelSheet(app)
    }

    /// Reads the sample photos; the unsure garlic line needs a food and the
    /// method comes from the photos' text. Then a page with no recipe.
    @MainActor
    func testImportFromPhotosAndAPageWithoutARecipe() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        openImport(app, viaShortcut: false)

        press(scrolledTo("recipe-import-use-sample", app: app), app: app)
        _ = element("recipe-import-photo-2", in: app)
        attachScreenshot(named: "Recipe Import 09 Sheet with photos", app: app)
        press(scrolledTo("recipe-import-read-photos", app: app), app: app)
        // The stub takes two seconds, which may pass before the sheet's
        // contents reach accessibility on a slow runner.
        if app.descendants(matching: .any).matching(identifier: "recipe-import-reading").firstMatch.waitToExist(timeout: 2) {
            attachScreenshot(named: "Recipe Import 10 Reading", app: app)
        }

        XCTAssertEqual(element("recipe-name", in: app).value as? String, soup)
        XCTAssertTrue(displayedText("recipe-import-notice", in: app).contains("Read from 2 photos"))
        _ = scrolledTo("recipe-unmatched-2 cloves garlic, minced", app: app)
        attachScreenshot(named: "Recipe Import 11 Editor from photos", app: app)
        XCTAssertTrue((scrolledTo("recipe-method", app: app).value as? String ?? "").contains("Simmer for 25 minutes"))
        let source = scrolledTo("recipe-source", app: app)
        XCTAssertTrue((source.value as? String ?? "").isEmpty || source.value as? String == "https://example.com/recipe", "a photo import has no link")
        cancelSheet(app)

        openImport(app, viaShortcut: false)
        type("example.com/about/no-recipe", into: "recipe-import-link", in: app)
        press("recipe-import-link-go", in: app)
        XCTAssertTrue(displayedText("recipe-import-error", in: app).contains("No recipe found"))
        attachScreenshot(named: "Recipe Import 12 No recipe found", app: app)
        press("recipe-import-empty-recipe", in: app)
        _ = scrolledTo("recipe-empty", app: app)
        cancelSheet(app)
    }

    /// A recipe made by hand keeps a typed method and link; a link that
    /// isn't a web link disables Save.
    @MainActor
    func testHandMadeRecipeMethodAndLink() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        #if os(macOS)
        app.typeKey("n", modifierFlags: [.command, .shift])
        #else
        pressToolbarButton("add-recipe", label: "New Recipe", in: app)
        #endif
        type("1", into: "recipe-servings", in: app)
        #if os(macOS)
        type("Garlic toast", into: "recipe-name", in: app)
        #else
        // Return closes the keyboard, as in RecipeTests.
        type("Garlic toast\n", into: "recipe-name", in: app)
        #endif
        press(scrolledTo("recipe-add-ingredient", app: app), app: app)
        press("ingredient-food-Olive oil", in: app)
        press("entry-save", in: app)
        _ = element("recipe-ingredient-Olive oil", in: app)
        attachScreenshot(named: "Recipe Import 13 Empty method and source", app: app)

        type("Toast the bread and drizzle with the oil.", into: scrolledTo("recipe-method", app: app).identifier, in: app)
        type("not a link", into: scrolledTo("recipe-source", app: app).identifier, in: app)
        _ = scrolledTo("recipe-source-invalid", app: app)
        XCTAssertFalse(element("recipe-save", in: app).isEnabled, "Save is enabled with an invalid link")
        attachScreenshot(named: "Recipe Import 14 Invalid link", app: app)

        clearAndType("example.com/toast", into: "recipe-source", app: app)
        _ = scrolledTo("recipe-source-open", app: app)
        press("recipe-save", in: app)
        openForEditing("Garlic toast", app: app)
        XCTAssertEqual(scrolledTo("recipe-method", app: app).value as? String, "Toast the bread and drizzle with the oil.")
        XCTAssertEqual(scrolledTo("recipe-source", app: app).value as? String, "https://example.com/toast")
        cancelSheet(app)
    }

    /// The import screens in dark mode, for the PR's evidence.
    @MainActor
    func testEvidenceDarkModeScreenshots() {
        let app = launch(appearance: "dark")
        select(section: "foods", title: "Foods", in: app)
        openImport(app, viaShortcut: false)
        attachScreenshot(named: "Dark Recipe Import sheet", app: app)
        #if os(macOS)
        type(link, into: "recipe-import-link", in: app)
        press("recipe-import-link-go", in: app)
        #else
        // Return imports (`onSubmit`) and closes the keyboard, so it can't
        // push the iPad sheet up while the test scrolls.
        type(link + "\n", into: "recipe-import-link", in: app)
        #endif
        _ = element("recipe-import-notice", in: app)
        attachScreenshot(named: "Dark Recipe Import editor", app: app)
        // With five unmatched lines the iPad sheet is over five screens
        // long, more than one scroll's drags, so stop at the method first.
        _ = scrolledTo("recipe-method", app: app)
        _ = scrolledTo("recipe-source", app: app)
        attachScreenshot(named: "Dark Recipe Import method and source", app: app)
        cancelSheet(app)
    }

    // MARK: Helpers

    /// ⌥⇧⌘N or File > Import Recipe… on macOS; the Foods toolbar on iOS.
    @MainActor
    private func openImport(_ app: XCUIApplication, viaShortcut: Bool) {
        #if os(macOS)
        if viaShortcut {
            app.typeKey("n", modifierFlags: [.command, .shift, .option])
        } else {
            app.menuBars.menuBarItems["File"].click()
            let item = app.menuBars.menuItems["Import Recipe…"]
            XCTAssertTrue(item.waitForExistence(timeout: 10), "File > Import Recipe… missing")
            item.click()
        }
        #else
        pressToolbarButton("import-recipe", label: "Import Recipe", in: app)
        let item = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "import-recipe-link-or-photos", "From a Link or Photos…")).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Import Recipe > From a Link or Photos… missing")
        press(item)
        #endif
        _ = element("recipe-import-link", in: app)
    }

    /// The element, scrolled into view in the sheet's form on iOS. macOS
    /// scrolls in `press` (`reveal`).
    @MainActor
    private func scrolledTo(_ identifier: String, app: XCUIApplication, direction: ScrollDirectionChoice = .down) -> XCUIElement {
        #if os(iOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        // The sheet's own form: on iPad the Foods list stays on screen
        // behind the sheet, so the first list isn't the form. Drag in its
        // left margin: an imported method fills a tall text field, which
        // takes a drag that starts in it.
        let editor = app.descendants(matching: .any).matching(identifier: "recipe-form").firstMatch
        let form = editor.exists ? editor : app.descendants(matching: .any).matching(identifier: "recipe-import-form").firstMatch
        if form.exists {
            scroll(to: target, in: form, direction: direction == .down ? .down : .up, x: 0.02)
        }
        #endif
        return element(identifier, in: app)
    }

    enum ScrollDirectionChoice { case down, up }

    @MainActor
    private func press(_ element: XCUIElement, app: XCUIApplication) {
        waitUntilSettled(element)
        press(element)
    }

    /// Replaces a text field's contents.
    @MainActor
    private func clearAndType(_ text: String, into identifier: String, app: XCUIApplication) {
        let field = element(identifier, in: app)
        press(field)
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeText(text)
        #else
        let current = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
        #endif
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
        _ = element("recipe-name", in: app)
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
}
