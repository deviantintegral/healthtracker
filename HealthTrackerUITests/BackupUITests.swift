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
        XCTAssertTrue(text(containing: ".htbackup", in: app).waitToExist(timeout: 30), "The export confirmation doesn't name a .htbackup file")
        attachScreenshot(named: "Export confirmation, .htbackup file", app: app)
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
    /// Previous Data brings it back. Health isn't connected, so the sheet
    /// has no Apple Health option (the Mac never has one).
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
        openFreshStartSheet(in: app)
        press("fresh-start-cancel", in: app)
        waitForSheetToClose("fresh-start-summary", in: app)
        XCTAssertTrue(freshStart.isEnabled, "Cancelling Fresh Start erased the data")

        press(freshStart)
        openFreshStartSheet(in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "fresh-start-health-toggle").firstMatch.exists,
            "The Apple Health option showed without Health connected"
        )
        attachScreenshot(named: "Fresh Start 2, confirmation", app: app)
        press("fresh-start-confirm", in: app)
        _ = element("fresh-start-result", in: app)
        attachScreenshot(named: "Fresh Start 3, result", app: app)
        press("fresh-start-done", in: app)
        waitForSheetToClose("fresh-start-result", in: app)

        // Nothing is left to export or erase, and the safety copy can be
        // restored.
        XCTAssertTrue(waitUntilDisabled(dataRow("data-fresh-start", in: app)), "Fresh Start stayed enabled with nothing to erase")
        XCTAssertTrue(waitUntilEnabled(element("data-restore-previous", in: app)), "Restore Previous Data stayed disabled after Fresh Start")
        XCTAssertTrue(waitUntilDisabled(element("data-export-backup", in: app)), "Export Backup stayed enabled after Fresh Start")
        attachScreenshot(named: "Fresh Start 4, Settings > Data after", app: app)
        checkToday(hasGoal: false, in: app)

        press("data-restore-previous", in: app)
        _ = element("restore-replace-warning", in: app)
        press("restore-confirm", in: app)
        _ = element("restore-result", in: app)
        press("restore-done", in: app)
        waitForSheetToClose("restore-result", in: app)
        XCTAssertTrue(waitUntilEnabled(dataRow("data-fresh-start", in: app)), "Restore Previous Data didn't bring the data back")
        XCTAssertTrue(waitUntilEnabled(element("data-export-backup", in: app)), "Restore Previous Data didn't bring the data back")
        attachScreenshot(named: "Fresh Start 5, Settings > Data restored", app: app)
        checkToday(hasGoal: true, in: app)
    }

    #if os(iOS)
    /// With Apple Health connected, the sheet offers to remove HealthTracker's
    /// samples from Health too, off by default, with a footer that follows
    /// the toggle. What each mode does in Health is tested in HealthSync.
    @MainActor
    func testFreshStartOffersToRemoveFromAppleHealth() {
        let app = launchApp(arguments: Self.arguments + ["-fake-health", "YES"])

        // Connect from Settings > Apple Health.
        if !app.descendants(matching: .any)["open-settings"].firstMatch.waitToExist(timeout: 10) {
            select(section: "today", title: "Today", in: app)
        }
        press("open-settings", in: app)
        let form = element("settings-form", in: app)
        press(scroll(to: app.descendants(matching: .any).matching(identifier: "health-connect").firstMatch, in: form))
        let status = element("health-status", in: app)
        let connected = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS 'Connected' OR value CONTAINS 'Connected'"), object: status
        )
        XCTAssertEqual(XCTWaiter().wait(for: [connected], timeout: 30), .completed, "Apple Health didn't connect")

        press(scroll(to: app.descendants(matching: .any).matching(identifier: "data-fresh-start").firstMatch, in: form))
        openFreshStartSheet(in: app)
        let toggle = element("fresh-start-health-toggle", in: app)
        XCTAssertEqual(toggle.value as? String, "0", "Also remove from Apple Health wasn't off by default")
        XCTAssertTrue(text(containing: "Nothing in Apple Health changes", in: app).exists, "The footer doesn't say Health is kept")
        attachScreenshot(named: "Fresh Start, Apple Health option off", app: app)

        // Tap the switch itself, at the row's trailing edge.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let on = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: toggle)
        XCTAssertEqual(XCTWaiter().wait(for: [on], timeout: 10), .completed, "The Apple Health option didn't turn on")
        XCTAssertTrue(text(containing: "removed from Health too", in: app).waitToExist(timeout: 10), "The footer didn't follow the toggle")
        attachScreenshot(named: "Fresh Start, Apple Health option on", app: app)
        press("fresh-start-cancel", in: app)
    }
    #endif

    /// The Data section, the restore summary and the Fresh Start sheet in
    /// dark mode.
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
        waitForSheetToClose("restore-summary", in: app)
        press("data-fresh-start", in: app)
        openFreshStartSheet(in: app)
        attachScreenshot(named: "Fresh Start confirmation, dark", app: app)
        press("fresh-start-cancel", in: app)
    }

    /// A `.htbackup` opened from Finder or Files shows the usual restore
    /// confirmation, naming the file, and restores only after Restore.
    /// `-open-backup sample` hands the app a backup of its sample data
    /// through the same handler as `onOpenURL`: XCUITest can't double-click
    /// in Finder or tap in Files.
    @MainActor
    func testOpeningABackupFileShowsTheRestoreConfirmation() {
        let app = launchApp(arguments: Self.arguments + ["-open-backup", "sample"])

        _ = element("restore-replace-warning", in: app)
        XCTAssertTrue(text(containing: ".htbackup", in: app).exists, "The confirmation doesn't name the opened file")
        attachScreenshot(named: "Opened backup, restore confirmation", app: app)
        press("restore-confirm", in: app)
        _ = element("restore-result", in: app)
        attachScreenshot(named: "Opened backup, restored", app: app)
        press("restore-done", in: app)
        waitForSheetToClose("restore-result", in: app)
    }

    /// A file named `.htbackup` that isn't a backup gets the
    /// not-a-backup message, naming the file, and nothing else happens.
    @MainActor
    func testOpeningAFileThatIsNotABackupShowsAMessage() {
        let app = launchApp(arguments: Self.arguments + ["-open-backup", "not-a-backup"])

        XCTAssertTrue(text(containing: "Not a HealthTracker Backup", in: app).waitToExist(timeout: 30), "No not-a-backup message")
        XCTAssertTrue(text(containing: "Shopping List.htbackup", in: app).exists, "The message doesn't name the opened file")
        XCTAssertTrue(text(containing: "a .htbackup file", in: app).exists, "The message doesn't describe a backup file")
        attachScreenshot(named: "Opened file, not a backup", app: app)
        dismissMessage(titled: "Not a HealthTracker Backup", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "restore-summary").firstMatch.exists,
            "A restore confirmation appeared for a file that isn't a backup"
        )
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

    /// Waits for the Fresh Start sheet and its Erase All Data button to
    /// settle, so a press that follows lands.
    @MainActor
    private func openFreshStartSheet(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        _ = element("fresh-start-warning", in: app, file: file, line: line)
        _ = element("fresh-start-confirm", in: app, file: file, line: line)
        #if os(iOS)
        waitUntilSettled(app.descendants(matching: .any).matching(identifier: "fresh-start-confirm").firstMatch)
        #endif
        XCTAssertTrue(
            text(containing: "A safety copy of your current data is saved first", in: app).exists,
            "The sheet doesn't mention the safety copy", file: file, line: line
        )
    }

    /// A Settings > Data row. On iPhone and iPad, sections above it change
    /// height when the data is erased or restored (the calorie goal), which
    /// can move the row out of view and out of the accessibility tree, so
    /// scroll it back first.
    @MainActor
    private func dataRow(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        #if os(iOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        let form = element("settings-form", in: app, file: file, line: line)
        scroll(to: target, in: form)
        if !(target.exists && target.isHittable) {
            scroll(to: target, in: form, direction: .up)
        }
        #endif
        return element(identifier, in: app, file: file, line: line)
    }

    /// Waits for the sheet whose content has `identifier` to go, so a press
    /// that follows lands on the view behind it.
    @MainActor
    private func waitForSheetToClose(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let sheet = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(sheet.waitToDisappear(timeout: 10), "\(identifier) stayed open", file: file, line: line)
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
