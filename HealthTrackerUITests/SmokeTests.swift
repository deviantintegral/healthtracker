import XCTest

/// Launches the app with an in-memory store, visits every section and
/// attaches a screenshot of each. CI exports the screenshots for PR review.
final class SmokeTests: XCTestCase {
    private let sections: [(id: String, title: String)] = [
        ("today", "Today"),
        ("log", "Log"),
        ("foods", "Foods"),
        ("weight", "Weight"),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testEverySectionIsReachable() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing"]
        app.launch()

        for section in sections {
            select(section, in: app)

            let placeholder = app.descendants(matching: .any)["placeholder-\(section.id)"].firstMatch
            XCTAssertTrue(placeholder.waitForExistence(timeout: 10), "\(section.title) placeholder not shown")

            attachScreenshot(named: section.title, app: app)
        }
    }

    @MainActor
    private func select(_ section: (id: String, title: String), in app: XCUIApplication) {
        #if os(macOS)
        let row = app.descendants(matching: .any)["section-\(section.id)"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "\(section.title) sidebar row missing")
        row.click()
        #else
        let tab = app.tabBars.buttons[section.title].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "\(section.title) tab missing")
        tab.tap()
        #endif
    }

    @MainActor
    private func attachScreenshot(named name: String, app: XCUIApplication) {
        #if os(macOS)
        let screenshot = app.windows.firstMatch.screenshot()
        let platform = "macOS"
        #else
        let screenshot = XCUIScreen.main.screenshot()
        let platform = "iOS"
        #endif
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(name) (\(platform))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
