import XCTest

/// Scrolling the iPhone's large-title sections (issue #272) and sheets:
/// after scrolling down and back to the top, the large title comes back and
/// the list sits where it started.
///
/// The failure this guards against comes from a container around the list
/// (SwiftUI's `.inspector`, even never shown), which only shows on scroll.
/// `scripts/check-ui-patterns.sh` catches the known cause statically; this
/// test checks the behaviour.
final class ScrollingTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// One launch, in stages: Weight, Today, Foods, then Edit Food, Show
    /// Food and a scan's review over Foods (each stage leaves the app where
    /// the next can start). The pending scans give the review its photos.
    @MainActor
    func testWeightReturnsToLargeTitle() throws {
        #if os(macOS)
        throw XCTSkip("The Mac has no large titles")
        #else
        let app = launchApp(arguments: [
            "-seed-trends", "YES", "-ui-appearance", "dark",
            "-stub-label-scanner", "YES", "-barcode-region", "CA", "-seed-pending-scans", "YES",
        ])
        XCTContext.runActivity(named: "testWeightReturnsToLargeTitle") { _ in
            select(section: "weight", title: "Weight", in: app)
            scrollDownAndBack(title: "Weight", list: app.collectionViews.firstMatch, in: app)
        }
        XCTContext.runActivity(named: "testTodayReturnsToLargeTitle") { _ in
            select(section: "today", title: "Today", in: app)
            scrollDownAndBack(title: "Today", list: app.collectionViews.firstMatch, in: app)
        }
        XCTContext.runActivity(named: "testFoodsReturnsToLargeTitle") { _ in
            select(section: "foods", title: "Foods", in: app)
            scrollDownAndBack(title: "Foods", list: app.collectionViews.firstMatch, in: app)
        }
        // Edit Food's form, in a sheet over Foods (the 2026-12-16 report):
        // the scan photos' `.inspector` wrapped it even with no photos.
        XCTContext.runActivity(named: "testEditFoodReturnsToLargeTitle") { _ in
            let row = element("food-row-Banana", in: app)
            row.press(forDuration: 1)
            let edit = app.buttons["Edit…"].firstMatch
            XCTAssertTrue(edit.waitForExistence(timeout: 10), "Edit… missing")
            press(edit)
            scrollDownAndBack(title: "Edit Food", list: foodForm(in: app), inSheet: true, in: app)
            press(app.navigationBars.buttons["Cancel"].firstMatch)
            XCTAssertTrue(foodForm(in: app).waitToDisappear(timeout: 10), "Edit Food didn't close")
        }
        // New Food's Show Food goes to a food far down the list: its
        // details, over the list scrolled to its row.
        XCTContext.runActivity(named: "testShowFoodScrollsToTheFood") { _ in
            let name = "Wild Blueberries"
            let row = app.descendants(matching: .any).matching(identifier: "food-row-\(name)").firstMatch
            XCTAssertFalse(row.exists && row.isHittable, "\(name) is already on screen, so this can't show scrolling")
            pressFoodsAddItem("add-food", in: app)
            type(name, into: "food-name", in: app)
            press("duplicate-show-\(name)", in: app)
            XCTAssertEqual(displayedText("inspector-title", in: app), name)
            closeFoodDetail(in: app)
            XCTAssertTrue(row.waitForExistence(timeout: 10) && row.isHittable, "Show Food didn't scroll to \(name)")
            attachScreenshot(named: "Foods 4 after Show Food", app: app)
            app.collectionViews.firstMatch.swipeDown(velocity: .fast)
            app.collectionViews.firstMatch.swipeDown(velocity: .fast)
        }
        // The food form with a scan's photos, which on iPhone show in a
        // sheet of their own, not an inspector.
        XCTContext.runActivity(named: "testScanReviewReturnsToLargeTitle") { _ in
            element("pending-scan-Pineapple Passion Mango Cocktail", in: app).tap()
            scrollDownAndBack(title: "New Food", list: foodForm(in: app), inSheet: true, in: app)
        }
        #endif
    }

    #if os(iOS)
    /// Waits, up to 5 seconds, until `element` stays put for a quarter of a
    /// second: a fling has stopped. (`waitUntilSettled` reads back to back,
    /// too close together for a slowing fling.)
    @MainActor
    private func waitUntilStill(_ element: XCUIElement) {
        var previous = element.frame
        let deadline = Date.now.addingTimeInterval(5)
        while Date.now < deadline {
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
            let current = element.frame
            if current == previous { return }
            previous = current
        }
    }

    /// The food form's list, not the Foods list under its sheet.
    @MainActor
    private func foodForm(in app: XCUIApplication) -> XCUIElement {
        app.collectionViews.matching(identifier: "food-form").firstMatch
    }

    @MainActor
    private func scrollDownAndBack(title: String, list: XCUIElement, inSheet: Bool = false, in app: XCUIApplication) {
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
        if inSheet {
            // Back up until no row is under the bar. Never a swipe more: at
            // the top, a swipe down pulls a sheet away and dismisses it.
            // Each check waits for the fling to stop, so a fling still on its
            // way to the top isn't followed by one more swipe.
            // At the top the first row touches the bar exactly, so comparing
            // those two alone has no margin and once swiped the sheet away
            // (#338): also stop within 2 points of where the row started.
            for _ in 0..<6 {
                list.swipeDown(velocity: .fast)
                waitUntilStill(list.cells.firstMatch)
                let top = list.cells.firstMatch.frame.minY
                if top > cellTop - 2 || top >= bar.frame.maxY { break }
            }
        } else {
            // Past the top: a section's search field (Foods) comes back
            // only on a pull down at the top, as in any iOS list.
            for _ in 0..<4 { list.swipeDown(velocity: .fast) }
        }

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
