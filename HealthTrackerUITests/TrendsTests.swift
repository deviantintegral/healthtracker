import XCTest
#if os(iOS)
import UIKit
#endif

/// Trends with seven months of seeded sample data, in light and dark mode,
/// and with an empty store. Attaches screenshots for PR review; CI also
/// runs this on an iPad simulator.
///
/// Launched with `-seed-trends YES`, the app fills its in-memory store with
/// realistic weigh-ins, meals, goals and Active Energy before the window
/// opens. `-ui-appearance` forces the colour scheme.
///
/// On the Mac and iPad, the inspector shows the clicked day or week.
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class TrendsTests: XCTestCase {
    /// Each range's segment title, its ⌥⌘ shortcut, and words its weight
    /// headline caption contains.
    private let ranges: [(title: String, key: String, caption: String)] = [
        ("Week", "1", "past week"),
        ("Month", "2", "30 days"),
        ("6 Months", "3", "6 months"),
        ("Year", "4", "past year"),
        ("All", "5", "since you started"),
    ]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTrendsWithSampleDataLight() {
        checkSampleData(appearance: "light")
    }

    @MainActor
    func testEvidenceTrendsWithSampleDataDark() {
        checkSampleData(appearance: "dark")
    }

    @MainActor
    func testTrendsEmptyStates() {
        let app = launchApp()
        openTrends(in: app)
        _ = element("trends-no-weights", in: app)
        _ = element("trends-no-meals", in: app)
        // By title: the empty state's identifier covers its button's.
        XCTAssertTrue(app.buttons["Log Weight"].firstMatch.waitToExist(timeout: 10), "The weight card's Log Weight button is missing")
        if hasInspector {
            // The inspector shows today, with nothing logged.
            XCTAssertTrue(waitForText("Today", in: "inspector-summary", app: app), "The inspector doesn't default to today")
            XCTAssertTrue(app.staticTexts["Nothing logged on this day."].waitToExist(timeout: 10), "The inspector doesn't show an empty day")
        }
        attachScreenshot(named: "Trends empty states", app: app)

        // The empty state's next step opens the Log.
        // By title: the empty state's identifier covers its button's.
        let logMeal = app.buttons["Log a Meal"].firstMatch
        #if os(macOS)
        // With the inspector open the cards stack in one column, and the
        // button can sit below the window.
        scrollIntoView(logMeal, in: app)
        #endif
        press(logMeal)
        _ = element("log-add-menu", in: app)
    }

    /// With only today logged, the ranges drawn as averages say so and lead
    /// to Week, which draws today, instead of saying nothing was logged.
    @MainActor
    func testOnlyTodayLogged() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        openTrends(in: app)
        // Not `choose(range:in:)`: that waits for the weight card's headline,
        // and this seed has no weigh-ins.
        #if os(macOS)
        app.typeKey("3", modifierFlags: [.command, .option])
        #else
        press(app.buttons["6 Months"].firstMatch)
        #endif
        _ = element("trends-only-today", in: app)
        attachScreenshot(named: "Trends, only today logged", app: app)

        // By title: the empty state's identifier covers its button's.
        let showWeek = app.buttons["Show Week"].firstMatch
        #if os(macOS)
        scrollIntoView(showWeek, in: app)
        #endif
        press(showWeek)
        _ = element("trends-calories-chart", in: app)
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

        for range in ranges {
            guard range.title == "Month" || range.title == "Year" else { continue }
            choose(range: range, in: app)
            let name = "Trends \(range.title) (\(appearance))"

            // Select a day (or week) on the weight and calorie charts. The
            // legend stays, with the day's values below it.
            select(in: "trends-weight-chart", label: "trends-weight-selection", app: app)
            _ = element("trends-weight-legend", in: app)
            select(in: "trends-calories-chart", label: "trends-calories-selection", app: app)
            _ = element("trends-calories-legend", in: app)
            // The seed has a Daily Goal, so the card says what Budget is.
            _ = element("trends-calories-budget-note", in: app)
            scrollToTop(in: app)
            attachScreenshot(named: name, app: app)

            select(in: "trends-macros-chart", label: "trends-macros-selection", app: app)
            _ = element("trends-macros-legend", in: app)
            attachScreenshot(named: "\(name), macros", app: app)

            #if os(iOS)
            // Clear removes the chosen day's values and leaves the legend.
            clearSelection(card: "macros", pressing: "trends-macros-clear-selection", in: app)
            // So does a tap elsewhere on the card: here, its headline.
            scrollToTop(in: app)
            clearSelection(card: "weight", pressing: "trends-weight-headline", in: app)
            attachScreenshot(named: "\(name), weight selection cleared", app: app)
            #endif
        }
    }

    #if os(iOS)
    /// Taps `identifier` and checks the card's chosen day is gone while its
    /// legend stays.
    @MainActor
    private func clearSelection(card: String, pressing identifier: String, in app: XCUIApplication) {
        let target = element(identifier, in: app)
        if !target.isHittable {
            scroll(to: target, in: app, direction: .up, maxDrags: 3)
        }
        target.tap()
        let readout = app.descendants(matching: .any).matching(identifier: "trends-\(card)-selection").firstMatch
        XCTAssertTrue(readout.waitToDisappear(timeout: 10), "Pressing \(identifier) didn't clear the \(card) card's chosen day")
        _ = element("trends-\(card)-legend", in: app)
    }
    #endif

    /// 6 Months with a week chosen on the Macros card, and Week, which
    /// always shows all seven days.
    @MainActor
    func testEvidenceTrendsWeeklySelectionAndWeek() {
        let app = launchApp(arguments: ["-seed-trends", "YES", "-ui-appearance", "light"])
        openTrends(in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            choose(range: ranges[2], in: app)
            select(in: "trends-macros-chart", label: "trends-macros-selection", app: app)
            attachScreenshot(named: "Trends 6 Months, macros week chosen (\(appearance))", app: app)
            choose(range: ranges[0], in: app)
            _ = element("trends-calories-chart", in: app)
            attachScreenshot(named: "Trends Week (\(appearance))", app: app)
        }
    }

    /// All over a history longer than a year (weekly weigh-ins from two
    /// years before the sample data): the charts draw calendar months, and
    /// the inspector steps by month.
    @MainActor
    func testAllDrawsMonthsForAHistoryOverAYear() throws {
        let app = launchApp(arguments: ["-seed-trends", "YES", "-seed-long-history", "YES", "-ui-appearance", "light"])
        openTrends(in: app)
        choose(range: ranges[4], in: app)
        for chart in ["trends-weight-chart", "trends-calories-chart", "trends-macros-chart"] {
            _ = element(chart, in: app)
        }
        // The legend names the points as monthly averages.
        let legend = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == 'trends-weight-legend' AND (label CONTAINS %@ OR value CONTAINS %@)",
            "Monthly average", "Monthly average"
        )).firstMatch
        XCTAssertTrue(legend.waitToExist(timeout: 10), "All over a long history isn't drawn by month")
        if hasInspector {
            // The latest month, with Previous Month and Next Month.
            XCTAssertNotNil(waitForTitle(in: app) { !$0.isEmpty && !$0.hasPrefix("Week of") && !$0.contains(",") }, "All doesn't inspect a month")
            _ = element("trends-inspector-eaten", in: app)
            XCTAssertEqual(element("trends-inspector-previous", in: app).label, "Previous Month")
            XCTAssertEqual(element("trends-inspector-next", in: app).label, "Next Month")
        }
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            scrollToTop(in: app)
            attachScreenshot(named: "Trends All, history over a year (\(appearance))", app: app)
        }
        select(in: "trends-weight-chart", label: "trends-weight-selection", app: app)
        attachScreenshot(named: "Trends All, month chosen", app: app)
    }

    /// A short history without a Daily Goal: the charts start at the first
    /// day with data, and the Calories card offers Set Goal… with no Budget
    /// footnote.
    @MainActor
    func testEvidenceTrendsShortHistoryWithoutADailyGoal() {
        let app = launchApp(arguments: ["-seed-weight-goal", "sparse", "-ui-appearance", "light", "-bodyWeightUnit", "kg"])
        openTrends(in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            for range in [ranges[1], ranges[3], ranges[4]] {
                choose(range: range, in: app)
                _ = element("trends-set-goal", in: app)
                attachScreenshot(named: "Trends \(range.title), short history without a Daily Goal (\(appearance))", app: app)
            }
        }
    }

    /// Click (Mac) or tap (iPad) a chart to see that day, or on 6 Months
    /// that week, in the inspector; Previous and Next step through the
    /// range.
    @MainActor
    func testInspectorShowsClickedDayAndWeek() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launchApp(arguments: ["-seed-trends", "YES", "-ui-appearance", "light"])
        openTrends(in: app)
        _ = element("trends-calories-chart", in: app)

        // With nothing clicked, the latest day: today.
        XCTAssertTrue(waitForText("Today", in: "inspector-summary", app: app), "The inspector doesn't default to today")
        let latest = displayedText("inspector-title", in: app)
        _ = element("trends-inspector-food", in: app)
        _ = element("trends-inspector-weight", in: app)
        XCTAssertFalse(element("trends-inspector-next", in: app).isEnabled, "Next is enabled on the latest day")
        attachScreenshot(named: "01 Trends inspector, latest day", app: app)

        // A click shows another day.
        click(chart: "trends-calories-chart", in: app)
        let clicked = try XCTUnwrap(waitForTitle(in: app) { $0 != latest }, "A click didn't change the inspected day")
        attachScreenshot(named: "02 Clicked day on Month", app: app)

        // Next and Previous step through the range; VoiceOver reads them.
        let next = element("trends-inspector-next", in: app)
        let previous = element("trends-inspector-previous", in: app)
        XCTAssertEqual(next.label, "Next Day")
        XCTAssertEqual(previous.label, "Previous Day")
        press(next)
        XCTAssertNotNil(waitForTitle(in: app) { $0 != clicked }, "Next didn't step")
        attachScreenshot(named: "03 Next day", app: app)
        press(previous)
        XCTAssertNotNil(waitForTitle(in: app) { $0 == clicked }, "Previous didn't step back")
        attachScreenshot(named: "04 Previous day", app: app)

        #if os(macOS)
        // View > Next Day and Previous Day step it too.
        app.typeKey("]", modifierFlags: .command)
        XCTAssertNotNil(waitForTitle(in: app) { $0 != clicked }, "Command-] didn't step")
        app.typeKey("[", modifierFlags: .command)
        XCTAssertNotNil(waitForTitle(in: app) { $0 == clicked }, "Command-[ didn't step back")
        #endif

        // 6 Months: the latest week, then a clicked one, as averages.
        choose(range: ranges[2], in: app)
        let latestWeek = try XCTUnwrap(waitForTitle(in: app) { $0.hasPrefix("Week of") }, "6 Months doesn't inspect a week")
        _ = element("trends-inspector-eaten", in: app)
        XCTAssertEqual(element("trends-inspector-previous", in: app).label, "Previous Week")
        attachScreenshot(named: "05 Latest week on 6 Months", app: app)
        click(chart: "trends-calories-chart", in: app)
        XCTAssertNotNil(waitForTitle(in: app) { $0 != latestWeek && $0.hasPrefix("Week of") }, "A click didn't change the inspected week")
        attachScreenshot(named: "06 Clicked week on 6 Months", app: app)
    }

    /// Mac and iPad in regular width have the inspector.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    /// Clicks (Mac) or taps (iOS) the middle of a chart.
    @MainActor
    private func click(chart: String, in app: XCUIApplication) {
        let target = element(chart, in: app)
        #if os(macOS)
        scrollIntoView(target, in: app)
        target.click()
        #else
        scroll(to: target, in: app, maxDrags: 3)
        target.tap()
        #endif
    }

    /// Waits until the inspector's title satisfies `condition`, and
    /// returns it. It finds the title by identifier, then reads its text:
    /// a predicate on label and value makes XCTest read them from every
    /// element, which is slow with three charts on screen.
    @MainActor
    private func waitForTitle(in app: XCUIApplication, timeout: TimeInterval = 10, where condition: (String) -> Bool) -> String? {
        let title = element("inspector-title", in: app)
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            let value = title.value as? String ?? ""
            let text = value.isEmpty ? title.label : value
            if condition(text) { return text }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        print("waitForTitle: inspector-title shows label \"\(title.label)\", value \"\(title.value ?? "")\"")
        return nil
    }

    /// Waits until the element's label or value contains `text`.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        let found = element(identifier, in: app)
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if found.label.contains(text) || (found.value as? String)?.contains(text) == true { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }

    @MainActor
    private func openTrends(in app: XCUIApplication) {
        #if os(macOS)
        // View > Trends.
        app.typeKey("5", modifierFlags: .command)
        #else
        select(section: "trends", title: "Trends", in: app)
        #endif
        _ = element("trends-range", in: app)
    }

    @MainActor
    private func choose(range: (title: String, key: String, caption: String), in app: XCUIApplication) {
        #if os(macOS)
        // View > Week … All.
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
        XCTAssertTrue(headline.waitToExist(timeout: 30), "\(range.title) not shown")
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
        scroll(to: target, in: app, maxDrags: 3)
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
        scroll(to: picker, in: app, direction: .up, maxDrags: 6)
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
        for _ in 0..<12 {
            if inside() { break }
            let before = abs(element.frame.midY - window.frame.midY)
            scrollView.scroll(byDeltaX: 0, deltaY: delta)
            if abs(element.frame.midY - window.frame.midY) > before { delta = -delta }
        }
    }
    #endif
}
