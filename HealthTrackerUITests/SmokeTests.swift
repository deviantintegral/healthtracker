import XCTest

/// Launches the app with an empty in-memory store, visits every section and
/// attaches a screenshot of each. CI exports the screenshots for PR review.
final class SmokeTests: XCTestCase {
    /// Each section and an element only that section's screen shows.
    private let sections: [(id: String, title: String, marker: String)] = [
        ("today", "Today", "today-remaining-no-goal"),
        ("log", "Log", "log-add-menu"),
        ("foods", "Foods", "scan-food"),
        ("weight", "Weight", "add-weight"),
        ("trends", "Trends", "trends-range"),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testEverySectionIsReachable() {
        let app = launchApp()

        for section in sections {
            select(section: section.id, title: section.title, in: app)
            _ = element(section.marker, in: app)
            attachScreenshot(named: "\(section.title) empty", app: app)
        }
    }
}
