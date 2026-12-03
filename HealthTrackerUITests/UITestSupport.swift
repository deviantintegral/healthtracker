import XCTest

/// Shared helpers for the UI tests. Elements are found by accessibility
/// identifier where the app sets one.
@MainActor
extension XCTestCase {
    static var platformName: String {
        #if os(macOS)
        "macOS"
        #else
        "iOS"
        #endif
    }

    /// Launches with an in-memory store and a fixed locale, so numbers
    /// format the same everywhere ("1,850 kcal").
    func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        // Arguments are `-key value` pairs: a key without a value takes the
        // next key as its value, and the leftover is opened as a file on
        // macOS, which stops the main window from opening.
        app.launchArguments = ["-ui-testing", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_CA"]
        #if os(macOS)
        // Start with a fresh window rather than restoring the last run's.
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        #endif
        app.launch()
        return app
    }

    func element(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let element = app.descendants(matching: .any)[identifier].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(identifier) not found", file: file, line: line)
        return element
    }

    func press(_ element: XCUIElement) {
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }

    func press(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press(element(identifier, in: app, file: file, line: line))
    }

    func type(_ text: String, into identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = element(identifier, in: app, file: file, line: line)
        press(field)
        field.typeText(text)
    }

    func select(section id: String, title: String, in app: XCUIApplication) {
        #if os(macOS)
        press("section-\(id)", in: app)
        #else
        let tab = app.tabBars.buttons[title].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "\(title) tab missing")
        tab.tap()
        #endif
    }

    func attachScreenshot(named name: String, app: XCUIApplication) {
        #if os(macOS)
        let screenshot = app.windows.firstMatch.screenshot()
        #else
        let screenshot = XCUIScreen.main.screenshot()
        #endif
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
