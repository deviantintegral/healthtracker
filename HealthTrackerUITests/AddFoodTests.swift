import XCTest

/// The Add Food sheet's actions (issue #86): picking a food is its job, so
/// Scan Label isn't its default button, and it's offered where the list has
/// nothing to pick ("No Foods", and a search with no results). Uses the
/// stubbed scanner (`-stub-label-scanner`). On macOS, Return in the search
/// field must not start a scan.
///
/// Plan 70: Add Food stays open after a log and confirms it with Undo,
/// Recent and Favourites rows log in one tap, the sheet says where it logs
/// to, its search says what it covers, and New Food is offered when
/// nothing matches. `-seed-empty-meals` logs today's breakfast (Greek
/// Yogurt, 175 g) and lunch (Chicken Caesar Salad); tests run at about
/// 12:30, so + adds a Lunch.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR shows
/// these screenshots.
final class AddFoodTests: XCTestCase {
    private let yogurt = "Greek yogurt, plain 2%"
    private let scannedFood = "Pineapple Passion Mango Cocktail"
    /// Matches none of the seeded foods and no reference food.
    private let noMatch = "Qzxjv"
    private let seededYogurt = "Greek Yogurt"
    private let salad = "Chicken Caesar Salad"
    private let salmon = "Salmon with Rice"

    override func setUp() {
        continueAfterFailure = false
    }

    /// With the quick-logging foods: the sheet's layout, Return in the
    /// search field on macOS, and the no-results Scan Food opening the
    /// scan.
    @MainActor
    func testAddFoodWithFoodsAndNoResults() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-stub-label-scanner", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        _ = element("entry-favorite-\(yogurt)", in: app)
        _ = element("entry-scan-food", in: app)
        attachScreenshot(named: "Add Food 1 with foods, light", app: app)

        #if os(macOS)
        // Return in the search field doesn't start a scan.
        search("yogurt", in: app)
        _ = element("entry-food-\(yogurt)", in: app)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "scan-skip").firstMatch.waitToExist(timeout: 3), "Return in the search field started a scan")
        _ = element("entry-food-\(yogurt)", in: app)
        #endif

        search(noMatch, in: app)
        let scan = element("entry-no-results-scan-food", in: app)
        attachScreenshot(named: "Add Food 2 no results, light", app: app)
        waitUntilSettled(scan)
        press(scan)
        _ = element("scan-skip", in: app)
        press("scan-skip", in: app)
        _ = element("capture-use-sample", in: app)
    }

    /// With no foods: "No Foods" offers Scan Food, and a scan from a search
    /// with no results goes on to the amount and is logged. Dark, and a
    /// larger Dynamic Type size on iOS.
    @MainActor
    func testScanFromTheEmptyStatesLogsTheFood() {
        var arguments = ["-stub-label-scanner", "YES", "-ui-appearance", "dark"]
        #if os(iOS)
        arguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"]
        #endif
        let app = launchApp(arguments: arguments)
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)

        // No foods: Scan Label opens the scan.
        let emptyScan = element("entry-empty-scan-food", in: app)
        attachScreenshot(named: "Add Food 3 no foods, dark", app: app)
        waitUntilSettled(emptyScan)
        press(emptyScan)
        _ = element("scan-skip", in: app)
        closeScanSheet(app)

        // No results: the scan's food goes to its amount and is logged.
        search(noMatch, in: app)
        let scan = element("entry-no-results-scan-food", in: app)
        attachScreenshot(named: "Add Food 4 no results, dark", app: app)
        waitUntilSettled(scan)
        press(scan)
        press("scan-skip", in: app)
        press("capture-use-sample", in: app)
        XCTAssertEqual(element("food-name", in: app).value as? String, scannedFood)
        press("food-save", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(scannedFood)", in: app)
        attachScreenshot(named: "Add Food 5 scanned food logged, dark", app: app)
    }

    /// A meal of several foods in one sheet, opened from a meal added with
    /// +: a log from the amount screen and one-tap logs from Recent all go
    /// into that one meal; the banner's Undo removes only the latest log;
    /// Cancel becomes Done.
    @MainActor
    func testLoggingSeveralFoodsInOneSheet() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        openNewMeal(app)
        // New Meal's Save goes straight on to Add Food for the meal.
        press("meal-save", in: app)
        assertDestination("Lunch · Today", in: app)
        _ = element("entry-cancel", in: app)

        // From the amount screen: back to the list, with the banner.
        press("entry-food-\(salmon)", in: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        XCTAssertTrue(element("add-food-logged", in: app).wait(for: \.[showing: "Logged \(salmon)"], toEqual: true, timeout: 10), "No banner for the logged salmon")
        _ = element("entry-done", in: app)
        XCTAssertFalse(exists("entry-cancel", in: app), "Cancel is still shown after a log")

        // One tap on a Recent row logs the amount it shows.
        let quickLog = element("entry-quick-log-\(seededYogurt)", in: app)
        XCTAssertEqual(quickLog.label, "Log 175 g of \(seededYogurt)")
        XCTAssertTrue(element("entry-recent-\(seededYogurt)", in: app)[showing: "175 g · 146 kcal"], "The Recent row doesn't show what it logs")
        waitUntilSettled(quickLog)
        press(quickLog)
        XCTAssertTrue(element("add-food-logged", in: app).wait(for: \.[showing: "Logged \(seededYogurt)"], toEqual: true, timeout: 10), "No banner for the quick log")

        // Undo removes only that log, and the banner goes.
        press("add-food-undo", in: app)
        XCTAssertTrue(waitUntilGone("add-food-logged", in: app), "The banner stayed after Undo")

        // Another quick log goes into the same meal.
        let saladLog = element("entry-quick-log-\(salad)", in: app)
        waitUntilSettled(saladLog)
        press(saladLog)
        XCTAssertTrue(element("add-food-logged", in: app).wait(for: \.[showing: "Logged \(salad)"], toEqual: true, timeout: 10), "No banner for the salad")
        #if os(iOS)
        // Another change ends the banner, so its Undo can't undo the
        // wrong thing. (On the Mac the star records on the sheet's own
        // undo manager, not the window's.)
        let star = app.descendants(matching: .any).matching(identifier: "entry-star-\(salmon)").firstMatch
        assertMinimumHitTarget(star)
        press(star)
        XCTAssertTrue(waitUntilGone("add-food-logged", in: app), "The banner stayed after another change")
        #endif

        press("entry-done", in: app)
        XCTAssertTrue(waitUntilGone("entry-done", in: app), "Done didn't close Add Food")
        // One new Lunch holds the salmon and the salad; the yogurt is only
        // at breakfast.
        _ = element("entry-row-\(salmon)", in: app)
        XCTAssertTrue(waitForCount(2, of: "entry-row-\(salad)", in: app), "The salad wasn't logged once more")
        XCTAssertTrue(waitForCount(1, of: "entry-row-\(seededYogurt)", in: app), "Undo didn't remove the quick-logged yogurt")
        XCTAssertTrue(waitForCount(2, of: "meal-actions-Lunch", in: app), "The sheet didn't log into one new Lunch")
    }

    /// The search says what it covers, a search shows My Foods then
    /// Reference Foods, and New Food from no results is named from the
    /// search and goes on to the amount.
    @MainActor
    func testSearchScopeAndNewFoodFromNoResults() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Dinner", in: app)
        assertDestination("Dinner · Today", in: app)

        // Before typing: every row shows its amount and energy, and the
        // last section says what a search covers, with the catalogue's
        // size once it's loaded.
        XCTAssertTrue(element("entry-food-\(salmon)", in: app)[showing: "1 plate · 400 g · 620 kcal"], "My Foods rows don't show their amount")
        let scope = element("entry-search-scope", in: app)
        XCTAssertTrue(scope.wait(for: \.[showing: "000+ Reference Foods from Health Canada, USDA and UK data."], toEqual: true, timeout: 20), "The scope footer is missing its count")

        // A search: My Foods, then Reference Foods.
        search("yogurt", in: app)
        XCTAssertEqual(app.searchFields.firstMatch.placeholderValue, "Search All Foods")
        let myFoods = app.descendants(matching: .any).matching(identifier: "my-foods-header").firstMatch
        let referenceFoods = app.descendants(matching: .any).matching(identifier: "reference-foods-header").firstMatch
        XCTAssertTrue(myFoods.waitToExist(timeout: 10), "No My Foods header in a search")
        XCTAssertTrue(referenceFoods.waitToExist(timeout: 20), "No Reference Foods header in a search")
        XCTAssertLessThan(myFoods.frame.minY, referenceFoods.frame.minY, "My Foods isn't above Reference Foods")
        _ = element("entry-food-\(seededYogurt)", in: app)

        // No results: New Food, named from the search, then its amount.
        search(noMatch, in: app)
        let newFood = element("entry-no-results-new-food", in: app)
        _ = element("entry-no-results-scan-food", in: app)
        waitUntilSettled(newFood)
        press(newFood)
        XCTAssertEqual(element("food-name", in: app).value as? String, noMatch)
        #if os(iOS)
        // The form loads its rows lazily, and on a smaller iPhone Energy is
        // below the first screen: scroll to it, as LoggingFlowTests does.
        scroll(
            to: app.descendants(matching: .any).matching(identifier: "food-energy").firstMatch,
            in: app.collectionViews.matching(identifier: "food-form").firstMatch
        )
        #endif
        type("150", into: "food-energy", in: app)
        press("food-save", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(noMatch)", in: app)
    }

    #if os(iOS)
    /// Deleting a logged food in the Log shows "Deleted …" with Undo,
    /// which brings it back. Left alone, the banner goes by itself and the
    /// food stays deleted.
    @MainActor
    func testDeletingALoggedFoodOffersUndo() {
        // Long enough to press Undo on a slow machine.
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light", "-banner-seconds", "20"])
        select(section: "log", title: "Log", in: app)
        deleteRow(seededYogurt, in: app)
        XCTAssertTrue(element("log-deleted", in: app).wait(for: \.[showing: "Deleted \(seededYogurt)"], toEqual: true, timeout: 10), "No Deleted banner")
        XCTAssertTrue(waitForCount(0, of: "entry-row-\(seededYogurt)", in: app), "The yogurt wasn't deleted")
        press("log-deleted-undo", in: app)
        _ = element("entry-row-\(seededYogurt)", in: app)
        XCTAssertTrue(waitUntilGone("log-deleted", in: app), "The banner stayed after Undo")

        deleteRow(seededYogurt, in: app)
        _ = element("log-deleted", in: app)
        XCTAssertTrue(waitUntilGone("log-deleted", in: app, timeout: 40), "The banner didn’t go by itself")
        XCTAssertTrue(waitForCount(0, of: "entry-row-\(seededYogurt)", in: app), "The yogurt came back with no Undo")
    }
    #endif

    /// Issue #305: a search lists my foods best match first, then
    /// favourites, then the most recently logged, not by name. The seed
    /// logged peanut butter at yesterday's lunch and the banana at
    /// breakfast, so "an" (inside both names) lists the peanut butter
    /// first. Issue #304's order of Reference Foods is tested in
    /// HealthCore; its screenshot is for the PR.
    @MainActor
    func testSearchListsMyFoodsBestMatchFirst() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        _ = element("entry-favorite-\(yogurt)", in: app)

        search("an", in: app)
        let peanutButter = element("entry-food-Natural peanut butter", in: app)
        let banana = element("entry-food-Banana", in: app)
        XCTAssertLessThan(peanutButter.frame.minY, banana.frame.minY, "The food logged last isn't listed first")

        // "Rolled oats" has a word starting with it. The others have it
        // inside a word: the favourite first, though the coffee was logged
        // later and sorts first by name.
        search("o", in: app)
        let oats = element("entry-food-Rolled oats", in: app)
        let favorite = element("entry-food-\(yogurt)", in: app)
        let coffee = element("entry-food-Coffee with 2% milk", in: app)
        XCTAssertLessThan(oats.frame.minY, favorite.frame.minY, "The closest name isn't listed first")
        XCTAssertLessThan(favorite.frame.minY, coffee.frame.minY, "The favourite isn't listed before other foods of the same match")
        attachScreenshot(named: "Add Food 11 my foods best match first", app: app)

        search("salmon", in: app)
        let reference = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "entry-reference-")).firstMatch
        XCTAssertTrue(reference.waitToExist(timeout: 20), "No Reference Foods for salmon")
        attachScreenshot(named: "Add Food 12 reference salmon", app: app)
    }

    /// For the PR: Add Food with its subtitle, detail lines, quick-log
    /// buttons and banner; the no-results view; and the Log's delete
    /// banner (iOS), in light and dark. An evidence test: it only takes
    /// screenshots.
    @MainActor
    func testEvidenceFasterAddFood() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        for appearance in ["light", "dark"] {
            // Before presenting the sheet: iOS doesn't restyle an open one.
            setAppearance(appearance, in: app)
            press("empty-meal-add-Dinner", in: app)
            let quickLog = element("entry-quick-log-\(seededYogurt)", in: app)
            attachScreenshot(named: "Add Food 6 subtitle, amounts and quick log, \(appearance)", app: app)
            waitUntilSettled(quickLog)
            press(quickLog)
            let undo = element("add-food-undo", in: app)
            waitForBannerAnimation()
            attachScreenshot(named: "Add Food 7 logged with Undo, \(appearance)", app: app)
            // Undo removes the Dinner again, for the next round.
            press(undo)
            search(noMatch, in: app)
            _ = element("entry-no-results-new-food", in: app)
            attachScreenshot(named: "Add Food 8 no results with New Food, \(appearance)", app: app)
            endSearch(in: app)
            press("entry-done", in: app)
            _ = waitUntilGone("entry-done", in: app)
            _ = element("empty-meal-add-Dinner", in: app)
            #if os(iOS)
            deleteRow(seededYogurt, in: app)
            // The banner slides in from the bottom: let it arrive first.
            waitUntilSettled(element("log-deleted-undo", in: app))
            attachScreenshot(named: "Log deleted food with Undo, \(appearance)", app: app)
            press("log-deleted-undo", in: app)
            _ = element("entry-row-\(seededYogurt)", in: app)
            #endif
        }
    }

    #if os(iOS)
    /// For the PR: the banner and the rows at an accessibility text size.
    @MainActor
    func testEvidenceAddFoodAtAnAccessibilitySize() {
        let app = launchApp(arguments: [
            "-seed-empty-meals", "YES", "-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        select(section: "log", title: "Log", in: app)
        let add = app.descendants(matching: .any).matching(identifier: "empty-meal-add-Dinner").firstMatch
        press(scroll(to: add, in: app))
        let quickLog = element("entry-quick-log-\(seededYogurt)", in: app)
        attachScreenshot(named: "Add Food 9 rows at an accessibility size", app: app)
        waitUntilSettled(quickLog)
        press(quickLog)
        _ = element("add-food-undo", in: app)
        waitForBannerAnimation()
        attachScreenshot(named: "Add Food 10 banner at an accessibility size", app: app)
    }
    #endif

    // MARK: Helpers

    /// Cancels the Scan Food sheet, leaving Add Food open.
    @MainActor
    private func closeScanSheet(_ app: XCUIApplication) {
        press("capture-cancel", in: app)
        let skip = app.descendants(matching: .any).matching(identifier: "scan-skip").firstMatch
        XCTAssertTrue(skip.waitToDisappear(timeout: 10), "The scan sheet didn't close")
    }
    /// Where Add Food logs to: its subtitle on iOS, its caption row on
    /// macOS.
    @MainActor
    private func assertDestination(_ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(macOS)
        XCTAssertEqual(displayedText("entry-destination", in: app, file: file, line: line), text, file: file, line: line)
        #else
        XCTAssertTrue(app.staticTexts[text].firstMatch.waitToExist(timeout: 10), "No \(text) subtitle", file: file, line: line)
        #endif
    }

    @MainActor
    private func openNewMeal(_ app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["New Meal"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "File > New Meal missing")
        item.click()
        #else
        chooseFromLogAddMenu("add-meal", in: app)
        #endif
        _ = element("meal-save", in: app)
    }

    #if os(iOS)
    /// Swipes a Log row and presses Delete.
    @MainActor
    private func deleteRow(_ food: String, in app: XCUIApplication) {
        let row = element("entry-row-\(food)", in: app)
        row.swipeLeft()
        let delete = app.buttons["Delete"].firstMatch
        if delete.waitToExist(timeout: 5) {
            press(delete)
        }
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
}
