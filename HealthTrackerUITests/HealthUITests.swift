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

        openSettings("health", in: app)
        #if os(macOS)
        _ = element("health-status", in: app)
        attachScreenshot(named: "Apple Health", app: app)
        #else
        // Connect from Settings > Apple Health.
        press(scrollTo("health-connect", in: app))

        // The first sync has finished once Last Sync has a date.
        let lastSync = scrollTo("health-last-sync", in: app)
        wait(for: lastSync, showing: "Never", false)
        // "Connected", not "Not connected" or "Syncing…".
        wait(for: element("health-status", in: app), showing: "Connected")
        // The fake has no Active Energy: the row says so, and the note
        // under it gives both causes.
        wait(for: scrollTo("health-status-activeEnergy", in: app), showing: "No data from Apple Health")
        let help = scrollTo("health-no-data-help", in: app)
        XCTAssertTrue(help[showing: "reading Active Energy is turned off"], "The note doesn't explain No data: \(help.label)")
        attachScreenshot(named: "Apple Health, no Active Energy", app: app)
        _ = scrollTo("health-sync-now", in: app)
        attachScreenshot(named: "Apple Health", app: app)
        closeSettings(in: app)

        // The imported weight shows its source.
        select(section: "weight", title: "Weight", in: app)
        let row = element("weight-row-health", in: app)
        let rowText = row.label + " " + ((row.value as? String) ?? "")
        for expected in ["72.5 kg", "Smart Scale"] {
            XCTAssertTrue(rowText.contains(expected), "Health weight row is missing \"\(expected)\": \(rowText)")
        }
        attachScreenshot(named: "Health weight", app: app)

        // Read-only: no swipe-to-delete, and tapping it opens no editor.
        row.swipeLeft()
        XCTAssertFalse(app.buttons["Delete"].waitToExist(timeout: 2), "Health weight offers Delete")
        row.tap()
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "weight-save").firstMatch.waitToExist(timeout: 2), "Health weight opened an editor")
        #endif
    }

    #if os(iOS)
    /// Scrolls the frontmost list until `identifier` is on screen (see
    /// `scroll(to:in:)`).
    @MainActor
    private func scrollTo(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: app)
        return element(identifier, in: app, file: file, line: line)
    }

    /// Waits up to 30 seconds until `element` shows `text` (or, with
    /// `shown` false, doesn't).
    @MainActor
    private func wait(for element: XCUIElement, showing text: String, _ shown: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(
            element.wait(for: \.[showing: text], toEqual: shown, timeout: 30),
            "\(element.identifier) \(shown ? "never showed" : "still shows") \(text): \(element.label)", file: file, line: line
        )
    }
    #endif
}
