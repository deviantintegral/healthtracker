import XCTest

/// Export Backup, Export as CSV, Restore from Backup, Restore Previous
/// Data and Fresh Start, from Settings > Backup & Restore (and ⇧⌘E on the Mac).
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
        attachScreenshot(named: "Settings > Backup & Restore", app: app)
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
        attachScreenshot(named: "Fresh Start 1, Settings > Backup & Restore before", app: app)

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
        #if os(iOS)
        // Erase All Data is in the form, not the bar's trailing (Save) spot.
        XCTAssertFalse(app.navigationBars.buttons["Erase All Data"].firstMatch.exists, "Erase All Data is in the bar")
        #endif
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
        attachScreenshot(named: "Fresh Start 4, Settings > Backup & Restore after", app: app)
        checkToday(hasGoal: false, in: app)

        press("data-restore-previous", in: app)
        _ = element("restore-replace-warning", in: app)
        press("restore-confirm", in: app)
        _ = element("restore-result", in: app)
        press("restore-done", in: app)
        waitForSheetToClose("restore-result", in: app)
        XCTAssertTrue(waitUntilEnabled(dataRow("data-fresh-start", in: app)), "Restore Previous Data didn't bring the data back")
        XCTAssertTrue(waitUntilEnabled(element("data-export-backup", in: app)), "Restore Previous Data didn't bring the data back")
        attachScreenshot(named: "Fresh Start 5, Settings > Backup & Restore restored", app: app)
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
        openSettings("health", in: app)
        var form = element("settings-form", in: app)
        press(scroll(to: app.descendants(matching: .any).matching(identifier: "health-connect").firstMatch, in: form))
        let status = element("health-status", in: app)
        XCTAssertTrue(status.wait(for: \.[showing: "Connected"], toEqual: true, timeout: 30), "Apple Health didn't connect")
        closeSettings(in: app)

        // Fresh Start is in Backup & Restore.
        openSettings("backup", in: app)
        form = element("settings-form", in: app)
        press(scroll(to: app.descendants(matching: .any).matching(identifier: "data-fresh-start").firstMatch, in: form))
        openFreshStartSheet(in: app)
        let toggle = element("fresh-start-health-toggle", in: app)
        XCTAssertEqual(toggle.value as? String, "0", "Also remove from Apple Health wasn't off by default")
        XCTAssertTrue(text(containing: "Nothing in Apple Health changes", in: app).exists, "The footer doesn't say Health is kept")
        attachScreenshot(named: "Fresh Start, Apple Health option off", app: app)

        // Tap the switch itself, at the row's trailing edge.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        XCTAssertTrue(toggle.wait(for: \.stringValue, toEqual: "1", timeout: 10), "The Apple Health option didn't turn on")
        XCTAssertTrue(text(containing: "removed from it too", in: app).waitToExist(timeout: 10), "The footer didn't follow the toggle")
        attachScreenshot(named: "Fresh Start, Apple Health option on", app: app)
        press("fresh-start-cancel", in: app)
    }
    #endif

    /// The Data section, the restore summary and the Fresh Start sheet in
    /// dark mode.
    @MainActor
    func testEvidenceDataScreensInDarkMode() {
        let app = launchApp(arguments: Self.arguments + ["-ui-appearance", "dark"])

        openDataSettings(app)
        press("data-export-backup", in: app)
        dismissMessage(titled: "Backup Exported", in: app)
        attachScreenshot(named: "Settings > Backup & Restore, dark", app: app)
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
        // Another file could work, so the message offers to choose one.
        // (By its title: iOS drops an alert button's identifier.)
        XCTAssertTrue(app.buttons["Choose Another File…"].firstMatch.waitToExist(timeout: 10), "The message doesn't offer another file")
        attachScreenshot(named: "Opened file, not a backup", app: app)
        dismissMessage(titled: "Not a HealthTracker Backup", in: app)
        XCTAssertTrue(
            text(containing: "Not a HealthTracker Backup", in: app).waitToDisappear(timeout: 10),
            "Cancel didn't close the message"
        )
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "restore-summary").firstMatch.exists,
            "A restore confirmation appeared for a file that isn't a backup"
        )
    }

    // MARK: Helpers

    @MainActor
    private func openDataSettings(_ app: XCUIApplication) {
        openSettings("backup", in: app)
        #if os(macOS)
        _ = element("data-export-backup", in: app)
        #else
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
        XCTAssertTrue(
            text(containing: "A safety copy of your current data is saved first", in: app).waitToExist(timeout: 10),
            "The sheet doesn't mention the safety copy", file: file, line: line
        )
        #if os(iOS)
        // The button ends the form, which can be below the fold.
        scroll(
            to: app.descendants(matching: .any).matching(identifier: "fresh-start-confirm").firstMatch,
            in: element("fresh-start-summary", in: app, file: file, line: line)
        )
        #endif
        _ = element("fresh-start-confirm", in: app, file: file, line: line)
    }

    /// A Settings > Backup & Restore row. On iPhone and iPad, sections above it change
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

    /// Checks Today's Remaining figure: a number with the sample goal, "No
    /// goal" without one. On iPhone and iPad, Settings covers Today, so
    /// close it to look and open it again after.
    @MainActor
    private func checkToday(hasGoal: Bool, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        closeSettings(in: app)
        #endif
        let identifier = hasGoal ? "today-remaining" : "today-remaining-no-goal"
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: identifier).firstMatch.waitToExist(timeout: 30),
            hasGoal ? "Today has no goal after Restore Previous Data" : "Today still has a goal after Fresh Start",
            file: file, line: line
        )
        #if os(iOS)
        if !hasGoal { openDataSettings(app) }
        #endif
    }

    /// Waits for the message titled `title`, then dismisses it with OK, or
    /// with Cancel when it offers Choose Another File… instead.
    @MainActor
    private func dismissMessage(titled title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(text(containing: title, in: app).waitToExist(timeout: 30), "No “\(title)” message", file: file, line: line)
        let close = app.buttons.matching(NSPredicate(format: "label == %@ OR label == %@", "OK", "Cancel")).firstMatch
        XCTAssertTrue(close.waitToExist(timeout: 10), "No OK or Cancel button on “\(title)”", file: file, line: line)
        press(close)
    }

    @MainActor
    private func text(containing text: String, in app: XCUIApplication) -> XCUIElement {
        // iOS exposes a static text's string as its label, macOS as its value.
        let predicate = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)
        return app.staticTexts.matching(predicate).firstMatch
    }

    @MainActor
    private func waitUntilEnabled(_ element: XCUIElement) -> Bool {
        element.wait(for: \.isEnabled, toEqual: true, timeout: 15)
    }

    @MainActor
    private func waitUntilDisabled(_ element: XCUIElement) -> Bool {
        element.wait(for: \.isEnabled, toEqual: false, timeout: 15)
    }
}
