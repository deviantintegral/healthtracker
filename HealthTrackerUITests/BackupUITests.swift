import XCTest

/// Export Backup, Export as CSV, Restore from Backup and Restore Previous
/// Data, from Settings > Data (and ⇧⌘E on the Mac).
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

    /// The Data section and the restore summary in dark mode.
    @MainActor
    func testDataScreensInDarkMode() {
        let app = launchApp(arguments: Self.arguments + ["-ui-test-appearance", "dark"])

        openDataSettings(app)
        press("data-export-backup", in: app)
        dismissMessage(titled: "Backup Exported", in: app)
        attachScreenshot(named: "Settings > Data, dark", app: app)
        press("data-restore", in: app)
        _ = element("restore-replace-warning", in: app)
        attachScreenshot(named: "Restore summary, dark", app: app)
        press("restore-cancel", in: app)
    }

    // MARK: Helpers

    @MainActor
    private func openDataSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        let tab = app.toolbars.buttons["Data"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 30), "Data settings tab missing")
        tab.click()
        _ = element("data-export-backup", in: app)
        #else
        // The app opens on Today, which holds the Settings button. On iPad
        // the tab bar isn't a `tabBars` element, so only switch if needed.
        if !app.descendants(matching: .any)["open-settings"].firstMatch.waitForExistence(timeout: 10) {
            select(section: "today", title: "Today", in: app)
        }
        press("open-settings", in: app)
        // Scroll the Settings form itself: on iPad it's a form sheet, and a
        // swipe outside it would scroll the view behind.
        let form = element("settings-form", in: app)
        let target = app.descendants(matching: .any)["data-restore-previous"].firstMatch
        for _ in 0..<10 where !(target.exists && target.isHittable) {
            form.swipeUp()
        }
        _ = element("data-export-backup", in: app)
        #endif
    }

    /// Waits for the message titled `title`, then dismisses it with OK.
    @MainActor
    private func dismissMessage(titled title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(text(containing: title, in: app).waitForExistence(timeout: 30), "No “\(title)” message", file: file, line: line)
        let ok = app.buttons["OK"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 10), "No OK button on “\(title)”", file: file, line: line)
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
}
