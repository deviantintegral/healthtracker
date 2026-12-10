import XCTest

/// Scrolling the iPhone's large-title sections (issue #272): after
/// scrolling down and back to the top, the large title comes back and the
/// list sits where it started.
final class ScrollingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testWeightReturnsToLargeTitle() throws {
        #if os(macOS)
        throw XCTSkip("The Mac has no large titles")
        #else
        let app = launchApp(arguments: ["-seed-trends", "YES", "-ui-appearance", "dark"])
        select(section: "weight", title: "Weight", in: app)
        scrollDownAndBack(title: "Weight", list: app.collectionViews.firstMatch, in: app)
        #endif
    }

    @MainActor
    func testTodayReturnsToLargeTitle() throws {
        #if os(macOS)
        throw XCTSkip("The Mac has no large titles")
        #else
        let app = launchApp(arguments: ["-seed-trends", "YES", "-ui-appearance", "dark"])
        select(section: "today", title: "Today", in: app)
        scrollDownAndBack(title: "Today", list: app.collectionViews.firstMatch, in: app)
        #endif
    }

    #if os(iOS)
    @MainActor
    private func scrollDownAndBack(title: String, list: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(list.waitForExistence(timeout: 10), "No list")
        let bar = app.navigationBars[title].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 10), "No navigation bar")
        let firstCell = list.cells.firstMatch
        XCTAssertTrue(firstCell.waitForExistence(timeout: 10), "No rows")
        let barHeight = bar.frame.height
        let cellTop = firstCell.frame.minY
        attachScreenshot(named: "\(title) 1 top", app: app)

        list.swipeUp(velocity: .fast)
        list.swipeUp(velocity: .fast)
        attachScreenshot(named: "\(title) 2 scrolled", app: app)
        for _ in 0..<4 { list.swipeDown(velocity: .fast) }

        // The scroll and the title settle within a few seconds. Before the
        // fix the bar stayed at its inline height (54 against 106 points).
        let deadline = Date.now.addingTimeInterval(10)
        var settled = false
        while !settled, Date.now < deadline {
            settled = abs(bar.frame.height - barHeight) < 2 && abs(firstCell.frame.minY - cellTop) < 2
            if !settled { RunLoop.current.run(until: .now.addingTimeInterval(0.25)) }
        }
        attachScreenshot(named: "\(title) 3 back at top", app: app)
        XCTAssertTrue(settled, """
            Back at the top, the bar is \(bar.frame.height) points high (was \(barHeight)) \
            and the first row at \(firstCell.frame.minY) (was \(cellTop)): the large title didn't come back
            """)
    }
    #endif
}
