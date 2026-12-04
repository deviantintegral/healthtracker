import XCTest

/// Trends with seven months of seeded sample data, in light and dark mode,
/// and with an empty store. Attaches screenshots for PR review; CI also
/// runs this on an iPad simulator.
///
/// Launched with `-seed-trends YES`, the app fills its in-memory store with
/// realistic weigh-ins, meals, goals and Active Energy before the window
/// opens. `-ui-appearance` forces the colour scheme.
final class TrendsTests: XCTestCase {
    /// Each range's segment title, its ⌥⌘ shortcut, and words its weight
    /// headline caption contains.
    private let ranges: [(title: String, key: String, caption: String)] = [
        ("Week", "1", "past week"),
        ("Month", "2", "30 days"),
        ("6 Months", "3", "6 months"),
        ("Year", "4", "past year"),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTrendsWithSampleDataLight() {
        checkSampleData(appearance: "light")
    }

    @MainActor
    func testTrendsWithSampleDataDark() {
        checkSampleData(appearance: "dark")
    }

    @MainActor
    func testTrendsEmptyStates() {
        let app = launchApp()
        openTrends(in: app)
        _ = element("trends-no-weights", in: app)
        _ = element("trends-no-meals", in: app)
        attachScreenshot(named: "Trends empty states", app: app)

        // The empty state's next step opens the Log.
        // By title: the empty state's identifier covers its button's.
        press(app.buttons["Log a Meal"].firstMatch)
        _ = element("add-meal", in: app)
    }

    @MainActor
    private func checkSampleData(appearance: String) {
        let app = launchApp(arguments: ["-seed-trends", "YES", "-ui-appearance", appearance])
        openTrends(in: app)
        _ = element("trends-weight-chart", in: app)

        // Every range draws all three charts. The 6 Months shortcut is the
        // one the plan calls out for the Mac.
        for range in ranges {
            choose(range: range, in: app)
            for chart in ["trends-weight-chart", "trends-calories-chart", "trends-macros-chart"] {
                _ = element(chart, in: app)
            }
        }

        for range in ranges where range.title == "Month" || range.title == "Year" {
            choose(range: range, in: app)
            let name = "Trends \(range.title) (\(appearance))"

            // Select a day (or week) on the weight and calorie charts.
            select(in: "trends-weight-chart", label: "trends-weight-selection", app: app)
            select(in: "trends-calories-chart", label: "trends-calories-selection", app: app)
            scrollToTop(in: app)
            attachScreenshot(named: name, app: app)

            select(in: "trends-macros-chart", label: "trends-macros-selection", app: app)
            attachScreenshot(named: "\(name), macros", app: app)
        }
    }

    @MainActor
    private func openTrends(in app: XCUIApplication) {
        #if os(macOS)
        // View > Trends.
        app.typeKey("5", modifierFlags: .command)
        #else
        // iPhone has a tab bar; iPad shows the tabs in a bar at the top.
        let tab = app.tabBars.buttons["Trends"].firstMatch
        if tab.waitForExistence(timeout: 5) {
            tab.tap()
        } else {
            press(app.buttons["Trends"].firstMatch)
        }
        #endif
        _ = element("trends-range", in: app)
    }

    @MainActor
    private func choose(range: (title: String, key: String, caption: String), in app: XCUIApplication) {
        #if os(macOS)
        // View > Week … Year.
        app.typeKey(range.key, modifierFlags: [.command, .option])
        #else
        scrollToTop(in: app)
        press(app.buttons[range.title].firstMatch)
        #endif
        // One query for the headline showing this range's caption. A
        // predicate expectation on the element re-snapshots the whole
        // window each time, which is slow with three charts on screen.
        let headline = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'trends-weight-headline' AND (label CONTAINS %@ OR value CONTAINS %@)",
            range.caption, range.caption
        )).firstMatch
        XCTAssertTrue(headline.waitForExistence(timeout: 30), "\(range.title) not shown")
    }

    /// Hovers (Mac) or taps (iOS) the middle of a chart and checks that the
    /// selected day's values appear.
    @MainActor
    private func select(in chart: String, label: String, app: XCUIApplication) {
        let target = element(chart, in: app)
        #if os(macOS)
        scrollIntoView(target, in: app)
        target.hover()
        #else
        if !target.isHittable { app.swipeUp() }
        target.tap()
        #endif
        _ = element(label, in: app)
    }

    @MainActor
    private func scrollToTop(in app: XCUIApplication) {
        let picker = app.descendants(matching: .any).matching(identifier: "trends-range").firstMatch
        #if os(macOS)
        scrollIntoView(picker, in: app)
        #else
        for _ in 0..<4 where !(picker.exists && picker.isHittable) {
            app.swipeDown()
        }
        #endif
    }

    #if os(macOS)
    /// Scrolls the Trends scroll view until `element` is inside the window.
    @MainActor
    private func scrollIntoView(_ element: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch
        // Not the sidebar's scroll view: the one holding the charts.
        let scrollView = app.scrollViews.containing(.any, identifier: "trends-range").firstMatch
        func inside() -> Bool {
            element.frame.minY >= window.frame.minY && element.frame.maxY <= window.frame.maxY
        }
        var delta: CGFloat = element.frame.midY > window.frame.midY ? -150 : 150
        for _ in 0..<12 where !inside() {
            let before = abs(element.frame.midY - window.frame.midY)
            scrollView.scroll(byDeltaX: 0, deltaY: delta)
            if abs(element.frame.midY - window.frame.midY) > before { delta = -delta }
        }
    }
    #endif
}
