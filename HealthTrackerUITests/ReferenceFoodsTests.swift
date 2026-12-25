import XCTest
#if os(iOS)
import UIKit
#endif

/// Reference foods from the bundled catalogue, with the quick-logging seed
/// (`-seed-quick-logging`) as the user's own foods. The locale is en_CA
/// (`launchApp`), so the Canadian Nutrient File ranks first. Searches Foods,
/// opens reference details (in the inspector on the Mac and iPad, a
/// sheet on iPhone: a CNF apple, and a CoFID apple with its fibre
/// note), adds one to My Foods and checks its Source row, logs USDA flour
/// by the cup from Add Food, opens Food Data Sources, searches for a
/// mixed dish (pizza), and finds and copies an FNDDS stir-fry ("USDA
/// Survey"). On macOS it also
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
    private let cofidAppleName = "Apples, eating, raw, flesh and skin"
    private let usdaFlour = "fdc:168894"
    private let usdaFlourName = "Wheat flour, white, all-purpose, enriched, bleached"
    private let cnfPizza = "cnf:7654"
    private let fnddsAlmondChicken = "fndds:27445250"
    private let fnddsStirFry = "fndds:27445110"
    private let fnddsStirFryName = "Chicken or turkey and vegetables including carrots, broccoli, and/or dark-green leafy; no potatoes, soy-based sauce"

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

        // 1. Add Food in today's empty Lunch finds USDA flour, which opens at
        // 100 g (364 kcal); 1 of its "1 cup" unit (125 g) at 364 kcal per
        // 100 g logs 455 kcal.
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        search("all-purpose flour bleached enriched", in: app)
        attachScreenshot(named: "Reference 05 Add Food search", app: app)
        press("entry-reference-\(usdaFlour)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "100")
        chooseUnit("1 cup (125 g)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "1")
        attachScreenshot(named: "Reference 06 Flour by the cup", app: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(usdaFlourName)", in: app)
        attachScreenshot(named: "Reference 07 Log with reference flour", app: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(shownValue("today-food", app: app), "\u{2212}455 kcal")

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
        // CoFID has no portions, so its row stays per 100 g.
        XCTAssertTrue(
            element("reference-row-\(cofidApple)", in: app).wait(for: \.[showing: "51 kcal per 100 g"], toEqual: true, timeout: 10),
            "the UK apple's row doesn't show its energy per 100 g"
        )
        open(element("reference-row-\(cofidApple)", in: app))
        _ = element(detailName, in: app)
        _ = scrolledTo("reference-excludes-fibre", in: app, x: detailX)
        attachScreenshot(named: "Reference 02 UK apple detail", app: app)
        // The copy carries the fibre note too. (Moved here from the
        // dark-mode evidence test, which only takes screenshots.)
        addShownReference(cofidAppleName, app: app)
        _ = scrolledTo("food-source-excludes-fibre", in: app)
        cancelSheet(app)

        // 5. The CNF apple's detail; the copy's editor has its Source
        // row.
        search("apple raw with skin", in: app)
        // Its row shows the energy of one apple: 52 kcal per 100 g, for
        // the source's 182 g medium fruit (issue #307).
        XCTAssertTrue(
            element("reference-row-\(cnfApple)", in: app).wait(for: \.[showing: "95 kcal per 1 medium fruit (182 g)"], toEqual: true, timeout: 10),
            "the Canadian apple's row doesn't show the energy of one apple"
        )
        open(element("reference-row-\(cnfApple)", in: app))
        XCTAssertTrue(waitForDetail(cnfAppleName, app: app), "the detail doesn't show \(cnfAppleName)")
        attachScreenshot(named: "Reference 03 Canadian apple detail", app: app)
        addShownReference(cnfAppleName, app: app)
        _ = scrolledTo("food-source", in: app)
        let source = displayedText("food-source", in: app)
        XCTAssertTrue(source.contains("Canadian Nutrient File, Health Canada, 2026 · food code 1696"), "Source row reads “\(source)”")
        attachScreenshot(named: "Reference 04 Copied food with its Source row", app: app)
        cancelSheet(app)
        // The copy replaces the reference row.
        _ = element("food-row-\(cnfAppleName)", in: app)
        XCTAssertTrue(waitForCount(0, of: "reference-row-\(cnfApple)", in: app), "the copied reference food is still listed")

        // 6. Mixed dishes ship too: "pizza" finds CNF's frozen pizzas first.
        search("pizza", in: app)
        _ = element("reference-row-\(cnfPizza)", in: app)
        attachScreenshot(named: "Reference 12 Foods search for pizza", app: app)

        // 7. Dishes as eaten come from FNDDS, tagged USDA Survey: "chicken
        // stir fry" finds CNF's stir fry, then FNDDS's stir-fry dishes.
        search("chicken stir fry", in: app)
        _ = element("reference-row-cnf:6770", in: app)
        _ = element("reference-row-\(fnddsAlmondChicken)", in: app)
        attachScreenshot(named: "Reference 13 Foods search for chicken stir fry", app: app)

        // 8. An FNDDS dish's detail lists its household portions; Add to My
        // Foods credits FNDDS with the food code in the Source row.
        search("chicken turkey vegetables including carrots no potatoes soy", in: app)
        open(element("reference-row-\(fnddsStirFry)", in: app))
        XCTAssertTrue(waitForDetail(fnddsStirFryName, app: app), "the detail doesn't show \(fnddsStirFryName)")
        attachScreenshot(named: "Reference 14 FNDDS stir-fry detail", app: app)
        addShownReference(fnddsStirFryName, app: app)
        _ = scrolledTo("food-source", in: app)
        let surveySource = displayedText("food-source", in: app)
        XCTAssertTrue(
            surveySource.contains("USDA FoodData Central, Survey (FNDDS) · food code 27445110"),
            "Source row reads “\(surveySource)”"
        )
        attachScreenshot(named: "Reference 15 Copied FNDDS food with its Source row", app: app)
        cancelSheet(app)
    }

    /// The reference screens in dark mode, for the PR's evidence. An
    /// evidence test: it only takes screenshots.
    @MainActor
    func testEvidenceDarkModeScreenshots() {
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
        _ = scrolledTo("reference-excludes-fibre", in: app, x: detailX)
        attachScreenshot(named: "Dark UK apple detail", app: app)
        addShownReference(cofidAppleName, app: app)
        _ = scrolledTo("food-source-excludes-fibre", in: app)
        attachScreenshot(named: "Dark copied food with its Source row", app: app)
        cancelSheet(app)
    }

    #if os(iOS)
    /// Foods shown first at launch (as when iOS restores the window to it)
    /// shows its search field on iPhone, and still does after another tab.
    /// It used to start collapsed under the navigation bar until the list
    /// was pulled down.
    @MainActor
    func testFoodsFirstAtLaunchShowsItsSearchField() throws {
        try XCTSkipIf(UIDevice.current.userInterfaceIdiom != .phone, "iPad searches from the toolbar")
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-start-section", "foods"])
        _ = element("food-row-Apple", in: app)
        XCTAssertTrue(app.searchFields.firstMatch.waitToExist(timeout: 10), "no search field on Foods at launch")
        select(section: "today", title: "Today", in: app)
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-Apple", in: app)
        XCTAssertTrue(app.searchFields.firstMatch.waitToExist(timeout: 10), "no search field on Foods after Today")
    }
    #endif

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

    /// Closes the Food Data Sources window on macOS, and Settings on iOS.
    @MainActor
    private func closeFoodDataSources(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows["Food Data Sources"].waitToDisappear(timeout: 10), "the window didn't close")
        #else
        // Back to About, back to the list, then Done.
        closeSettings(in: app)
        #endif
    }

    /// The element, after scrolling the frontmost form to it on iOS: a form
    /// loads its rows lazily, so on iPad's shorter sheets rows below the
    /// fold (such as Carbohydrate's fibre note) aren't in the accessibility
    /// tree until shown. macOS forms aren't lazy, so it only waits there.
    @MainActor
    private func scrolledTo(_ identifier: String, in app: XCUIApplication, x: CGFloat = 0.5, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        #if !os(macOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        _ = target.waitToExist(timeout: 1)
        scroll(to: target, in: app, maxDrags: 8, x: x)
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

    /// Mac and iPad in regular width show a reference food's details in
    /// the inspector; iPhone in a sheet.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    /// The element naming the reference food whose details are shown.
    @MainActor
    private var detailName: String {
        hasInspector ? "inspector-title" : "reference-detail-name"
    }

    /// Where to drag to scroll the details: the inspector column is on the
    /// right.
    @MainActor
    private var detailX: CGFloat {
        hasInspector ? 0.85 : 0.5
    }

    /// Waits until the details show `name`.
    @MainActor
    private func waitForDetail(_ name: String, app: XCUIApplication) -> Bool {
        element(detailName, in: app).wait(for: \.[showing: name], toEqual: true, timeout: 10)
    }

    /// Add to My Foods from the details of `name`, then opens the copy's
    /// editor. The inspector selects the copy, whose Edit… opens it. The
    /// sheet (iPhone) closes on the list, with the copy selected.
    @MainActor
    private func addShownReference(_ name: String, app: XCUIApplication) {
        if hasInspector {
            #if !os(macOS)
            // Add to My Foods is the inspector's first row. On a short iPad
            // (iPad mini) the scroll down to a note takes it off the lazy
            // list: scroll back up to it.
            let add = app.descendants(matching: .any).matching(identifier: "inspector-reference-add").firstMatch
            scroll(to: add, in: app, direction: .up, maxDrags: 8, x: detailX)
            #endif
            press("inspector-reference-add", in: app)
            press("inspector-food-edit", in: app)
        } else {
            press("reference-add", in: app)
            let copy = element("food-row-\(name)", in: app)
            XCTAssertFalse(
                app.descendants(matching: .any).matching(identifier: "food-name").firstMatch.exists,
                "Add to My Foods opened the editor"
            )
            XCTAssertTrue(copy.wait(for: \.isSelected, toEqual: true, timeout: 10), "Add to My Foods didn't select the copy")
            openContextMenu(of: copy)
            let edit = app.buttons["Edit…"].firstMatch
            XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit… missing for \(name)")
            press(edit)
        }
    }

    /// Closes the reference details: the sheet's Done, or nothing for the
    /// inspector, which stays.
    @MainActor
    private func closeDetail(_ app: XCUIApplication) {
        guard !hasInspector else { return }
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

    /// Help > Food Data Sources on macOS; Settings > About on iOS.
    @MainActor
    private func openFoodDataSources(_ app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["Help"].click()
        let item = app.menuBars.menuItems["Food Data Sources"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Help > Food Data Sources missing")
        item.click()
        #else
        openSettings("about", in: app)
        let form = element("settings-form", in: app)
        let link = app.descendants(matching: .any)["settings-food-data-sources"].firstMatch
        scroll(to: link, in: form, maxDrags: 10)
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
