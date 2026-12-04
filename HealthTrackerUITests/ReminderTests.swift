#if os(iOS)
import XCTest

/// Logging reminders on iPhone and iPad: Settings > Reminders in each
/// permission state, and a reminder tap opening its form. The Mac has no
/// reminders, so these tests are iOS only.
///
/// The system permission alert is never shown: under `-ui-testing` the app
/// answers from a stub (`-reminder-permission granted|denied|revoked`).
/// `-seed-reminders YES` starts with Breakfast on at 8:30 and Weight on at
/// 7:15, and `-open-reminder <kind>` delivers a tap at launch through the
/// same routing as a real one.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the "Reminder tap" screenshots in order.
final class ReminderTests: XCTestCase {
    private let bread = "Whole wheat bread"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Every permission state in light mode, one launch each.
    @MainActor
    func testSettingsStates() {
        // First run: every reminder off.
        var app = launchApp(arguments: ["-ui-appearance", "light"])
        showReminders(app)
        XCTAssertEqual(element("reminder-toggle-breakfast", in: app).value as? String, "0")
        XCTAssertFalse(exists("reminder-time-breakfast", in: app), "an off reminder shows its time")
        XCTAssertFalse(exists("reminders-denied", in: app), "denied notice shown before asking")
        attachScreenshot(named: "Reminders 01 first run", app: app)

        // Breakfast and Weight on, with their times.
        app = launchApp(arguments: ["-ui-appearance", "light", "-seed-reminders", "YES"])
        showReminders(app)
        _ = element("reminder-time-breakfast", in: app)
        _ = element("reminder-time-weight", in: app)
        attachScreenshot(named: "Reminders 02 Breakfast and Weight on", app: app)

        // Denied when first asked: the switch turns back off and the notice
        // links to iOS Settings.
        app = launchApp(arguments: ["-ui-appearance", "light", "-reminder-permission", "denied"])
        showReminders(app)
        flip(element("reminder-toggle-lunch", in: app))
        _ = element("reminders-denied", in: app)
        _ = element("reminders-open-settings", in: app)
        wait(for: element("reminder-toggle-lunch", in: app), value: "0")
        XCTAssertFalse(exists("reminder-time-lunch", in: app), "denied reminder shows its time")
        attachScreenshot(named: "Reminders 03 permission denied", app: app)

        // Revoked later: the choices are kept, with the notice.
        app = launchApp(arguments: ["-ui-appearance", "light", "-seed-reminders", "YES", "-reminder-permission", "revoked"])
        showReminders(app)
        _ = element("reminders-denied", in: app)
        wait(for: element("reminder-toggle-breakfast", in: app), value: "1")
        _ = element("reminder-time-breakfast", in: app)
        attachScreenshot(named: "Reminders 04 permission revoked", app: app)
    }

    /// The settings in dark mode, and with larger text.
    @MainActor
    func testSettingsDarkAndLargeText() {
        var app = launchApp(arguments: ["-ui-appearance", "dark", "-seed-reminders", "YES"])
        showReminders(app)
        _ = element("reminder-time-breakfast", in: app)
        attachScreenshot(named: "Reminders 05 Breakfast and Weight on, dark", app: app)

        app = launchApp(arguments: ["-ui-appearance", "dark", "-seed-reminders", "YES", "-reminder-permission", "revoked"])
        showReminders(app)
        _ = element("reminders-denied", in: app)
        attachScreenshot(named: "Reminders 06 permission revoked, dark", app: app)

        app = launchApp(arguments: [
            "-ui-appearance", "dark", "-seed-reminders", "YES",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL",
        ])
        showReminders(app)
        _ = element("reminder-time-breakfast", in: app)
        attachScreenshot(named: "Reminders 07 Breakfast and Weight on, dark, larger text", app: app)
    }

    /// A Lunch reminder tap opens Add Food for today's Lunch; saving a
    /// recent food logs it there.
    @MainActor
    func testLunchReminderTapLogsFood() {
        let app = launchApp(arguments: ["-ui-appearance", "light", "-seed-quick-logging", "YES", "-open-reminder", "lunch"])
        _ = element("entry-recent-\(bread)", in: app)
        XCTAssertTrue(app.navigationBars["Add Food"].firstMatch.exists, "Add Food isn't shown")
        attachScreenshot(named: "Reminder tap 01 Add Food for Lunch", app: app)

        press("entry-recent-\(bread)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Reminder tap 02 amount", app: app)
        press("entry-save", in: app)

        _ = element("entry-row-\(bread)", in: app)
        _ = element("meal-actions-Lunch", in: app)
        attachScreenshot(named: "Reminder tap 03 Lunch logged", app: app)
    }

    /// Cancelling Add Food from a Dinner reminder, with no Dinner logged
    /// today, adds no empty meal.
    @MainActor
    func testCancellingReminderAddFoodAddsNoMeal() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-open-reminder", "dinner"])
        _ = element("entry-recent-\(bread)", in: app)
        press(app.navigationBars.buttons["Cancel"].firstMatch)

        // The seed has no meals today, so the Log is empty.
        XCTAssertTrue(app.staticTexts["No Meals"].firstMatch.waitForExistence(timeout: 10), "Log isn't empty after Cancel")
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "meal-actions-Dinner").firstMatch.waitForExistence(timeout: 2),
            "Cancel left an empty Dinner"
        )
    }

    @MainActor
    func testWeightReminderOpensWeightForm() {
        let app = launchApp(arguments: ["-open-reminder", "weight"])
        _ = element("weight-value", in: app)
        XCTAssertTrue(app.navigationBars["New Weight Entry"].firstMatch.exists, "New Weight Entry isn't shown")
        attachScreenshot(named: "Reminder tap weight form", app: app)
    }

    // MARK: Helpers

    /// Opens Settings from Today and scrolls until the whole Reminders
    /// section is on screen. Rows below the fold aren't in the
    /// accessibility tree until shown, so it drags a little at a time and
    /// stops once the last switch (Weight) shows; Breakfast is then still
    /// in view above it.
    @MainActor
    private func showReminders(_ app: XCUIApplication) {
        select(section: "today", title: "Today", in: app)
        press("open-settings", in: app)
        let form = element("settings-form", in: app)
        let last = app.descendants(matching: .any).matching(identifier: "reminder-toggle-weight").firstMatch
        for _ in 0..<15 where !(last.exists && last.isHittable) {
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        }
        XCTAssertTrue(last.isHittable, "Reminders section not shown")
        XCTAssertTrue(element("reminder-toggle-breakfast", in: app).isHittable, "Breakfast switch scrolled out of view")
    }

    /// Taps a Toggle's switch. Tapping the middle of the row hits its
    /// label, which doesn't flip it.
    @MainActor
    private func flip(_ toggle: XCUIElement) {
        let control = toggle.switches.firstMatch
        if control.exists {
            control.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
    }

    /// Waits up to 10 seconds for a switch's value ("0" off, "1" on).
    @MainActor
    private func wait(for element: XCUIElement, value: String, file: StaticString = #filePath, line: UInt = #line) {
        let matched = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)
        let result = XCTWaiter().wait(for: [matched], timeout: 10)
        XCTAssertEqual(result, .completed, "\(element.identifier) value is \(String(describing: element.value)), not \(value)", file: file, line: line)
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }
}
#endif
