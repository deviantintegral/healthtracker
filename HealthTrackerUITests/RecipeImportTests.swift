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
    }

    @MainActor
    private func launch(appearance: String) -> XCUIApplication {
        // UIKit's animations off (iOS): opening Import Recipe soon after
        // Foods appears stalled for 60 s on CI's iPhones with them on (#288).
        launchApp(arguments: ["-seed-recipes", "YES", "-stub-label-scanner", "YES", "-ui-appearance", appearance, "-ui-animations", "NO"])
    }

    /// Imports the sample page by link, uses a line's suggested food,
    /// removes the lines left over at once, saves, and reopens the recipe
    /// with its method (with the line that has no amount) and link.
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
        XCTAssertTrue(displayedText("recipe-import-notice", in: app).contains("“Salt and pepper, to taste” has no amount"), "the notice doesn't say where the salt went")

        // The lentils' suggestion is the user's own food, and the line's
        // cup fits it: one press adds it.
        let use = scrolledTo("recipe-unmatched-use-1 cup lentils, rinsed", app: app)
        XCTAssertTrue(use.label.contains("Use Lentils, cooked"), "the suggestion is \(use.label)")
        XCTAssertFalse(element("recipe-save", in: app).isEnabled, "Save is enabled with unmatched lines")
        attachScreenshot(named: "Recipe Import 03 Pre-filled editor", app: app)
        press(use, app: app)
        XCTAssertTrue(use.waitToDisappear(timeout: 10), "the line still needs a food")
        XCTAssertFalse(element("recipe-save", in: app).isEnabled, "Save is enabled with unmatched lines")
        attachScreenshot(named: "Recipe Import 04 After using a suggestion", app: app)

        // The onion's suggestion is a reference food that isn't weighed by
        // the onion, so it asks for the amount.
        let useOnion = scrolledTo("recipe-unmatched-use-1 onion, finely chopped", app: app, direction: .up)
        XCTAssertTrue(useOnion.label.contains("Use Onion"), "the suggestion is \(useOnion.label)")
        let onions = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "recipe-ingredient-Onion")).firstMatch
        XCTAssertFalse(onions.exists)
        press(useOnion, app: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        XCTAssertTrue(useOnion.waitToDisappear(timeout: 10), "the onion still needs a food")

        // Remove All asks first, then the lines left are gone.
        press(scrolledTo("recipe-unmatched-remove-all", app: app, direction: .up), app: app)
        let confirm = removeLinesButton(in: app)
        XCTAssertTrue(confirm.waitToExist(timeout: 10), "Remove All didn't ask")
        attachScreenshot(named: "Recipe Import 05 Remove All asks", app: app)
        press(confirm)
        let footer = app.descendants(matching: .any).matching(identifier: "recipe-unmatched-footer").firstMatch
        XCTAssertTrue(footer.waitToDisappear(timeout: 10), "unmatched lines remain")
        XCTAssertTrue(element("recipe-save", in: app).wait(for: \.isEnabled, toEqual: true, timeout: 10), "Save is disabled after resolving every line")
        _ = scrolledTo("recipe-ingredient-Lentils, cooked", app: app)
        XCTAssertTrue(onions.exists, "the suggested onion isn't an ingredient")
        attachScreenshot(named: "Recipe Import 06 Every line resolved", app: app)

        // The method and link came along, and the line with no amount is at
        // the method's end.
        let method = scrolledTo("recipe-method", app: app)
        XCTAssertTrue((method.value as? String ?? "").contains("Heat the oil"), "the method wasn't imported")
        XCTAssertTrue((method.value as? String ?? "").hasSuffix("Also: Salt and pepper, to taste"), "the line with no amount isn't in the method")
        XCTAssertEqual(scrolledTo("recipe-source", app: app).value as? String, link)
        _ = scrolledTo("recipe-source-open", app: app)
        attachScreenshot(named: "Recipe Import 07 Method and source", app: app)

        press("recipe-save", in: app)
        #if os(iOS)
        // The foods the import added can push the recipe below the fold.
        scroll(to: app.descendants(matching: .any).matching(identifier: "food-row-\(soup)").firstMatch, in: app)
        #endif
        _ = element("food-row-\(soup)", in: app)
        attachScreenshot(named: "Recipe Import 08 Saved recipe", app: app)

        // Reopening shows the same method and link.
        openForEditing(soup, app: app)
        XCTAssertTrue((scrolledTo("recipe-method", app: app).value as? String ?? "").contains("Heat the oil"))
        XCTAssertEqual(scrolledTo("recipe-source", app: app).value as? String, link)
        cancelSheet(app)
    }

    /// Reads the sample photos; the unsure garlic line needs a food, the
    /// lentils get theirs from the picker, and the method comes from the
    /// photos' text. Then a page with no recipe.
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
        // Choose Food… for the lentils: the picker starts with the line's
        // food words and the amount with its "1 cup". It resolves one line,
        // so it goes back to the editor by itself.
        press(scrolledTo("recipe-unmatched-1 cup lentils, rinsed", app: app), app: app)
        let lentils = element("ingredient-food-Lentils, cooked", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "ingredient-picker-done").firstMatch.exists, "the picker for one line has Done")
        attachScreenshot(named: "Recipe Import 11b Picker for an unmatched line", app: app)
        press(lentils)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Recipe Import 11c Amount from the line", app: app)
        press("entry-save", in: app)
        _ = scrolledTo("recipe-ingredient-Lentils, cooked", app: app)
        XCTAssertTrue((scrolledTo("recipe-method", app: app).value as? String ?? "").contains("Simmer for 25 minutes"))
        let source = scrolledTo("recipe-source", app: app)
        XCTAssertTrue((source.value as? String ?? "").isEmpty || source.value as? String == "https://example.com/recipe", "a photo import has no link")
        cancelSheet(app, discarding: true)

        openImport(app, viaShortcut: false)
        type("example.com/about/no-recipe", into: "recipe-import-link", in: app)
        // A link typed in: Cancel asks before discarding it (plan 72).
        keepEditingAfterCancel(app)
        XCTAssertEqual(element("recipe-import-link", in: app).value as? String, "example.com/about/no-recipe", "Keep Editing lost the link")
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
        #if os(macOS)
        type("Garlic toast", into: "recipe-name", in: app)
        #else
        // Return closes the keyboard, as in RecipeTests.
        type("Garlic toast\n", into: "recipe-name", in: app)
        #endif
        press(scrolledTo("recipe-add-ingredient", app: app), app: app)
        press("ingredient-food-Olive oil", in: app)
        press("entry-save", in: app)
        press("ingredient-picker-done", in: app)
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
        captureSuggestions(app, name: "Dark Recipe Import")
        // The iPad sheet can be several screens long, more than one
        // scroll's drags, so stop at the method first.
        _ = scrolledTo("recipe-method", app: app)
        _ = scrolledTo("recipe-source", app: app)
        attachScreenshot(named: "Dark Recipe Import method and source", app: app)
        cancelSheet(app, discarding: true)
    }

    #if os(iOS)
    /// The lines that need a food at an accessibility text size.
    @MainActor
    func testEvidenceSuggestionsWithAccessibilityText() {
        let app = launchApp(arguments: [
            "-seed-recipes", "YES", "-stub-label-scanner", "YES", "-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        select(section: "foods", title: "Foods", in: app)
        openImport(app, viaShortcut: false)
        type(link + "\n", into: "recipe-import-link", in: app)
        _ = element("recipe-import-notice", in: app)
        captureSuggestions(app, name: "Accessibility text Recipe Import")
        cancelSheet(app, discarding: true)
    }
    #endif

    // MARK: Helpers

    /// Screenshots of the lines that need a food, with a suggestion that
    /// has an amount, and of Remove All's question, which removes them.
    @MainActor
    private func captureSuggestions(_ app: XCUIApplication, name: String) {
        let use = scrolledTo("recipe-unmatched-use-1 cup lentils, rinsed", app: app)
        #if os(macOS)
        reveal(use)
        #endif
        attachScreenshot(named: "\(name) suggestions", app: app)
        press(scrolledTo("recipe-unmatched-remove-all", app: app, direction: .up), app: app)
        let confirm = removeLinesButton(in: app)
        XCTAssertTrue(confirm.waitToExist(timeout: 10), "Remove All didn't ask")
        attachScreenshot(named: "\(name) Remove All asks", app: app)
        press(confirm)
    }

    /// Remove All's Remove Lines button. iOS can drop an identifier in a
    /// dialog.
    @MainActor
    private func removeLinesButton(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "confirm-remove-unmatched", "Remove Lines")).firstMatch
    }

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

    /// Cancel. `discarding`: the editor holds unsaved work (an import, or
    /// an edit), so Cancel asks first and the test discards it.
    @MainActor
    private func cancelSheet(_ app: XCUIApplication, discarding: Bool = false) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        if discarding { discardChanges(app) }
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 30), "the sheet didn't close")
        #else
        let cancel = app.navigationBars.buttons["Cancel"].firstMatch
        press(cancel)
        if discarding { discardChanges(app) }
        // Wait out the sheet's dismissal: a tap while it slides away (on a
        // tab, say) is lost.
        XCTAssertTrue(cancel.waitToDisappear(timeout: 10), "the sheet didn't close")
        #endif
    }

    /// Presses Cancel, checks it asks, and answers Keep Editing (or closes
    /// the question where iOS shows it as a popover without that button).
    @MainActor
    private func keepEditingAfterCancel(_ app: XCUIApplication) {
        #if os(macOS)
        // The link field is focused, and its own Escape handling can take
        // the key first, so press the sheet's Cancel.
        press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #endif
        let discard = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "discard-changes", "Discard Changes")).firstMatch
        XCTAssertTrue(discard.waitToExist(timeout: 10), "Cancel didn't ask before discarding the link")
        let keep = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "keep-editing", "Keep Editing")).firstMatch
        if keep.exists && keep.isHittable {
            press(keep)
        } else {
            closeDialogWithoutAnswering(in: app)
        }
        XCTAssertTrue(discard.waitToDisappear(timeout: 10), "The question didn't close")
    }

    /// Answers Cancel's "Discard …?" question (plan 72) with Discard
    /// Changes.
    @MainActor
    private func discardChanges(_ app: XCUIApplication) {
        let discard = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "discard-changes", "Discard Changes")).firstMatch
        XCTAssertTrue(discard.waitToExist(timeout: 10), "Cancel didn't ask before discarding")
        press(discard)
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

