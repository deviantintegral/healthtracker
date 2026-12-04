import XCTest

/// Reference foods from the bundled catalogue, with the quick-logging seed
/// (`-seed-quick-logging`) as the user's own foods. The locale is en_CA
/// (`launchApp`), so the Canadian Nutrient File ranks first. Searches Foods,
/// opens reference details (a CNF apple, and a CoFID apple with its fibre
/// note), adds one to My Foods and checks its Source row, logs USDA flour
/// by the cup from Add Food, and opens Food Data Sources. On macOS it also
/// uses Food > Add to My Foods, ⌥⌘K, undo and Help > Food Data Sources.
///
/// The IDs come from the committed `ReferenceFoods.json`; regenerating it
/// with new source releases may change them.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from these screenshots in order.
final class ReferenceFoodsTests: XCTestCase {
    private let cnfApple = "cnf:1696"
    private let cnfAppleName = "Apple, raw, with skin"
    private let cofidApple = "cofid:14-319"
    private let usdaFlour = "fdc:168894"
    private let usdaFlourName = "Wheat flour, white, all-purpose, enriched, bleached"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(appearance: String) -> XCUIApplication {
        launchApp(arguments: ["-seed-quick-logging", "YES", "-ui-appearance", appearance])
    }

    @MainActor
    func testSearchAddLogAndCredits() {
        let app = launch(appearance: "light")

        // 1. Add Food finds USDA flour; 1 cup (125 g) at 364 kcal per 100 g
        // logs 455 kcal.
        select(section: "log", title: "Log", in: app)
        openNewMeal(app)
        press("meal-save", in: app)
        press("add-entry", in: app)
        search("all-purpose flour bleached enriched", in: app)
        attachScreenshot(named: "Reference 05 Add Food search", app: app)
        press("entry-reference-\(usdaFlour)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Reference 06 Flour by the cup", app: app)
        press("entry-save", in: app)
        _ = element("entry-row-\(usdaFlourName)", in: app)
        attachScreenshot(named: "Reference 07 Log with reference flour", app: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(shownValue("today-food", app: app), "455 kcal")

        #if os(macOS)
        // One undo removes both the entry and the copy.
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-\(usdaFlourName)", in: app)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForCount(0, of: "entry-row-\(usdaFlourName)", in: app), "undo didn't remove the entry")
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-Apple", in: app)
        XCTAssertTrue(waitForCount(0, of: "food-row-\(usdaFlourName)", in: app), "undo didn't remove the copied flour")
        #endif

        // 2. Food Data Sources credits each source.
        openFoodDataSources(app)
        _ = element("food-data-source-cnf", in: app)
        #if os(macOS)
        // On iOS the later sources are below the fold.
        _ = element("food-data-source-fdc", in: app)
        #endif
        attachFoodDataSourcesScreenshot(named: "Reference 08 Food Data Sources", app: app)
        closeFoodDataSources(app)

        // 3. Searching Foods for "apple" shows the user's Apple, then
        // reference foods with their source tags, Canada first. Last,
        // because searching on iPhone hides the tab bar.
        select(section: "foods", title: "Foods", in: app)
        search("apple", in: app)
        _ = element("food-row-Apple", in: app)
        _ = element("reference-row-cnf:1487", in: app)
        attachScreenshot(named: "Reference 01 Foods search for apple", app: app)

        // 4. A CoFID apple's detail notes that UK carbohydrate excludes fibre.
        search("apples eating raw", in: app)
        open(element("reference-row-\(cofidApple)", in: app))
        _ = element("reference-detail-name", in: app)
        _ = scrolledTo("reference-excludes-fibre", in: app)
        attachScreenshot(named: "Reference 02 UK apple detail", app: app)
        closeDetail(app)

        // 5. The CNF apple's detail; Add to My Foods opens the new food with
        // its Source row.
        search("apple raw with skin", in: app)
        open(element("reference-row-\(cnfApple)", in: app))
        XCTAssertEqual(displayedText("reference-detail-name", in: app), cnfAppleName)
        attachScreenshot(named: "Reference 03 Canadian apple detail", app: app)
        press("reference-add", in: app)
        _ = scrolledTo("food-source", in: app)
        let source = displayedText("food-source", in: app)
        XCTAssertTrue(source.contains("Canadian Nutrient File, Health Canada, 2026 · food code 1696"), "Source row reads “\(source)”")
        attachScreenshot(named: "Reference 04 Copied food with its Source row", app: app)
        cancelSheet(app)
        // The copy replaces the reference row.
        _ = element("food-row-\(cnfAppleName)", in: app)
        XCTAssertTrue(waitForCount(0, of: "reference-row-\(cnfApple)", in: app), "the copied reference food is still listed")
    }

    /// The reference screens in dark mode, for the PR's evidence.
    @MainActor
    func testDarkModeScreenshots() {
        let app = launch(appearance: "dark")
        openFoodDataSources(app)
        _ = element("food-data-source-cnf", in: app)
        attachFoodDataSourcesScreenshot(named: "Dark Food Data Sources", app: app)
        closeFoodDataSources(app)

        select(section: "foods", title: "Foods", in: app)
        search("apple", in: app)
        _ = element("reference-row-cnf:1487", in: app)
        attachScreenshot(named: "Dark Foods search for apple", app: app)
        search("apples eating raw", in: app)
        open(element("reference-row-\(cofidApple)", in: app))
        _ = scrolledTo("reference-excludes-fibre", in: app)
        attachScreenshot(named: "Dark UK apple detail", app: app)
        press("reference-add", in: app)
        _ = scrolledTo("food-source-excludes-fibre", in: app)
        attachScreenshot(named: "Dark copied food with its Source row", app: app)
        cancelSheet(app)
    }

    #if os(macOS)
    /// Food > Add to My Foods and ⌥⌘K act on the selected reference row,
    /// are disabled without one, and undo.
    @MainActor
    func testMacAddToMyFoodsCommand() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        search("apple raw with skin", in: app)

        // Nothing selected: the item is disabled.
        app.menuBars.menuBarItems["Food"].click()
        let item = app.menuBars.menuItems["Add to My Foods"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Food > Add to My Foods missing")
        XCTAssertFalse(item.isEnabled, "Add to My Foods is enabled with nothing selected")
        app.typeKey(.escape, modifierFlags: [])

        // The menu item copies the selected reference food.
        press("reference-row-\(cnfApple)", in: app)
        app.menuBars.menuBarItems["Food"].click()
        XCTAssertTrue(item.waitToExist(timeout: 10))
        XCTAssertTrue(item.isEnabled, "Add to My Foods is disabled with a reference food selected")
        attachScreen(named: "Reference 09 Food menu")
        item.click()
        _ = element("food-row-\(cnfAppleName)", in: app)

        // ⌥⌘K does the same, and ⌘Z undoes it.
        let fuji = "Apple, Fuji, raw, with skin"
        press("reference-row-cnf:7218", in: app)
        app.typeKey("k", modifierFlags: [.command, .option])
        _ = element("food-row-\(fuji)", in: app)
        // The search field keeps the keyboard focus after a row is clicked,
        // and Undo there undoes typing. Tab moves focus to the list, whose
        // Undo is the window's.
        app.typeKey(.tab, modifierFlags: [])
        app.menuBars.menuBarItems["Edit"].click()
        let undo = visibleMenuItem(startingWith: "Undo", in: app)
        XCTAssertTrue(undo.exists, "Edit > Undo missing")
        // The screenshot shows "Undo Add to My Foods"; XCTest reads the item's
        // title as plain "Undo", so the result is checked instead.
        attachScreen(named: "Reference 10 Undo Add to My Foods")
        undo.click()
        XCTAssertTrue(waitForCount(0, of: "food-row-\(fuji)", in: app), "undo didn't remove the copy")
        _ = element("reference-row-cnf:7218", in: app)

        // Help > Food Data Sources (no shortcut, by design).
        app.menuBars.menuBarItems["Help"].click()
        let help = app.menuBars.menuItems["Food Data Sources"]
        XCTAssertTrue(help.waitToExist(timeout: 10), "Help > Food Data Sources missing")
        attachScreen(named: "Reference 11 Help menu")
        app.typeKey(.escape, modifierFlags: [])
    }
    #endif

    // MARK: Helpers

    /// Replaces the search field's text with `text`.
    @MainActor
    private func search(_ text: String, in app: XCUIApplication) {
        let field = app.searchFields.firstMatch
        #if os(iOS)
        // On iPad the field can sit behind a Search button in the toolbar.
        if !field.waitToExist(timeout: 5) {
            let button = app.buttons.matching(NSPredicate(format: "label == %@ OR identifier == %@", "Search", "Search")).firstMatch
            if button.exists { button.tap() }
        }
        #endif
        XCTAssertTrue(field.waitToExist(timeout: 10), "no search field")
        #if os(iOS)
        // Still focused from the last search, the cursor is at the end; a
        // tap could move it.
        if (field.value(forKey: "hasKeyboardFocus") as? Bool) != true {
            field.tap()
        }
        #else
        press(field)
        #endif
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        #else
        // Delete what's there rather than tapping Clear: an emptied search
        // collapses back into the iPad's Search button.
        if let current = field.value as? String, !current.isEmpty, current != (field.placeholderValue ?? "") {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        #endif
        field.typeText(text)
    }

    /// Closes the Food Data Sources window on macOS, and Settings on iOS.
    @MainActor
    private func closeFoodDataSources(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Food Data Sources"].waitToDisappear(timeout: 10), "the window didn't close")
        #else
        // Back to Settings, then Done.
        press(app.navigationBars.buttons.firstMatch)
        press(app.navigationBars.buttons["Done"].firstMatch)
        XCTAssertTrue(app.descendants(matching: .any)["settings-form"].waitToDisappear(timeout: 10), "Settings didn't close")
        #endif
    }

    /// The element, after scrolling the frontmost form to it on iOS: a form
    /// loads its rows lazily, so on iPad's shorter sheets rows below the
    /// fold (such as Carbohydrate's fibre note) aren't in the accessibility
    /// tree until shown. macOS forms aren't lazy, so it only waits there.
    @MainActor
    private func scrolledTo(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        #if !os(macOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        for _ in 0..<8 where !(target.waitToExist(timeout: 1) && target.isHittable) {
            app.swipeUp()
        }
        #endif
        return element(identifier, in: app, file: file, line: line)
    }

    /// Opens a list row: a tap on iOS, a double-click on macOS.
    @MainActor
    private func open(_ row: XCUIElement) {
        #if os(macOS)
        row.doubleClick()
        #else
        row.tap()
        #endif
    }

    @MainActor
    private func closeDetail(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "the detail didn't close")
        #else
        press(app.navigationBars.buttons["Done"].firstMatch)
        #endif
    }

    @MainActor
    private func cancelSheet(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "the sheet didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #endif
    }

    /// File > New Meal on macOS (the toolbar button sometimes doesn't
    /// present its sheet there, issue #34); the toolbar on iOS.
    @MainActor
    private func openNewMeal(_ app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["New Meal"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "File > New Meal missing")
        item.click()
        #else
        press("add-meal", in: app)
        #endif
    }

    /// Help > Food Data Sources on macOS; Settings > About on iOS.
    @MainActor
    private func openFoodDataSources(_ app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["Help"].click()
        let item = app.menuBars.menuItems["Food Data Sources"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Help > Food Data Sources missing")
        item.click()
        #else
        if !app.descendants(matching: .any)["open-settings"].firstMatch.waitToExist(timeout: 10) {
            select(section: "today", title: "Today", in: app)
        }
        press("open-settings", in: app)
        let form = element("settings-form", in: app)
        let link = app.descendants(matching: .any)["settings-food-data-sources"].firstMatch
        for _ in 0..<10 where !(link.exists && link.isHittable) {
            form.swipeUp()
        }
        press("settings-food-data-sources", in: app)
        #endif
    }

    /// The Food Data Sources window on macOS (not the main window), the
    /// screen on iOS.
    @MainActor
    private func attachFoodDataSourcesScreenshot(named name: String, app: XCUIApplication) {
        #if os(macOS)
        let window = app.windows["Food Data Sources"].firstMatch
        XCTAssertTrue(window.waitToExist(timeout: 10), "no Food Data Sources window")
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
        #else
        attachScreenshot(named: name, app: app)
        #endif
    }

    #if os(macOS)
    /// The open menu's item whose title starts with `prefix`. A closed
    /// menu's items can match a plain query too, with stale titles.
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

    /// A whole-screen screenshot, so an open menu is included.
    @MainActor
    private func attachScreen(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    #endif

    /// A `LabeledContent` value's text. iOS reads the row's label with it
    /// ("Food, 455 kcal"), so keep what follows the last ", ".
    @MainActor
    private func shownValue(_ identifier: String, app: XCUIApplication) -> String {
        let text = displayedText(identifier, in: app)
        guard let range = text.range(of: ", ", options: .backwards) else { return text }
        return String(text[range.upperBound...])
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
}
