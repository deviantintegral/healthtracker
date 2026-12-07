import XCTest

/// Settings > About shows the version with the commit hash in Debug builds
/// (which UI tests use), such as "0.1.0 (abc1234)". On the Mac the About
/// window shows it too.
final class AboutVersionTests: XCTestCase {
    private static let pattern = #"\d+\.\d+\.\d+ \([0-9a-f]{7}(-dirty)?\)"#

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testVersionShowsTheCommitHash() {
        let app = launchApp()

        openSettings(app)
        let row = versionRow(in: app)
        let found = texts(of: row)
        XCTAssertTrue(found.contains(where: Self.matches), "No version with a commit hash in the Version row. Found: \(found)")
    }

    #if os(macOS)
    /// HealthTracker > About HealthTracker shows the same version.
    @MainActor
    func testAboutPanelShowsTheCommitHash() {
        let app = launchApp()

        openAboutPanel(app)
    }
    #endif

    @MainActor
    func testEvidenceAboutVersion() {
        let app = launchApp()

        #if os(iOS)
        // The sheet applies the scheme it is presented with.
        setAppearance("light", in: app)
        #endif
        openSettings(app)
        _ = versionRow(in: app)
        attachScreenshot(named: "About version, light", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "About version, dark", app: app)

        #if os(macOS)
        setAppearance("light", in: app)
        openAboutPanel(app)
        attachFullScreenshot(named: "About panel, light")
        setAppearance("dark", in: app)
        attachFullScreenshot(named: "About panel, dark")
        app.typeKey("w", modifierFlags: .command)
        #endif
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        let tab = app.toolbars.buttons["General"].firstMatch
        if tab.waitToExist(timeout: 30) { tab.click() }
        #else
        // The app opens on Today, which holds the Settings button. On iPad
        // the tab bar isn't a `tabBars` element, so only switch if needed.
        if !app.descendants(matching: .any)["open-settings"].firstMatch.waitToExist(timeout: 10) {
            select(section: "today", title: "Today", in: app)
        }
        press("open-settings", in: app)
        #endif
    }

    /// The Version row, scrolled into view on iOS.
    @MainActor
    private func versionRow(in app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any).matching(identifier: "settings-version").firstMatch
        #if os(iOS)
        if !row.waitToExist(timeout: 5) {
            _ = scroll(to: row, in: element("settings-form", in: app))
        }
        #endif
        XCTAssertTrue(row.waitToExist(timeout: 30), "No Version row in Settings")
        return row
    }

    /// Every string the row exposes. `LabeledContent` puts the value in
    /// different places on iOS and macOS.
    @MainActor
    private func texts(of row: XCUIElement) -> [String] {
        var found = [row.label, String(describing: row.value ?? "")]
        let inside = row.descendants(matching: .staticText)
        for index in 0..<inside.count {
            let text = inside.element(boundBy: index)
            found.append(text.label)
            found.append(String(describing: text.value ?? ""))
        }
        return found.filter { !$0.isEmpty }
    }

    private static func matches(_ text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    #if os(macOS)
    /// HealthTracker > About HealthTracker, once its version text is up.
    @MainActor
    private func openAboutPanel(_ app: XCUIApplication) {
        app.menuBars.menuBarItems["HealthTracker"].click()
        let item = app.menuBars.menuItems["About HealthTracker"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "HealthTracker > About HealthTracker missing")
        item.click()
        let anything = ".*" + Self.pattern + ".*"
        let version = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@ OR value MATCHES %@", anything, anything)).firstMatch
        XCTAssertTrue(version.waitToExist(timeout: 15), "The About panel doesn't show a version with a commit hash")
    }
    #endif
}
