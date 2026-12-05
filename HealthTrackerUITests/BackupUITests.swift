import XCTest

/// Export Backup, Export as CSV, Restore from Backup, Restore Previous
/// Data and Fresh Start, from Settings > Data (and ⇧⌘E on the Mac).
///
/// Launched with `-seed-sample-data YES`, the app starts with three weeks
/// of sample meals and weights. With `-ui-test-backups YES`, export and
/// restore use a temporary folder instead of the system save and open
/// panels, which UI tests can't drive reliably; the panels themselves are
/// checked by hand.
final class BackupUITests: XCTestCase {
    private static let arguments = ["-seed-sample-data", "YES", "-ui-test-backups", "YES"]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testExportRestoreAndRestorePreviousData() {
        let app = launchApp(arguments: Self.arguments)

        #if os(macOS)
        // The File menu command acts on the focused main window.
        _ = element("section-today", in: app)
        app.typeKey("e", modifierFlags: [.command, .shift])
        dismissMessage(titled: "Backup Exported", in: app)
        #endif

        openDataSettings(app)
        press("data-export-backup", in: app)
        dismissMessage(titled: "Backup Exported", in: app)

        // Restore the backup just exported.
        press("data-restore", in: app)
        _ = element("restore-replace-warning", in: app)
        XCTAssertTrue(text(containing: "HealthTracker Backup", in: app).exists, "The summary doesn't name the backup file")
        attachScreenshot(named: "Restore summary", app: app)
        press("restore-confirm", in: app)
        _ = element("restore-result", in: app)
        attachScreenshot(named: "Restore result", app: app)
        press("restore-done", in: app)

        // The restore took a safety copy, so Restore Previous Data is on.
        let previous = element("data-restore-previous", in: app)
        XCTAssertTrue(waitUntilEnabled(previous), "Restore Previous Data stayed disabled after a restore")
        attachScreenshot(named: "Settings > Data", app: app)
        press(previous)
        _ = element("restore-replace-warning", in: app)
        XCTAssertTrue(text(containing: "before the last restore", in: app).exists, "Restore Previous Data didn't show the safety copy")
        press("restore-confirm", in: app)
        _ = element("restore-result", in: app)
        press("restore-done", in: app)

        // Both CSV files go into one folder.
        press("data-export-csv", in: app)
        dismissMessage(titled: "CSV Files Exported", in: app)
    }

    /// Fresh Start erases the sample data after a confirmation, and Restore
    /// Previous Data brings it back.
    @MainActor
    func testFreshStartAndRestorePreviousData() {
        let app = launchApp(arguments: Self.arguments)
        // The sample data sets a calorie goal, so Today shows what remains.
        _ = element("today-remaining", in: app)

        openDataSettings(app)
        let freshStart = element("data-fresh-start", in: app)
        XCTAssertFalse(element("data-restore-previous", in: app).isEnabled, "Previous Data was on before any restore or Fresh Start")
        attachScreenshot(named: "Fresh Start 1, Settings > Data before", app: app)

        // Cancelling leaves everything.
        press(freshStart)
        press(freshStartButton("Cancel", in: app))
        XCTAssertTrue(freshStart.isEnabled, "Cancelling Fresh Start erased the data")

        press(freshStart)
        let erase = freshStartButton("Erase All Data", in: app)
        XCTAssertTrue(text(containing: "A safety copy is saved first", in: app).exists, "The confirmation doesn't mention the safety copy")
        attachScreenshot(named: "Fresh Start 2, confirmation", app: app)
        press(erase)
        dismissMessage(titled: "Fresh Start", in: app)

        // Nothing is left to export or erase, and the safety copy can be
        // restored.
        let previous = element("data-restore-previous", in: app)
        XCTAssertTrue(waitUntilEnabled(previous), "Restore Previous Data stayed disabled after Fresh Start")
        XCTAssertTrue(waitUntilDisabled(element("data-export-backup", in: app)), "Export Backup stayed enabled after Fresh Start")
        XCTAssertFalse(freshStart.isEnabled, "Fresh Start stayed enabled with nothing to erase")
        attachScreenshot(named: "Fresh Start 3, Settings > Data after", app: app)
        checkToday(hasGoal: false, in: app)

        press("data-restore-previous", in: app)
        _ = element("restore-replace-warning", in: app)
        XCTAssertTrue(text(containing: "Large Flake Oats", in: app).exists || text(containing: "meal", in: app).exists, "The safety copy doesn't list the sample data")
        press("restore-confirm", in: app)
        _ = element("restore-result", in: app)
        press("restore-done", in: app)
        XCTAssertTrue(waitUntilEnabled(element("data-fresh-start", in: app)), "Restore Previous Data didn't bring the data back")
        attachScreenshot(named: "Fresh Start 4, Settings > Data restored", app: app)
        checkToday(hasGoal: true, in: app)
    }

    /// The Data section, the restore summary and the Fresh Start
    /// confirmation in dark mode.
    @MainActor
    func testDataScreensInDarkMode() {
        let app = launchApp(arguments: Self.arguments + ["-ui-appearance", "dark"])

        openDataSettings(app)
        press("data-export-backup", in: app)
        dismissMessage(titled: "Backup Exported", in: app)
        attachScreenshot(named: "Settings > Data, dark", app: app)
        press("data-restore", in: app)
        _ = element("restore-replace-warning", in: app)
        attachScreenshot(named: "Restore summary, dark", app: app)
        press("restore-cancel", in: app)
        press("data-fresh-start", in: app)
        _ = freshStartButton("Erase All Data", in: app)
        attachScreenshot(named: "Fresh Start confirmation, dark", app: app)
        press(freshStartButton("Cancel", in: app))
    }

    // MARK: Helpers

    @MainActor
    private func openDataSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        let tab = app.toolbars.buttons["Data"].firstMatch
        XCTAssertTrue(tab.waitToExist(timeout: 30), "Data settings tab missing")
        tab.click()
        _ = element("data-export-backup", in: app)
        #else
        // The app opens on Today, which holds the Settings button. On iPad
        // the tab bar isn't a `tabBars` element, so only switch if needed.
        if !app.descendants(matching: .any)["open-settings"].firstMatch.waitToExist(timeout: 10) {
            select(section: "today", title: "Today", in: app)
        }
        press("open-settings", in: app)
        // Scroll the Settings form itself: on iPad it's a form sheet, and a
        // swipe outside it would scroll the view behind.
        let form = element("settings-form", in: app)
        scroll(to: app.descendants(matching: .any)["data-fresh-start"].firstMatch, in: form)
        _ = element("data-export-backup", in: app)
        #endif
    }

    /// A button on the Fresh Start confirmation, once the alert has settled.
    @MainActor
    private func freshStartButton(_ label: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let alertTitle = text(containing: "Erase All Data?", in: app)
        XCTAssertTrue(alertTitle.waitToExist(timeout: 30), "No Fresh Start confirmation", file: file, line: line)
        let button = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertTrue(button.waitToExist(timeout: 10), "No “\(label)” button on the confirmation", file: file, line: line)
        #if os(iOS)
        waitUntilSettled(button)
        #endif
        return button
    }

    /// Checks Today's Remaining row: a number with the sample goal, a Set a
    /// Goal button without one. On iPhone and iPad, Settings covers Today, so
    /// close it to look and open it again after.
    @MainActor
    private func checkToday(hasGoal: Bool, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        press(app.navigationBars.buttons["Done"].firstMatch)
        #endif
        let identifier = hasGoal ? "today-remaining" : "today-set-goal"
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: identifier).firstMatch.waitToExist(timeout: 30),
            hasGoal ? "Today has no goal after Restore Previous Data" : "Today still has a goal after Fresh Start",
            file: file, line: line
        )
        #if os(iOS)
        if !hasGoal { openDataSettings(app) }
        #endif
    }

    /// Waits for the message titled `title`, then dismisses it with OK.
    @MainActor
    private func dismissMessage(titled title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(text(containing: title, in: app).waitToExist(timeout: 30), "No “\(title)” message", file: file, line: line)
        let ok = app.buttons["OK"].firstMatch
        XCTAssertTrue(ok.waitToExist(timeout: 10), "No OK button on “\(title)”", file: file, line: line)
        press(ok)
    }

    @MainActor
    private func text(containing text: String, in app: XCUIApplication) -> XCUIElement {
        // iOS exposes a static text's string as its label, macOS as its value.
        let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        return app.staticTexts.matching(predicate).firstMatch
    }

    @MainActor
    private func waitUntilEnabled(_ element: XCUIElement) -> Bool {
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: element)
        return XCTWaiter().wait(for: [enabled], timeout: 15) == .completed
    }

    @MainActor
    private func waitUntilDisabled(_ element: XCUIElement) -> Bool {
        let disabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == false"), object: element)
        return XCTWaiter().wait(for: [disabled], timeout: 15) == .completed
    }
}
