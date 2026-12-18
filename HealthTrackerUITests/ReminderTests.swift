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
/// same routing as a real one (`-open-reminder-in-background <kind>`, the
/// first time the app goes to the background).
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
        // Now that notifications are off, the switches are disabled.
        XCTAssertTrue(
            element("reminder-toggle-lunch", in: app).wait(for: \.isEnabled, toEqual: false, timeout: 10),
            "The Lunch switch is enabled with notifications off"
        )
        XCTAssertFalse(element("reminder-toggle-breakfast", in: app).isEnabled, "The Breakfast switch is enabled with notifications off")
        attachScreenshot(named: "Reminders 03 permission denied", app: app)

        // Revoked later: the choices are kept, with the notice.
        app = launchApp(arguments: ["-ui-appearance", "light", "-seed-reminders", "YES", "-reminder-permission", "revoked"])
        showReminders(app)
        _ = element("reminders-denied", in: app)
        wait(for: element("reminder-toggle-breakfast", in: app), value: "1")
        XCTAssertFalse(element("reminder-toggle-breakfast", in: app).isEnabled, "The Breakfast switch is enabled with notifications off")
        _ = element("reminder-time-breakfast", in: app)
        attachScreenshot(named: "Reminders 04 permission revoked", app: app)
    }

    /// The settings in dark mode, and with larger text.
    @MainActor
    func testEvidenceSettingsDarkAndLargeText() {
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
        saveAndCloseAddFood(in: app)

        _ = element("entry-row-\(bread)", in: app)
        _ = element("meal-actions-Lunch", in: app)
        attachScreenshot(named: "Reminder tap 03 Lunch logged", app: app)
    }

    /// Cancelling Add Food from a Dinner reminder, with no Dinner logged
    /// today, saves no Dinner: it stays an unsaved empty meal.
    @MainActor
    func testCancellingReminderAddFoodAddsNoMeal() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-open-reminder", "dinner"])
        _ = element("entry-recent-\(bread)", in: app)
        press(app.navigationBars.buttons["Cancel"].firstMatch)

        // The seed has no meals today, so Dinner is still an unsaved
        // empty meal, not a saved one.
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "empty-meal-Dinner").firstMatch.waitToExist(timeout: 10),
            "Dinner isn't an empty meal after Cancel"
        )
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "meal-actions-Dinner").firstMatch.waitForExistence(timeout: 2),
            "Cancel left an empty Dinner"
        )
    }

    /// A Lunch reminder tapped while New Meal is open doesn't replace it:
    /// the form and what was typed stay, and Add Food for Lunch opens once
    /// the form, and the Add Food its Save goes on to, are closed (issue
    /// #310). The tap arrives while the app is
    /// in the background, as a real one does.
    @MainActor
    func testReminderTapWaitsForAnOpenSheet() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-open-reminder-in-background", "lunch"])
        select(section: "log", title: "Log", in: app)
        chooseFromLogAddMenu("add-meal", in: app)
        type("Leftovers", into: "meal-note", in: app)

        XCUIDevice.shared.press(.home)
        // Suspended counts too: the tap was delivered on the way there.
        _ = app.wait(for: .runningBackground, timeout: 10)
        XCTAssertNotEqual(app.state, .runningForeground, "The app didn’t go to the background")
        app.activate()

        XCTAssertFalse(
            app.navigationBars["Add Food"].firstMatch.waitForExistence(timeout: 3),
            "The reminder tap replaced New Meal"
        )
        XCTAssertTrue(app.navigationBars["New Meal"].firstMatch.exists, "New Meal isn’t shown")
        XCTAssertEqual(element("meal-note", in: app).value as? String, "Leftovers")
        attachScreenshot(named: "Reminder tap 04 New Meal kept", app: app)

        // New Meal's Save goes straight on to Add Food for the new Snack
        // (issue #312): the tap waits through that hand-over too, though
        // neither sheet is on screen for a moment.
        press("meal-type", in: app)
        press(app.buttons["Snack"].firstMatch)
        press("meal-save", in: app)
        XCTAssertTrue(app.staticTexts["Snack · Today"].firstMatch.waitToExist(timeout: 10), "Add Food isn’t for the new Snack")
        XCTAssertFalse(app.staticTexts["Lunch · Today"].firstMatch.exists, "The reminder tap replaced the new meal’s Add Food")
        press("entry-cancel", in: app)

        XCTAssertTrue(app.staticTexts["Lunch · Today"].firstMatch.waitToExist(timeout: 10), "Add Food for Lunch didn’t open after the forms closed")
        _ = element("entry-recent-\(bread)", in: app)
        XCTAssertTrue(app.navigationBars["Add Food"].firstMatch.exists, "Add Food didn’t open after New Meal closed")
        attachScreenshot(named: "Reminder tap 05 Add Food after New Meal", app: app)
    }

    @MainActor
    func testWeightReminderOpensWeightForm() {
        let app = launchApp(arguments: ["-open-reminder", "weight"])
        _ = element("weight-value", in: app)
        XCTAssertTrue(app.navigationBars["Log Weight"].firstMatch.exists, "Log Weight isn't shown")
        XCTAssertTrue(waitForKeyboardFocus("weight-value", in: app), "The weight field isn't focused")
        attachScreenshot(named: "Reminder tap weight form", app: app)
    }

    // MARK: Helpers

    /// Opens Settings from Today and scrolls until the Reminders section's
    /// footer is fully inside the form, so the whole section (switches,
    /// times and footer) is in the screenshot. Rows below the fold aren't
    /// in the accessibility tree until shown, so it drags a little at a
    /// time.
    @MainActor
    private func showReminders(_ app: XCUIApplication) {
        select(section: "today", title: "Today", in: app)
        openSettings("reminders", in: app)
        let form = element("settings-form", in: app)
        let footer = app.descendants(matching: .any).matching(identifier: "reminders-footer").firstMatch
        func footerShown() -> Bool {
            footer.exists && footer.frame.maxY <= form.frame.maxY - 8
        }
        for _ in 0..<20 {
            if footerShown() { break }
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                .press(forDuration: 0.05, thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)))
        }
        XCTAssertTrue(footerShown(), "Reminders section not fully shown")
        XCTAssertTrue(element("reminder-toggle-weight", in: app).isHittable, "Weight switch not shown")
    }

    /// Waits up to 10 seconds for a switch's value ("0" off, "1" on).
    @MainActor
    private func wait(for element: XCUIElement, value: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element.wait(for: \.stringValue, toEqual: value, timeout: 10),
            "\(element.identifier) value is \(String(describing: element.value)), not \(value)", file: file, line: line
        )
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }
}
#endif
