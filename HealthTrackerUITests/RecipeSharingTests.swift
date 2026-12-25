import XCTest
#if os(iOS)
import UIKit
#endif

/// Sharing a recipe as a `.htrecipe` file and importing one back.
///
/// `-ui-test-backups YES` makes Share write the file into a temporary
/// folder, and Import Recipe File… read the newest `.htrecipe` from it,
/// because UI tests can't drive the share sheet or the open panel (checked
/// by hand). `-open-recipe` hands the app a file at launch through the
/// handler Finder and Files use. `-seed-nested-recipe` seeds a taco soup
/// that contains a taco seasoning recipe.
final class RecipeSharingTests: XCTestCase {
    private static let folderArguments = ["-ui-test-backups", "YES"]

    override func setUp() {
        continueAfterFailure = false
    }

    /// Shares the nested recipe and opens the file while the user still has
    /// it: Open Your Recipe opens theirs and imports nothing. Then deletes
    /// it and its inner recipe, imports the file, and checks both come back
    /// with the same energy per serving. Importing once more adds a second
    /// recipe under the next free name. On macOS, Undo then removes them
    /// again, one import at a time.
    @MainActor
    func testShareDeleteImportAndUndo() {
        let app = launchApp(arguments: Self.folderArguments + ["-seed-nested-recipe", "YES", "-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)
        let outer = "Taco soup"
        let inner = "Taco seasoning"
        let before = displayedText("food-row-\(outer)", in: app)
        XCTAssertTrue(before.contains("Recipe · 4 servings"), "The seeded recipe's row is \(before)")
        let energy = energyPerServing(in: before)
        XCTAssertNotNil(energy, "No energy per serving in \(before)")

        // Share writes the recipe, and the recipe it contains, to one file.
        chooseFromContextMenu("Share…", onRow: outer, app: app)

        // The user already has it: open theirs instead of importing.
        importRecipeFile(app)
        XCTAssertTrue(displayedText("import-recipe-name-in-use", in: app).contains("You already have a recipe named \(outer)"))
        XCTAssertEqual(element("import-recipe-name", in: app).value as? String, "\(outer) 2", "the name isn't the next free one")
        attachScreenshot(named: "Share 00 Review of a recipe you have", app: app)
        press("import-recipe-open-existing", in: app)
        XCTAssertEqual(element("recipe-name", in: app).value as? String, outer, "Open Your Recipe didn't open the recipe")
        attachScreenshot(named: "Share 00b Your recipe opened", app: app)
        closeEditor(app)
        waitForReviewToClose(app)
        XCTAssertFalse(rowExists("\(outer) 2", app: app), "Open Your Recipe imported the file")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "food-row-\(inner)").count, 1, "Open Your Recipe imported the file")

        // Delete both, the outer recipe first so the inner one can go.
        delete(outer, app: app)
        waitForRowToGo(outer, app: app)
        delete(inner, app: app)
        waitForRowToGo(inner, app: app)

        importRecipeFile(app)
        let review = element("recipe-import-review", in: app)
        #if os(iOS)
        // The shared recipe is listed last, below the fold on the iPad's
        // shorter sheet.
        scroll(to: app.descendants(matching: .any).matching(identifier: "import-recipe-row-\(outer)").firstMatch, in: review)
        #endif
        _ = element("import-recipe-row-\(inner)", in: app)
        _ = element("import-recipe-row-\(outer)", in: app)
        #if os(iOS)
        scroll(to: app.descendants(matching: .any).matching(identifier: "import-recipe-name").firstMatch, in: review, direction: .up)
        #endif
        XCTAssertEqual(element("import-recipe-name", in: app).value as? String, outer, "The review doesn't name the recipe")
        XCTAssertFalse(app.buttons.matching(identifier: "import-recipe-open-existing").firstMatch.exists, "The review offers a recipe the user doesn't have")
        let reviewed = shownValue(displayedText("import-recipe-energy", in: app))
        XCTAssertEqual(reviewed, energy, "The review shows a different energy per serving than the recipe had")
        attachScreenshot(named: "Share 01 Review of a nested recipe", app: app)

        press("import-recipe-confirm", in: app)
        waitForReviewToClose(app)
        let after = displayedText("food-row-\(outer)", in: app)
        XCTAssertEqual(energyPerServing(in: after), energy, "The imported recipe's energy per serving changed: \(after)")
        _ = element("food-row-\(inner)", in: app)
        attachScreenshot(named: "Share 02 Imported recipes", app: app)

        // Imported again, it takes the name the review suggests.
        importRecipeFile(app)
        XCTAssertEqual(element("import-recipe-name", in: app).value as? String, "\(outer) 2")
        press("import-recipe-confirm", in: app)
        waitForReviewToClose(app)
        _ = element("food-row-\(outer) 2", in: app)
        XCTAssertTrue(rowExists(outer, app: app), "Importing replaced the user's recipe")

        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        waitForRowToGo("\(outer) 2", app: app)
        XCTAssertTrue(rowExists(outer, app: app), "Undo removed the earlier import too")
        // One more removes both recipes of the first import.
        app.typeKey("z", modifierFlags: .command)
        waitForRowToGo(outer, app: app)
        waitForRowToGo(inner, app: app)
        #endif
    }

    /// A backup renamed `.htrecipe` is told apart by what it holds, and the
    /// message points to Restore from Backup….
    @MainActor
    func testOpeningABackupAsARecipeSaysToRestoreIt() {
        let app = launchApp(arguments: Self.folderArguments + ["-open-recipe", "backup"])
        let message = refusalMessage(containing: "Restore from Backup", app: app)
        XCTAssertTrue(message.waitToExist(timeout: 30), "The message doesn't point to Restore from Backup…")
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "recipe-import-review").firstMatch.exists,
            "A review opened for a backup"
        )
        attachScreenshot(named: "Share 03 Backup opened as a recipe", app: app)
        dismissMessage(app)
        XCTAssertTrue(message.waitToDisappear(timeout: 10), "The message stayed up")
    }

    /// A file that isn't a recipe gets a message that offers to choose
    /// another file, and Cancel closes it.
    @MainActor
    func testOpeningAFileThatIsNotARecipeOffersAnotherFile() {
        let app = launchApp(arguments: Self.folderArguments + ["-open-recipe", "not-a-recipe", "-ui-appearance", "light"])
        let message = refusalMessage(containing: "isn’t a HealthTracker recipe", app: app)
        XCTAssertTrue(message.waitToExist(timeout: 30), "No message for a file that isn't a recipe")
        // By its title: iOS drops an alert button's identifier.
        XCTAssertTrue(app.buttons["Choose Another File…"].firstMatch.waitToExist(timeout: 10), "The message doesn't offer another file")
        attachScreenshot(named: "Share 09 Refused file", app: app)
        dismissMessage(app)
        XCTAssertTrue(message.waitToDisappear(timeout: 10), "Cancel didn't close the message")
    }

    /// The sharing flow for the PR's evidence, with the recipes still in
    /// Foods: the review with its same-name note and food matches (light
    /// and dark), Share in the context menu and the editor, and the
    /// imported recipe selected in Foods.
    @MainActor
    func testEvidenceSharingFlow() {
        let app = launchApp(arguments: Self.folderArguments + ["-seed-recipes", "YES", "-open-recipe", "sample", "-ui-appearance", "light"])
        let soup = "Tomato lentil soup"
        _ = element("recipe-import-review", in: app)
        _ = element("import-recipe-open-existing", in: app)
        attachScreenshot(named: "Share 04 Review, light", app: app)
        press("import-recipe-cancel", in: app)
        waitForReviewToClose(app)

        #if os(iOS)
        // An open sheet keeps the scheme it was presented with on iOS, so
        // open the review again after switching. iPad can fold the toolbar's
        // import menu into its More menu, which isn't worth driving here.
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        #else
        let isPad = false
        #endif
        if !isPad {
            setAppearance("dark", in: app)
            importRecipeFile(app)
            _ = element("recipe-import-review", in: app)
            attachScreenshot(named: "Share 05 Review, dark", app: app)
            press("import-recipe-cancel", in: app)
            waitForReviewToClose(app)
            setAppearance("light", in: app)
        }

        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-\(soup)", in: app)
        chooseFromContextMenu("Share…", onRow: soup, app: app, screenshot: "Share 06 Context menu with Share")

        openForEditing(soup, app: app)
        let share = element("share-recipe", in: app)
        #if os(macOS)
        // On the Mac, Share is a row at the end of the form.
        reveal(share)
        #endif
        attachScreenshot(named: "Share 07 Recipe editor with Share", app: app)
        closeEditor(app)

        // The file just written is the newest, so this imports a second
        // soup, "Tomato lentil soup 2", which ends up selected.
        importRecipeFile(app)
        _ = element("recipe-import-review", in: app)
        press("import-recipe-confirm", in: app)
        waitForReviewToClose(app)
        let imported = app.descendants(matching: .any).matching(identifier: "food-row-\(soup) 2").firstMatch
        #if os(iOS)
        scroll(to: imported, in: app)
        #endif
        XCTAssertTrue(imported.waitToExist(timeout: 10), "the recipe wasn't imported as \(soup) 2")
        attachScreenshot(named: "Share 08 Imported recipe selected in Foods", app: app)
    }


    // MARK: Helpers

    /// Opens a context menu on a Foods row and presses `title`.
    @MainActor
    private func chooseFromContextMenu(_ title: String, onRow name: String, app: XCUIApplication, screenshot: String? = nil) {
        let row = element("food-row-\(name)", in: app)
        #if os(macOS)
        row.rightClick()
        // The menu bar's Edit and File menus have items of the same names.
        let item = app.menuItems.matching(NSPredicate(format: "title == %@", title)).firstMatch
        #else
        row.press(forDuration: 1)
        let item = app.buttons[title].firstMatch
        #endif
        XCTAssertTrue(item.waitForExistence(timeout: 10), "\(title) missing from the menu for \(name)")
        if let screenshot {
            attachScreenshot(named: screenshot, app: app)
        }
        press(item)
    }

    /// Deletes a Foods row with its context menu's Delete. On macOS the Edit
    /// menu also has a Delete (`delete:`), enabled only while the list is
    /// first responder, so the match leaves that one out.
    @MainActor
    private func delete(_ name: String, app: XCUIApplication) {
        #if os(macOS)
        element("food-row-\(name)", in: app).rightClick()
        let item = app.menuItems.matching(NSPredicate(format: "title == %@ AND identifier != %@", "Delete", "delete:")).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Delete missing from the menu for \(name)")
        press(item)
        #else
        chooseFromContextMenu("Delete", onRow: name, app: app)
        #endif
    }

    /// Edit… from a Foods row's context menu.
    @MainActor
    private func openForEditing(_ name: String, app: XCUIApplication) {
        chooseFromContextMenu("Edit…", onRow: name, app: app)
        _ = element("recipe-name", in: app)
    }

    @MainActor
    private func closeEditor(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 30), "the editor didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "recipe-save").firstMatch.waitToDisappear(timeout: 10),
            "the editor didn't close"
        )
        #endif
    }

    /// File > Import Recipe File… (⌘O) on macOS; the Foods toolbar's import
    /// menu on iOS.
    @MainActor
    private func importRecipeFile(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("o", modifierFlags: .command)
        #else
        let fileItem = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "import-recipe-file", "Import Recipe File…")).firstMatch
        let menu = app.descendants(matching: .any).matching(identifier: "import-recipe").firstMatch
        if menu.waitToExist(timeout: 5) {
            press(menu)
        } else {
            // The toolbar folds its last buttons into the More menu, where
            // the import menu is a submenu.
            press(app.buttons.matching(identifier: "TopOverflowBarButtonItem").firstMatch)
            let submenu = app.buttons.matching(NSPredicate(format: "label == %@", "Import Recipe")).firstMatch
            XCTAssertTrue(submenu.waitForExistence(timeout: 10), "Import Recipe missing from the toolbar and its More menu")
            press(submenu)
        }
        XCTAssertTrue(fileItem.waitForExistence(timeout: 10), "Import Recipe File… missing from the import menu")
        press(fileItem)
        #endif
    }

    @MainActor
    private func rowExists(_ name: String, app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: "food-row-\(name)").firstMatch.exists
    }

    @MainActor
    private func waitForRowToGo(_ name: String, app: XCUIApplication) {
        let row = app.descendants(matching: .any).matching(identifier: "food-row-\(name)").firstMatch
        XCTAssertTrue(row.waitToDisappear(timeout: 30), "\(name) is still in Foods")
    }

    @MainActor
    private func waitForReviewToClose(_ app: XCUIApplication) {
        let review = app.descendants(matching: .any).matching(identifier: "recipe-import-review").firstMatch
        XCTAssertTrue(review.waitToDisappear(timeout: 30), "The review stayed open")
    }

    /// The text of the "Can’t Import Recipe" message that contains `text`.
    @MainActor
    private func refusalMessage(containing text: String, app: XCUIApplication) -> XCUIElement {
        // iOS exposes a static text's string as its label, macOS as its value.
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }

    @MainActor
    private func dismissMessage(_ app: XCUIApplication) {
        // OK, or Cancel when the message offers Choose Another File….
        let close = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", "OK", "Cancel")).firstMatch
        XCTAssertTrue(close.waitToExist(timeout: 10), "No OK or Cancel button on the message")
        press(close)
    }

    /// "116 kcal" from a Foods row's "Recipe · 4 servings · 116 kcal per serving".
    private func energyPerServing(in row: String) -> String? {
        guard let range = row.range(of: #"[\d,.]+ \w+(?= per serving)"#, options: .regularExpression) else { return nil }
        return String(row[range])
    }

    /// A `LabeledContent` value's text. iOS reads the row's label with it
    /// ("Energy, 140 kcal"), so keep what follows the last ", " (numbers
    /// group with a comma but no space, as in "1,850 kcal").
    private func shownValue(_ text: String) -> String {
        guard let range = text.range(of: ", ", options: .backwards) else { return text }
        return String(text[range.upperBound...])
    }
}
