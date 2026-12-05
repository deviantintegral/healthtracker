import XCTest

/// The Add Food sheet's actions (issue #86): picking a food is its job, so
/// Scan Label isn't its default button, and it's offered where the list has
/// nothing to pick ("No Foods", and a search with no results). Uses the
/// stubbed scanner (`-stub-label-scanner`). On macOS, Return in the search
/// field must not start a scan.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR shows
/// these screenshots.
final class AddFoodTests: XCTestCase {
    private let yogurt = "Greek yogurt, plain 2%"
    private let scannedFood = "Pineapple Passion Mango Cocktail"
    /// Matches none of the seeded foods and no reference food.
    private let noMatch = "Qzxjv"

    override func setUp() {
        continueAfterFailure = false
    }

    /// With the quick-logging foods: the sheet's layout, Return in the
    /// search field on macOS, and the no-results Scan Label opening the
    /// scan.
    @MainActor
    func testAddFoodWithFoodsAndNoResults() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-stub-label-scanner", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        _ = element("entry-favorite-\(yogurt)", in: app)
        _ = element("entry-scan-label", in: app)
        attachScreenshot(named: "Add Food 1 with foods, light", app: app)

        #if os(macOS)
        // Return in the search field doesn't start a scan.
        search("yogurt", in: app)
        _ = element("entry-food-\(yogurt)", in: app)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "capture-use-sample").firstMatch.waitToExist(timeout: 3), "Return in the search field started a scan")
        _ = element("entry-food-\(yogurt)", in: app)
        #endif

        search(noMatch, in: app)
        let scan = element("entry-no-results-scan-label", in: app)
        attachScreenshot(named: "Add Food 2 no results, light", app: app)
        waitUntilSettled(scan)
        press(scan)
        _ = element("capture-use-sample", in: app)
    }

    /// With no foods: "No Foods" offers Scan Label, and a scan from a search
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
        let emptyScan = element("entry-empty-scan-label", in: app)
        attachScreenshot(named: "Add Food 3 no foods, dark", app: app)
        waitUntilSettled(emptyScan)
        press(emptyScan)
        _ = element("capture-use-sample", in: app)
        closeScanSheet(app)

        // No results: the scan's food goes to its amount and is logged.
        search(noMatch, in: app)
        let scan = element("entry-no-results-scan-label", in: app)
        attachScreenshot(named: "Add Food 4 no results, dark", app: app)
        waitUntilSettled(scan)
        press(scan)
        press("capture-use-sample", in: app)
        XCTAssertEqual(element("food-name", in: app).value as? String, scannedFood)
        press("food-save", in: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        _ = element("entry-row-\(scannedFood)", in: app)
        attachScreenshot(named: "Add Food 5 scanned food logged, dark", app: app)
    }

    // MARK: Helpers

    /// Cancels the Scan Label sheet, leaving Add Food open.
    @MainActor
    private func closeScanSheet(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        press(app.navigationBars["Scan Label"].buttons["Cancel"].firstMatch)
        #endif
        let sample = app.descendants(matching: .any).matching(identifier: "capture-use-sample").firstMatch
        XCTAssertTrue(sample.waitToDisappear(timeout: 10), "The scan sheet didn't close")
    }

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
        #if os(macOS)
        press(field)
        app.typeKey("a", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        #else
        if (field.value(forKey: "hasKeyboardFocus") as? Bool) != true {
            field.tap()
        }
        if let current = field.value as? String, !current.isEmpty, current != (field.placeholderValue ?? "") {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        #endif
        field.typeText(text)
    }
}
