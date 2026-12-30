import XCTest
#if os(iOS)
import UIKit
#endif

/// Foods, read first: a food or recipe's details, Log… to today, the iOS
/// toolbar's menus, and a search that covers every food. The recipe seed
/// (`-seed-recipes`) has Tomato lentil soup, with a photo, a method and a
/// source, and Olive oil, which is also a Reference Food.
final class FoodDetailTests: XCTestCase {
    private let soup = "Tomato lentil soup"
    private let oil = "Olive oil"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        // The stub camera: the real one asks for access when Scan Food opens.
        launchApp(arguments: ["-seed-recipes", "YES", "-ui-appearance", "light", "-stub-label-scanner", "YES"] + extra)
    }

    /// Mac and iPad in regular width show the details in the inspector.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    /// One launch, in stages. Search comes last: on iPhone it hides the
    /// toolbar and the tab bar.
    @MainActor
    func testDetailLogAndSearch() {
        let app = launch()
        select(section: "foods", title: "Foods", in: app)

        #if os(iOS)
        XCTContext.runActivity(named: "toolbarMenus") { _ in toolbarMenus(in: app) }
        #endif
        XCTContext.runActivity(named: "aTapOpensTheDetails") { _ in aTapOpensTheDetails(in: app) }
        XCTContext.runActivity(named: "logFromTheDetails") { _ in logFromTheDetails(in: app) }
        #if os(iOS)
        // iPhone only: see the function.
        if !hasInspector {
            XCTContext.runActivity(named: "shortcutsWorkOverTheDetails") { _ in shortcutsWorkOverTheDetails(in: app) }
        }
        #endif
        #if os(macOS)
        XCTContext.runActivity(named: "foodMenuLogsOneSelectedFood") { _ in foodMenuLogsOneSelectedFood(in: app) }
        #endif
        XCTContext.runActivity(named: "searchCoversAllFoods") { _ in searchCoversAllFoods(in: app) }
    }

    #if os(iOS)
    /// The + menu has every way to add a food or recipe, and the filter menu
    /// shows only favourites, or all foods again.
    @MainActor
    private func toolbarMenus(in app: XCUIApplication) {
        openFoodsAddMenu(in: app)
        for item in ["add-food", "add-recipe", "import-recipe-link-or-photos", "import-recipe-file"] {
            _ = foodsAddItem(item, in: app)
        }
        attachFullScreenshot(named: "Food detail 01 The + menu")
        press(foodsAddItem("add-recipe", in: app))
        _ = element("recipe-name", in: app)
        closeEditor(in: app)

        filterFoods(favourites: true, in: app)
        _ = element("foods-no-favorites", in: app)
        filterFoods(favourites: false, in: app)
        _ = element("food-row-\(soup)", in: app)
    }
    #endif

    #if os(iOS)
    /// With a food's details open, a hardware keyboard's shortcuts for new
    /// foods and recipes open their forms, from another tab too. The details
    /// close first: they cover the list that opens the forms.
    ///
    /// Not on iPad, where the details sit beside the list. A key sent there
    /// with `typeKey` leaves the simulator acting as if a hardware keyboard
    /// were attached, for every later test: number pads float over the form,
    /// and the first tap outside one only closes it (#449).
    @MainActor
    private func shortcutsWorkOverTheDetails(in app: XCUIApplication) {
        let requests: [(key: String, modifiers: XCUIElement.KeyModifierFlags, field: String, from: String?)] = [
            ("n", [.command, .control], "food-name", nil),
            ("n", [.command, .shift], "recipe-name", nil),
            ("o", [.command, .shift], "capture-cancel", nil),
            ("n", [.command, .shift, .option], "recipe-import-link", nil),
            ("n", [.command, .control], "food-name", "Today"),
        ]
        for request in requests {
            press("food-row-\(oil)", in: app)
            _ = element("inspector-title", in: app)
            if let tab = request.from { select(section: tab.lowercased(), title: tab, in: app) }
            app.typeKey(request.key, modifierFlags: request.modifiers)
            _ = element(request.field, in: app)
            press(app.buttons["Cancel"].firstMatch)
            XCTAssertTrue(waitUntilGone(request.field, in: app), "Cancel didn't close the form with \(request.field)")
            _ = element("food-row-\(oil)", in: app)
        }
    }
    #endif

    /// The recipe's details have its method and source; Edit opens the
    /// recipe editor, and Cancel goes back to the details.
    @MainActor
    private func aTapOpensTheDetails(in app: XCUIApplication) {
        attachScreenshot(named: "Food detail 02 Foods", app: app)
        press("food-row-\(soup)", in: app)
        XCTAssertEqual(displayedText("inspector-title", in: app), soup)
        XCTAssertFalse(recipeEditorMark(in: app).exists, "The recipe opened in its editor")
        attachScreenshot(named: "Food detail 03 Recipe", app: app)
        press(hasInspector ? "inspector-food-edit" : "food-detail-edit", in: app)
        XCTAssertTrue(recipeEditorMark(in: app).waitToExist(timeout: 30), "Edit didn't open the recipe editor")
        closeEditor(in: app)
        XCTAssertTrue(displayedText("food-detail-method", scrollingIn: app).hasPrefix("Heat the oil"), "The recipe's method isn't shown")
        attachScreenshot(named: "Food detail 04 Recipe method", app: app)
        _ = displayedText("food-detail-source", scrollingIn: app)
        attachScreenshot(named: "Food detail 05 Recipe source", app: app)
        closeFoodDetail(in: app)
    }

    /// Log… logs the amount to today's meal of the chosen type, as one
    /// undoable change.
    @MainActor
    private func logFromTheDetails(in app: XCUIApplication) {
        press("food-row-\(oil)", in: app)
        XCTAssertTrue(waitForText("Never logged", in: "inspector-food-logged", app: app))
        logShownFood(in: app)
        XCTAssertTrue(waitForText("Logged once", in: "inspector-food-logged", app: app), "Log… didn't log the food")
        #if os(iOS)
        XCTAssertEqual(displayedText("undo-banner", in: app), "Logged \(oil) to Dinner")
        waitForBannerAnimation()
        attachScreenshot(named: "Food detail 08 Logged", app: app)
        press("undo-banner-undo", in: app)
        #else
        app.typeKey("z", modifierFlags: .command)
        #endif
        XCTAssertTrue(waitForText("Never logged", in: "inspector-food-logged", app: app), "Undo didn't remove the logged food")

        // Again, to see it in today's log.
        logShownFood(in: app)
        XCTAssertTrue(waitForText("Logged once", in: "inspector-food-logged", app: app), "Log… didn't log the food again")
        select(section: "today", title: "Today", in: app)
        let entry = app.descendants(matching: .any).matching(identifier: "entry-row-\(oil)").firstMatch
        #if os(iOS)
        scroll(to: entry, in: app)
        #endif
        XCTAssertTrue(entry.waitToExist(timeout: 20), "Today doesn't show the logged food")
        // In Dinner, the meal chosen, not Lunch, the one for the time.
        XCTAssertEqual(displayedText("meal-energy-Dinner", in: app), "240 kcal", "The food isn't in Dinner")
        attachScreenshot(named: "Food detail 09 Today", app: app)
        select(section: "foods", title: "Foods", in: app)
        closeFoodDetail(in: app)
    }

    /// Log… in the details, then 2 of the food's tablespoons to Dinner.
    @MainActor
    private func logShownFood(in app: XCUIApplication) {
        press("food-detail-log", in: app)
        press("log-food-meal", in: app)
        #if os(macOS)
        let dinner = app.menuItems["Dinner"].firstMatch
        #else
        let dinner = app.buttons["Dinner"].firstMatch
        #endif
        XCTAssertTrue(dinner.waitToExist(timeout: 10), "No Dinner in the Meal picker")
        press(dinner)
        setAmount("2", in: app)
        attachScreenshot(named: "Food detail 07 Log…", app: app)
        press("entry-save", in: app)
        XCTAssertTrue(waitUntilGone("log-food-meal", in: app), "Log didn't close the sheet")
    }

    #if os(macOS)
    /// Food > Log… (⌘L) is for exactly one selected food.
    @MainActor
    private func foodMenuLogsOneSelectedFood(in app: XCUIApplication) {
        press("food-row-\(soup)", in: app)
        app.typeKey("l", modifierFlags: .command)
        _ = element("log-food-meal", in: app)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(waitUntilGone("log-food-meal", in: app), "Escape didn't close Log…")

        let lentils = element("food-row-Lentils, cooked", in: app)
        XCUIElement.perform(withKeyModifiers: .command) { lentils.click() }
        _ = element("inspector-multiple", in: app)
        app.menuBars.menuBarItems["Food"].click()
        let command = app.menuBars.menuItems["Log…"]
        XCTAssertTrue(command.waitToExist(timeout: 10), "Food > Log… missing")
        XCTAssertFalse(command.isEnabled, "Food > Log… is enabled with two foods selected")
        attachFullScreenshot(named: "Food detail 10 Food menu")
        app.typeKey(.escape, modifierFlags: [])
    }
    #endif

    /// The prompt, and on iOS the row before typing, say that a search
    /// covers all foods. The user's own come first, under My Foods.
    @MainActor
    private func searchCoversAllFoods(in app: XCUIApplication) {
        #if os(iOS)
        search("", in: app)
        // The count comes in once the catalogue has loaded.
        XCTAssertTrue(waitForText("+ Reference Foods", in: "foods-search-scope", app: app), "The scope row has no count")
        attachScreenshot(named: "Food detail 11 Search before typing", app: app)
        #endif
        XCTAssertEqual(app.searchFields.firstMatch.placeholderValue, "Search All Foods")
        search("olive oil", in: app)
        let reference = element("reference-foods-header", in: app)
        let own = element("my-foods-header", in: app)
        XCTAssertLessThan(own.frame.minY, reference.frame.minY, "My Foods isn't first")
        XCTAssertTrue(element("food-row-\(oil)", in: app).exists)
        XCTAssertFalse(exists("foods-search-scope", in: app), "The scope row stays while searching")
        attachScreenshot(named: "Food detail 12 Search results", app: app)
    }

    /// The details, Log…, the menus and search in light and dark, and a
    /// recipe's row and details with larger text. An evidence test: it only
    /// takes screenshots.
    @MainActor
    func testEvidenceFoodDetailScreens() {
        var app = launch()
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            select(section: "foods", title: "Foods", in: app)
            waitUntilSettled(element("food-row-\(soup)", in: app))
            attachScreenshot(named: "Detail evidence 1 Foods, \(appearance)", app: app)
            #if os(iOS)
            openFoodsAddMenu(in: app)
            _ = foodsAddItem("import-recipe-file", in: app)
            attachFullScreenshot(named: "Detail evidence 2 The + menu, \(appearance)")
            press(foodsAddItem("add-food", in: app))
            _ = element("food-name", in: app)
            press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
            XCTAssertTrue(waitUntilGone("food-name", in: app))
            press("foods-favorites-filter", in: app)
            let favourites = app.buttons.matching(NSPredicate(format: "label == 'Favourites'")).firstMatch
            XCTAssertTrue(favourites.waitToExist(timeout: 10))
            attachFullScreenshot(named: "Detail evidence 3 The filter menu, \(appearance)")
            press(favourites)
            _ = element("foods-no-favorites", in: app)
            attachScreenshot(named: "Detail evidence 4 Favourites only, \(appearance)", app: app)
            filterFoods(favourites: false, in: app)
            #endif

            press("food-row-\(soup)", in: app)
            _ = element("inspector-food-photo", in: app)
            attachScreenshot(named: "Detail evidence 5 Recipe, \(appearance)", app: app)
            _ = displayedText("food-detail-method", scrollingIn: app)
            attachScreenshot(named: "Detail evidence 6 Recipe method, \(appearance)", app: app)
            closeFoodDetail(in: app)

            press("food-row-\(oil)", in: app)
            _ = element("inspector-food-logged", in: app)
            attachScreenshot(named: "Detail evidence 7 Food without a photo, \(appearance)", app: app)
            press("food-detail-log", in: app)
            _ = element("log-food-meal", in: app)
            attachScreenshot(named: "Detail evidence 8 Log…, \(appearance)", app: app)
            press("log-food-cancel", in: app)
            XCTAssertTrue(waitUntilGone("log-food-meal", in: app))
            closeFoodDetail(in: app)
        }
        search("olive oil", in: app)
        _ = element("reference-foods-header", in: app)
        attachScreenshot(named: "Detail evidence 9 Search results, dark", app: app)

        #if os(iOS)
        // Larger text needs its launch argument.
        app.terminate()
        app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        select(section: "foods", title: "Foods", in: app)
        let row = app.descendants(matching: .any).matching(identifier: "food-row-\(soup)").firstMatch
        scroll(to: row, in: app)
        attachScreenshot(named: "Detail evidence 10 A recipe's row, larger text", app: app)
        press(row)
        _ = element("inspector-title", in: app)
        attachScreenshot(named: "Detail evidence 11 A recipe, larger text", app: app)
        #endif
    }

    // MARK: Helpers

    /// The text of a row in the details, scrolled to on iOS, whose forms
    /// load rows lazily. The inspector is the right-hand column.
    @MainActor
    private func displayedText(_ identifier: String, scrollingIn app: XCUIApplication) -> String {
        #if os(iOS)
        let row = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        scroll(to: row, in: app, x: hasInspector ? 0.85 : 0.5)
        #endif
        return displayedText(identifier, in: app)
    }

    /// What shows that the recipe editor is open. On iOS that is its Cancel
    /// button, not its Name field: in iPad's small sheet, a recipe's photo
    /// and rating leave Name below the edge, where the form doesn't load it.
    @MainActor
    private func recipeEditorMark(in app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        app.descendants(matching: .any).matching(identifier: "recipe-name").firstMatch
        #else
        app.navigationBars.buttons["Cancel"].firstMatch
        #endif
    }

    /// Cancels the recipe editor.
    @MainActor
    private func closeEditor(in app: XCUIApplication) {
        let mark = recipeEditorMark(in: app)
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        press(mark)
        #endif
        XCTAssertTrue(mark.waitToDisappear(timeout: 30), "Cancel didn't close the recipe editor")
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.waitToDisappear(timeout: 30)
    }

    /// Waits until the element's label or value contains `text`.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication) -> Bool {
        element(identifier, in: app).wait(for: \.[showing: text], toEqual: true, timeout: 10)
    }
}
