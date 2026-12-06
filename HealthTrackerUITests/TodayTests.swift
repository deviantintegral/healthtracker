import XCTest

/// Today's summary (Calories Remaining or Over, and Active Energy) and
/// logging today's meals from its Meals section.
///
/// `-seed-empty-meals` logs today's breakfast (Greek Yogurt, 146 kcal) and
/// lunch (Chicken Caesar Salad, 470 kcal). `-seed-today-goal` and
/// `-seed-today-active` set today's goal and Active Energy.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class TodayTests: XCTestCase {
    private let dinnerFood = "Salmon with Rice"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Under the goal with activity, over the goal, and an empty day with
    /// no goal and no activity.
    @MainActor
    func testSummaryStates() {
        // 2,000 − 616 + 350.
        var app = launchToday(goal: 2000, active: 350)
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,734 kcal")
        XCTAssertEqual(element("today-remaining", in: app).label, "Calories Remaining")
        XCTAssertEqual(displayedText("today-active-energy", in: app), "350 kcal")
        XCTAssertTrue(mealRow("Breakfast", in: app).contains("146 kcal"))
        XCTAssertTrue(mealRow("Lunch", in: app).contains("470 kcal"))
        XCTAssertTrue(mealRow("Dinner", in: app).contains("Nothing logged"))
        attachScreenshot(named: "01 Today under the goal with activity", app: app)

        // 400 − 616: 216 over, shown as a positive amount.
        app.terminate()
        app = launchToday(goal: 400)
        XCTAssertEqual(displayedText("today-remaining", in: app), "216 kcal")
        XCTAssertEqual(element("today-remaining", in: app).label, "Calories Over")
        XCTAssertTrue(app.staticTexts["No activity data"].firstMatch.waitToExist(timeout: 10), "No activity data missing")
        attachScreenshot(named: "02 Today over the goal with no activity", app: app)

        // Nothing at all: Set a Goal instead of Remaining, every meal empty.
        app.terminate()
        app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "today", title: "Today", in: app)
        _ = element("today-set-goal", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "today-remaining").firstMatch.exists)
        XCTAssertTrue(app.staticTexts["No activity data"].firstMatch.waitToExist(timeout: 10), "No activity data missing")
        XCTAssertTrue(mealRow("Snack", in: app).contains("Nothing logged"))
        attachScreenshot(named: "03 Empty day with no goal", app: app)
    }

    /// Add Food on Today's Dinner saves a Dinner with the food, updates
    /// Today, shows in the Log, and (macOS) undoes in one step.
    @MainActor
    func testLogDinnerFromToday() {
        let app = launchToday(goal: 2000, active: 350)
        attachScreenshot(named: "04 Today before logging dinner", app: app)
        pressOnScreen("today-add-Dinner", in: app)
        _ = element("entry-food-\(dinnerFood)", in: app)
        attachScreenshot(named: "05 Add Food for Dinner from Today", app: app)
        press("entry-food-\(dinnerFood)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "06 Dinner amount", app: app)
        press("entry-save", in: app)

        XCTAssertTrue(waitFor(mealRowContains: "620 kcal", type: "Dinner", in: app), "Today's Dinner row didn't update")
        // 1,734 − 620.
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,114 kcal")
        attachScreenshot(named: "07 Today after logging dinner", app: app)

        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-\(dinnerFood)", in: app)
        _ = element("meal-actions-Dinner", in: app)
        XCTAssertFalse(exists("empty-meal-Dinner", in: app), "The Log still shows an empty Dinner")
        attachScreenshot(named: "08 Log with the new Dinner", app: app)

        #if os(macOS)
        // One undo removes the meal and its food.
        app.typeKey("z", modifierFlags: .command)
        let entry = app.descendants(matching: .any).matching(identifier: "entry-row-\(dinnerFood)").firstMatch
        XCTAssertTrue(entry.waitToDisappear(timeout: 10), "Undo left the dinner entry")
        _ = element("empty-meal-Dinner", in: app)
        XCTAssertFalse(exists("meal-actions-Dinner", in: app), "Undo left the Dinner meal behind")
        #endif
    }

    /// Cancelling Add Food from Today's Lunch saves nothing.
    @MainActor
    func testCancelAddFoodFromTodaySavesNothing() {
        let app = launchToday(goal: 2000, active: 350)
        pressOnScreen("today-add-Lunch", in: app)
        _ = element("entry-food-\(dinnerFood)", in: app)
        attachScreenshot(named: "Add Food from Today's Lunch", app: app)
        #if os(macOS)
        // Escape only leaves the search field, so press Cancel.
        press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "Add Food didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #endif
        XCTAssertTrue(mealRow("Lunch", in: app).contains("470 kcal"))
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,734 kcal")
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        XCTAssertFalse(exists("entry-row-\(dinnerFood)", in: app), "Cancelling added a food")
    }

    #if os(iOS)
    /// Today at an accessibility text size and in dark mode, for the PR.
    @MainActor
    func testEvidenceLargeTextAndDarkModeScreenshots() {
        var app = launchToday(goal: 2000, active: 350, extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,734 kcal")
        attachScreenshot(named: "Today at an accessibility text size", app: app)
        _ = onScreen("today-add-Dinner", in: app)
        attachScreenshot(named: "Today's Meals at an accessibility text size", app: app)

        app.terminate()
        app = launchToday(goal: 2000, active: 350, appearance: "dark")
        _ = element("today-remaining", in: app)
        attachScreenshot(named: "Today in dark mode", app: app)
    }
    #endif

    // MARK: Helpers

    @MainActor
    private func launchToday(goal: Int, active: Int? = nil, appearance: String = "light", extra: [String] = []) -> XCUIApplication {
        var arguments = ["-seed-empty-meals", "YES", "-ui-appearance", appearance, "-seed-today-goal", "\(goal)"]
        if let active { arguments += ["-seed-today-active", "\(active)"] }
        let app = launchApp(arguments: arguments + extra)
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining", in: app)
        return app
    }

    /// A Meals row's label and value together ("Dinner, 620 kcal").
    @MainActor
    private func mealRow(_ type: String, in app: XCUIApplication) -> String {
        let row = onScreen("today-meal-\(type)", in: app)
        return [row.label, row.value as? String ?? ""].joined(separator: " ")
    }

    @MainActor
    private func waitFor(mealRowContains text: String, type: String, in app: XCUIApplication) -> Bool {
        // As `element(_:in:)`: macOS can take far longer to update
        // accessibility after a sheet closes.
        #if os(macOS)
        let timeout: TimeInterval = 40
        #else
        let timeout: TimeInterval = 10
        #endif
        let row = app.descendants(matching: .any).matching(identifier: "today-meal-\(type)").firstMatch
        let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: row)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// The element, scrolled into view on iOS, where rows below the fold
    /// aren't in the accessibility tree until shown.
    @MainActor
    private func onScreen(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        scroll(to: target, in: app)
        #endif
        return element(identifier, in: app)
    }

    @MainActor
    private func pressOnScreen(_ identifier: String, in app: XCUIApplication) {
        press(onScreen(identifier, in: app))
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }
}
