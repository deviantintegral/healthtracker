import XCTest

/// Settings > Apple Health and a read-only weight imported from Health.
///
/// Launched with `-fake-health YES`, the iOS app uses the in-memory fake
/// Health store instead of HealthKit: connecting grants everything without
/// the system permission sheet, and the first sync imports the fake's one
/// weight (72.5 kg from "Smart Scale"). The Mac has no Health store, so
/// there it only shows the explanation in the Settings window.
final class HealthUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testHealthSettingsAndReadOnlyHealthWeight() {
        let app = launchApp(arguments: ["-fake-health", "YES"])

        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        let tab = app.toolbars.buttons["Apple Health"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 30), "Apple Health settings tab missing")
        tab.click()
        _ = element("health-status", in: app)
        attachScreenshot(named: "Apple Health", app: app)
        #else
        // Connect from Settings > Apple Health.
        select(section: "today", title: "Today", in: app)
        press("open-settings", in: app)
        press(scrollTo("health-connect", in: app))

        // The first sync has finished once Last Sync has a date.
        let lastSync = scrollTo("health-last-sync", in: app)
        wait(for: lastSync, toMatch: "NOT (label CONTAINS 'Never') AND NOT (value CONTAINS 'Never')")
        // "Connected", not "Not connected" or "Syncing…".
        wait(for: element("health-status", in: app), toMatch: "label CONTAINS 'Connected' OR value CONTAINS 'Connected'")
        _ = scrollTo("health-sync-now", in: app)
        attachScreenshot(named: "Apple Health", app: app)
        press(app.navigationBars.buttons["Done"].firstMatch)

        // The imported weight shows its source and where to delete it.
        select(section: "weight", title: "Weight", in: app)
        let row = element("weight-row-health", in: app)
        let rowText = row.label + " " + ((row.value as? String) ?? "")
        for expected in ["72.5 kg", "Smart Scale", "Delete in the Health app"] {
            XCTAssertTrue(rowText.contains(expected), "Health weight row is missing \"\(expected)\": \(rowText)")
        }
        attachScreenshot(named: "Health weight", app: app)

        // Read-only: no swipe-to-delete, and tapping it opens no editor.
        row.swipeLeft()
        XCTAssertFalse(app.buttons["Delete"].waitForExistence(timeout: 2), "Health weight offers Delete")
        row.tap()
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "weight-save").firstMatch.waitForExistence(timeout: 2), "Health weight opened an editor")
        #endif
    }

    #if os(iOS)
    /// Swipes the frontmost list up until `identifier` is on screen. Form
    /// rows below the fold aren't in the accessibility tree until shown.
    @MainActor
    private func scrollTo(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        for _ in 0..<8 where !(target.exists && target.isHittable) {
            app.swipeUp()
        }
        return element(identifier, in: app, file: file, line: line)
    }

    /// Waits up to 30 seconds for `element` to match `format`.
    @MainActor
    private func wait(for element: XCUIElement, toMatch format: String, file: StaticString = #filePath, line: UInt = #line) {
        let matched = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        let result = XCTWaiter().wait(for: [matched], timeout: 30)
        XCTAssertEqual(result, .completed, "\(element.identifier) never matched \(format): \(element.label)", file: file, line: line)
    }
    #endif
}
