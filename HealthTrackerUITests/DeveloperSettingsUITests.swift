import XCTest

/// Settings > Developer > Sample Data (Debug builds, which UI tests use):
/// replaces the data with seven months of generated meals, weights, goals
/// and Active Energy, after a Fresh Start that saves a safety copy.
///
/// Launched with `-seed-sample-data YES`, the app starts with the
/// three-week sample data, which the fill replaces. `-ui-test-backups YES`
/// keeps safety copies in a temporary folder.
final class DeveloperSettingsUITests: XCTestCase {
    private static let arguments = ["-seed-sample-data", "YES", "-ui-test-backups", "YES"]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testFillReplacesAllDataWithSampleData() {
        let app = launchApp(arguments: Self.arguments)

        openDeveloperSettings(app)
        attachScreenshot(named: "Sample Data 1, Settings > Developer", app: app)
        press("developer-fill-sample-data", in: app)
        let confirm = confirmButton(in: app)
        attachScreenshot(named: "Sample Data 2, confirmation", app: app)
        press(confirm)
        dismissDoneMessage(in: app)

        // Fresh Start took a safety copy first.
        let previous = dataRow("data-restore-previous", in: app)
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: previous)
        XCTAssertEqual(XCTWaiter().wait(for: [enabled], timeout: 15), .completed, "Restore Previous Data stayed disabled after the fill")
        closeSettings(app)

        // Today's lunch always has whole wheat bread.
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Whole Wheat Bread", in: app)
        attachScreenshot(named: "Sample Data 3, Log", app: app)

        // The three-week foods are gone.
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-Baked Atlantic Salmon", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "food-row-Old Cheddar").firstMatch.exists,
            "A food from before the fill is still there"
        )

        select(section: "trends", title: "Trends", in: app)
        _ = element("trends-weight-chart", in: app)
        _ = element("trends-calories-chart", in: app)
        attachScreenshot(named: "Sample Data 4, Trends", app: app)
    }

    /// The row and the confirmation in dark mode. Cancelling changes
    /// nothing.
    @MainActor
    func testSampleDataScreensInDarkMode() {
        let app = launchApp(arguments: Self.arguments + ["-ui-appearance", "dark"])

        openDeveloperSettings(app)
        attachScreenshot(named: "Settings > Developer, dark", app: app)
        press("developer-fill-sample-data", in: app)
        _ = confirmButton(in: app)
        attachScreenshot(named: "Sample Data confirmation, dark", app: app)
        let cancel = app.descendants(matching: .any).matching(identifier: "developer-fill-cancel").firstMatch
        press(cancel.waitToExist(timeout: 5) ? cancel : app.buttons["Cancel"].firstMatch)

        // Nothing was replaced, so there's still no safety copy.
        XCTAssertFalse(dataRow("data-restore-previous", in: app).isEnabled, "Cancelling the fill took a safety copy")
    }

    #if os(iOS)
    /// With Apple Health connected, filling turns sync off on this device
    /// first, so Settings > Apple Health offers to connect again.
    @MainActor
    func testFillTurnsOffAppleHealth() {
        let app = launchApp(arguments: Self.arguments + ["-fake-health", "YES"])

        openSettings(app)
        let form = element("settings-form", in: app)
        press(scroll(to: app.descendants(matching: .any).matching(identifier: "health-connect").firstMatch, in: form))
        let status = element("health-status", in: app)
        let connected = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS 'Connected' OR value CONTAINS 'Connected'"), object: status
        )
        XCTAssertEqual(XCTWaiter().wait(for: [connected], timeout: 30), .completed, "Apple Health didn't connect")

        press(scroll(to: app.descendants(matching: .any).matching(identifier: "developer-fill-sample-data").firstMatch, in: form))
        press(confirmButton(in: app))
        dismissDoneMessage(in: app)

        let connect = app.descendants(matching: .any).matching(identifier: "health-connect").firstMatch
        scroll(to: connect, in: form, direction: .up)
        XCTAssertTrue(connect.waitToExist(timeout: 15), "Apple Health is still connected after the fill")
        attachScreenshot(named: "Sample Data, Apple Health turned off", app: app)
    }
    #endif

    // MARK: Helpers

    #if os(iOS)
    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        // The app opens on Today, which holds the Settings button. On iPad
        // the tab bar isn't a `tabBars` element, so only switch if needed.
        if !app.descendants(matching: .any)["open-settings"].firstMatch.waitToExist(timeout: 10) {
            select(section: "today", title: "Today", in: app)
        }
        press("open-settings", in: app)
    }
    #endif

    @MainActor
    private func openDeveloperSettings(_ app: XCUIApplication) {
        let fill = app.descendants(matching: .any).matching(identifier: "developer-fill-sample-data").firstMatch
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        let tab = app.toolbars.buttons["Data"].firstMatch
        XCTAssertTrue(tab.waitToExist(timeout: 30), "Data settings tab missing")
        tab.click()
        XCTAssertTrue(fill.waitToExist(timeout: 30), "No Developer section in Settings > Data")
        revealInSettings(fill, in: app)
        #else
        openSettings(app)
        // Scroll the Settings form itself: on iPad it's a form sheet, and a
        // swipe outside it would scroll the view behind.
        scroll(to: fill, in: element("settings-form", in: app))
        XCTAssertTrue(fill.exists, "No Developer section at the end of Settings")
        #endif
    }

    /// The confirmation's Fill with Sample Data button, once it has
    /// settled. Found by identifier, or by title where the alert's buttons
    /// don't carry one.
    @MainActor
    private func confirmButton(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let byIdentifier = app.descendants(matching: .any).matching(identifier: "developer-fill-confirm").firstMatch
        let button: XCUIElement
        if byIdentifier.waitToExist(timeout: 3) {
            button = byIdentifier
        } else {
            button = app.buttons.matching(NSPredicate(
                format: "label == 'Fill with Sample Data' AND identifier != 'developer-fill-sample-data'"
            )).firstMatch
            XCTAssertTrue(button.waitToExist(timeout: 15), "No Fill with Sample Data confirmation", file: file, line: line)
        }
        XCTAssertTrue(
            text(containing: "A safety copy is saved first", in: app).exists,
            "The confirmation doesn't mention the safety copy", file: file, line: line
        )
        waitUntilSettled(button)
        return button
    }

    /// Waits for the fill to finish (seven months of data), then dismisses
    /// its message.
    @MainActor
    private func dismissDoneMessage(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let done = text(containing: "Sample Data Added", in: app).waitToExist(timeout: 90)
        if !done { attachScreenshot(named: "Sample Data, no result", app: app) }
        XCTAssertTrue(done, "The fill didn't finish", file: file, line: line)
        XCTAssertTrue(text(containing: "choose the copy from before the sample data", in: app).exists, "The message doesn't say how to go back", file: file, line: line)
        let ok = app.buttons["OK"].firstMatch
        XCTAssertTrue(ok.waitToExist(timeout: 10), "No OK button on the message", file: file, line: line)
        press(ok)
    }

    /// A Settings row, scrolled back into view on iPhone and iPad, where
    /// sections above it change height when the data changes.
    @MainActor
    private func dataRow(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        let form = element("settings-form", in: app, file: file, line: line)
        scroll(to: target, in: form, direction: .up)
        #else
        revealInSettings(target, in: app)
        #endif
        return element(identifier, in: app, file: file, line: line)
    }

    #if os(macOS)
    /// Scrolls the Settings window's Data tab until `element` is inside it.
    /// macOS UI tests don't scroll before clicking, and the Developer
    /// section sits below the Data rows.
    @MainActor
    private func revealInSettings(_ element: XCUIElement, in app: XCUIApplication) {
        let scrollView = app.scrollViews.containing(.any, identifier: "data-export-backup").firstMatch
        guard scrollView.exists, element.exists else { return }
        func inside() -> Bool {
            let visible = scrollView.frame
            return element.frame.minY >= visible.minY && element.frame.maxY <= visible.maxY
        }
        var delta: CGFloat = element.frame.midY > scrollView.frame.midY ? -120 : 120
        for _ in 0..<15 where !inside() {
            let before = abs(element.frame.midY - scrollView.frame.midY)
            scrollView.scroll(byDeltaX: 0, deltaY: delta)
            // Flip if that moved the element further away.
            if abs(element.frame.midY - scrollView.frame.midY) > before { delta = -delta }
        }
    }
    #endif

    /// Closes Settings: Done on iPhone and iPad, ⌘W on the Mac.
    @MainActor
    private func closeSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("w", modifierFlags: .command)
        #else
        press(app.navigationBars.buttons["Done"].firstMatch)
        #endif
    }

    @MainActor
    private func text(containing text: String, in app: XCUIApplication) -> XCUIElement {
        // iOS exposes a static text's string as its label, macOS as its value.
        let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        return app.staticTexts.matching(predicate).firstMatch
    }
}
