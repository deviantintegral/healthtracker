#if os(iOS)
import XCTest

/// The screens people use every day at the largest accessibility text size
/// (AccessibilityXXXL), for looking at: a layout that holds here holds at the
/// smaller accessibility sizes too. My Goals and the Settings list are in
/// `SettingsTests.testEvidenceMyGoalsLargerText`.
///
/// Evidence tests only: they assert nothing beyond reaching each screen.
/// Light only, because layout doesn't change with the colour scheme. iOS
/// only: the Mac has no such text sizes.
final class LargerTextTests: XCTestCase {
    private let juice = "Pineapple Passion Mango Cocktail"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Yesterday's Meal Actions menu, Log Meal Again's banner, today with
    /// that one meal logged and the rest empty, and yesterday's whole Log.
    @MainActor
    func testEvidenceLog() {
        let app = launch(["-seed-sample-data", "YES"])
        showYesterdaysLog(in: app)
        press("meal-actions-Breakfast", in: app)
        let again = element("meal-log-again", in: app)
        waitUntilSettled(again)
        attach("Meal Actions menu", app: app)
        press(again)
        _ = element("log-again-confirmation", in: app)
        waitForBannerAnimation()
        attach("Log Again banner", app: app)
        press("log-again-show-today", in: app)
        XCTAssertTrue(found("log-again-confirmation", in: app).waitToDisappear(timeout: 10), "The banner stayed after Show Today")
        attachPages(named: "Log today", of: app, upTo: 4)

        // The Log's tab also scrolls it back to the top.
        showYesterdaysLog(in: app)
        _ = element("meal-actions-Breakfast", in: app)
        attachPages(named: "Log", of: app, upTo: 6)
    }

    /// Add Food with a favourite, a quick log's Undo banner, a search, and
    /// the amount screen of a food with a named serving.
    @MainActor
    func testEvidenceAddFoodAndAmount() {
        let app = launch(["-seed-sample-data", "YES"])
        select(section: "foods", title: "Foods", in: app)
        press(scroll(to: found("food-row-Banana", in: app), in: app, x: margin))
        press("food-detail-favorite", in: app)
        closeFoodDetail(in: app)

        select(section: "log", title: "Log", in: app)
        chooseFromLogAddMenu("log-add-food", in: app)
        _ = element("entry-favorite-Banana", in: app)
        attachPages(named: "Add Food", of: app, upTo: 4)
        scroll(to: found("entry-favorite-Banana", in: app), in: app, direction: .up, maxDrags: 16, x: margin)
        press("entry-quick-log-Banana", in: app)
        _ = element("add-food-undo", in: app)
        waitForBannerAnimation()
        attach("Add Food Undo banner", app: app)
        press("add-food-undo", in: app)

        search("banana", in: app)
        let result = element("entry-food-Banana", in: app)
        // Reference Foods come a moment later; their rows are under the
        // keyboard, so there's no element to wait for.
        sleep(2)
        attach("Add Food search with the keyboard", app: app)
        // Return puts the keyboard away and keeps the results.
        app.typeText("\n")
        waitUntilSettled(result)
        attachPages(named: "Add Food search", of: app, upTo: 3)
        scroll(to: result, in: app, direction: .up, x: margin)
        press(result)

        _ = element("entry-amount", in: app)
        attachPages(named: "Amount", of: app, upTo: 5)
        let unit = found("amount-unit", in: app)
        scroll(to: unit, in: app, direction: .up, x: margin)
        // Low in the row, which can be partly under the navigation bar.
        unit.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        let grams = app.buttons["grams (g)"].firstMatch
        XCTAssertTrue(grams.waitToExist(timeout: 10), "The Unit menu didn't open")
        waitUntilSettled(grams)
        attach("Amount Unit menu", app: app)
    }

    /// Foods with To Review, a food's details and form, and Check Label.
    @MainActor
    func testEvidenceFoods() {
        let app = launch(["-seed-pending-scans", "YES", "-stub-label-scanner", "YES", "-barcode-region", "CA"])
        select(section: "foods", title: "Foods", in: app)
        // The seeded almond butter check clears itself at launch.
        XCTAssertTrue(element("pending-scans-header", in: app).wait(for: \.[showing: "(3)"], toEqual: true, timeout: 30), "The matching label check stayed")
        attachPages(named: "Foods with To Review", of: app, upTo: 4)

        // The tab scrolls the list back to the top.
        select(section: "foods", title: "Foods", in: app)
        press(scroll(to: found("pending-scan-Label check: Peanut Butter", in: app), in: app, x: margin))
        let form = element("correction-form", in: app)
        attachPages(named: "Check Label", of: form, upTo: 4)
        // The two outcomes, below every nutrient the scan didn't read.
        scroll(to: found("correction-dismiss", in: app), in: form, maxDrags: 30, x: margin)
        attach("Check Label outcomes", app: app)
        press("correction-close", in: app)
        XCTAssertTrue(found("correction-form", in: app).waitToDisappear(timeout: 10), "Check Label didn't close")

        press(scroll(to: found("food-row-Peanut Butter", in: app), in: app, x: margin))
        _ = element("inspector-title", in: app)
        attachPages(named: "Food details", of: app, upTo: 5)
        press("food-detail-edit", in: app)
        _ = element("food-name", in: app)
        attachPages(named: "Edit Food", of: element("food-form", in: app), upTo: 10)
    }

    /// A stubbed scan's review, with its flagged brand and energy.
    @MainActor
    func testEvidenceScanReview() {
        let app = launch(["-stub-label-scanner", "YES"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        press(scroll(to: found("capture-use-sample", in: app), in: app, x: margin))
        press("pending-scan-\(juice)", in: app)
        _ = element("values-to-check", in: app)
        let form = element("food-form", in: app)
        attachPages(named: "Scan review", of: form, upTo: 10)
        scroll(to: found("food-more-nutrients", in: app), in: form, maxDrags: 20, x: margin)
        attach("Scan review More Nutrients", app: app)
    }

    /// Weight with its goal header and history, Log Weight, and Trends'
    /// Weight card with the goal.
    @MainActor
    func testEvidenceWeight() {
        let app = launch(["-seed-weight-goal", "full", "-bodyWeightUnit", "kg"])
        select(section: "weight", title: "Weight", in: app)
        _ = element("weight.goalHeader", in: app)
        attachPages(named: "Weight", of: app, upTo: 3)
        select(section: "trends", title: "Trends", in: app)
        _ = element("trends-weight-chart", in: app)
        attachPages(named: "Trends with a goal", of: app, upTo: 3)
        select(section: "weight", title: "Weight", in: app)
        press("add-weight", in: app)
        XCTAssertTrue(waitForKeyboardFocus("weight-value", in: app), "Weight isn't focused")
        // Drags start above the number pad.
        attachPages(named: "Log Weight", of: app, upTo: 2, from: 0.55)
    }

    /// Trends: each range's Weight card, Year and Month to the bottom, and
    /// a chosen day in Macros.
    @MainActor
    func testEvidenceTrends() {
        let app = launch(["-seed-trends", "YES"])
        select(section: "trends", title: "Trends", in: app)
        _ = element("trends-weight-chart", in: app)
        for range in ["Week", "6 Months", "Year", "All", "Month"] {
            scroll(to: found("trends-range", in: app), in: app, direction: .up, x: margin)
            press(app.buttons[range].firstMatch)
            _ = element("trends-weight-chart", in: app)
            attachPages(named: "Trends \(range)", of: app, upTo: ["Year", "Month"].contains(range) ? 8 : 2)
        }
        let macros = scroll(to: found("trends-macros-chart", in: app), in: app, direction: .up, x: margin)
        macros.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.6)).tap()
        scroll(to: element("trends-macros-selection", in: app), in: app, direction: .up, x: margin)
        attach("Trends chosen day", app: app)
    }

    // MARK: Helpers

    /// Where to drag, as a fraction of the width: beside the rows, so a drag
    /// never starts in a text field, on a chart or on a control.
    private let margin: CGFloat = 0.02

    @MainActor
    private func launch(_ arguments: [String]) -> XCUIApplication {
        launchApp(arguments: arguments + [
            "-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
    }

    /// The pause lets the tab change finish: a tap on Previous Day right
    /// after it was once lost, and the Log stayed on today.
    @MainActor
    private func showYesterdaysLog(in app: XCUIApplication) {
        select(section: "log", title: "Log", in: app)
        sleep(1)
        press(app.buttons["Previous Day"].firstMatch)
    }

    @MainActor
    private func found(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func attach(_ name: String, app: XCUIApplication) {
        attachScreenshot(named: "\(name) at the largest text size", app: app)
    }

    /// Screenshots `container` from where it is to its end, a drag at a
    /// time and at most `limit`, as "<name> 1", "<name> 2"… It has reached
    /// its end when a drag no longer changes the screen. Drags start `from`
    /// down the container.
    @MainActor
    private func attachPages(named name: String, of container: XCUIElement, upTo limit: Int, from start: CGFloat = 0.8) {
        var previous: Data?
        for page in 1...limit {
            if page > 1 {
                container.coordinate(withNormalizedOffset: CGVector(dx: margin, dy: start)).press(
                    forDuration: 0.05,
                    thenDragTo: container.coordinate(withNormalizedOffset: CGVector(dx: margin, dy: 0.2)),
                    withVelocity: .slow, thenHoldForDuration: 0.2
                )
            }
            // Pushes, sheets and the scroll indicator aren't in the
            // accessibility tree's frames: give them time to finish.
            sleep(1)
            let screenshot = XCUIScreen.main.screenshot()
            let data = screenshot.pngRepresentation
            if data == previous { return }
            previous = data
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = "\(name) \(page) at the largest text size (\(Self.platformName))"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
#endif
