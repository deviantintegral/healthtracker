import XCTest
#if os(iOS)
import UIKit
#endif

/// Today's inspector on the Mac and iPad: selecting a nutrient, Goal, Food
/// or a figure explains how its number is made, and selecting a food in
/// Today's log edits it as in the Log. iPhone keeps the rows plain.
///
/// `-seed-today-inspector` logs today's breakfast (Greek yogurt, Rolled
/// oats, Apple) and lunch (a bowl with a long name and a brand). Every
/// food lists protein; the yogurt doesn't list fibre, so fibre is "≥".
/// Only the bowl lists sodium (640 mg), which `-seed-today-sodium-limit`
/// gives a limit.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's
/// screenshots are these, in order.
final class TodayInspectorTests: XCTestCase {
    private let yogurt = "Greek yogurt, plain 2%"
    private let apple = "Apple"
    private let bowl = "Grilled chicken, quinoa and roasted vegetable power bowl with lemon tahini dressing"

    override func setUp() {
        continueAfterFailure = false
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

    /// Selecting each kind of Today row explains it in the inspector.
    @MainActor
    func testSelectRowsAndSeeWhyInTheInspector() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launchToday(goal: 2000, active: 350, sodiumLimit: 2300)
        _ = element("inspector-empty", in: app)
        attachScreenshot(named: "01 Nothing selected", app: app)

        // Top to bottom, as the list reads: the Mac's list lays out only
        // rows near the screen, so a row far above isn't clickable.
        // The figures: 2,000 - 1,001 + 350.
        pressOnScreen("today-remaining-figure", in: app)
        XCTAssertTrue(shows("Calories Remaining", in: "inspector-title", app: app), "The inspector doesn't show Calories Remaining")
        _ = element("inspector-remaining-sum", in: app)
        attachScreenshot(named: "02 Calories Remaining", app: app)

        pressOnScreen("today-active-energy-figure", in: app)
        XCTAssertTrue(shows("Active Energy", in: "inspector-title", app: app), "The inspector doesn't show Active Energy")
        _ = element("inspector-active-energy-source", in: app)
        attachScreenshot(named: "03 Active Energy", app: app)

        // Daily Goal and Food.
        pressOnScreen("today-row-goal", in: app)
        XCTAssertTrue(shows("Goal", in: "inspector-title", app: app), "The inspector doesn't show Goal")
        _ = element("inspector-goal-since", in: app)
        attachScreenshot(named: "04 Goal", app: app)

        pressOnScreen("today-food", in: app)
        XCTAssertTrue(shows("Food", in: "inspector-title", app: app), "The inspector doesn't show Food")
        _ = element("inspector-contribution-\(apple)", in: app)
        attachScreenshot(named: "05 Food", app: app)

        // Today's log shares the list: a food selects into the Log's amount
        // editor, and a nutrient below it back into Today's explanation.
        pressOnScreen("entry-row-\(apple)", in: app)
        XCTAssertTrue(shows(apple, in: "inspector-title", app: app), "The inspector doesn't show the selected food")
        _ = element("inspector-amount", in: app)
        attachScreenshot(named: "06 A food on Today", app: app)

        // Protein: every food lists it, so no "Not listed by". It has no
        // goal, so no goal section either.
        pressOnScreen("today-nutrient-protein", in: app)
        XCTAssertTrue(shows("Protein", in: "inspector-title", app: app), "The inspector doesn't show Protein")
        _ = element("inspector-contribution-\(yogurt)", in: app)
        _ = element("inspector-contribution-\(bowl)", in: app)
        XCTAssertFalse(exists("inspector-not-listed", in: app), "Protein is listed by every food")
        XCTAssertFalse(exists("inspector-nutrient-goal", in: app), "Protein shows a goal with none set")
        attachScreenshot(named: "07 Protein", app: app)

        // Sodium, a few rows up, has a limit: the goal, where the total stands, then the
        // foods. Only the bowl lists it, so nothing says "under limit".
        pressOnScreen("today-nutrient-sodium", in: app)
        XCTAssertTrue(shows("Sodium", in: "inspector-title", app: app), "The inspector doesn't show Sodium")
        XCTAssertTrue(shows("≥ 640 mg", in: "inspector-summary", app: app), "The sodium total isn't a lower bound")
        expectText("≥ 640 mg of 2,300 mg", in: "inspector-nutrient-goal", app: app)
        let state = "May be higher: some foods don’t list it"
        let stateLine = app.staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", state, state)).firstMatch
        XCTAssertTrue(stateLine.waitToExist(timeout: 10), "The inspector doesn't say sodium may be higher")
        _ = element("inspector-nutrient-goal-since", in: app)
        _ = element("inspector-set-nutrient-goal", in: app)
        _ = element("inspector-contribution-\(bowl)", in: app)
        // The apple and oats don't list it either, so any row may name the
        // yogurt.
        expectText(yogurt, in: "inspector-not-listed", app: app)
        attachScreenshot(named: "07b Sodium with its limit", app: app)

        // Fibre: the yogurt doesn't list it.
        pressOnScreen("today-nutrient-dietaryFiber", in: app)
        XCTAssertTrue(shows("≥", in: "inspector-summary", app: app), "An incomplete total doesn't start with ≥")
        let notListed = element("inspector-not-listed", in: app)
        XCTAssertTrue(notListed.wait(for: \.[showing: yogurt], toEqual: true, timeout: 10), "Not listed by doesn't name the yogurt")
        attachScreenshot(named: "08 Not listed by", app: app)
    }

    /// States for the PR: no Active Energy, no goal, and dark mode.
    @MainActor
    func testEvidenceEmptyStatesAndDarkMode() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        var app = launchToday(goal: nil, active: nil)
        // Connect Apple Health takes the figure's middle: press its padding.
        pressPadding("today-active-energy-figure", in: app)
        XCTAssertTrue(shows("Active Energy", in: "inspector-title", app: app), "The inspector doesn't show Active Energy")
        attachScreenshot(named: "08 Active Energy without data", app: app)

        pressOnScreen("today-row-goal", in: app)
        XCTAssertTrue(shows("No goal set", in: "inspector-summary", app: app), "The inspector doesn't show an unset goal")
        attachScreenshot(named: "09 Goal not set", app: app)

        app.terminate()
        app = launchToday(goal: 2000, active: 350, sodiumLimit: 2300)
        // Protein first: it is the lowest of the three, so the others are
        // then on the screen too.
        pressOnScreen("today-nutrient-protein", in: app)
        XCTAssertTrue(shows("Protein", in: "inspector-title", app: app), "The inspector doesn't show Protein")
        setAppearance("dark", in: app)
        attachScreenshot(named: "10 Protein in dark mode", app: app)

        pressOnScreen("today-nutrient-sodium", in: app)
        XCTAssertTrue(shows("Sodium", in: "inspector-title", app: app), "The inspector doesn't show Sodium")
        attachScreenshot(named: "10b Sodium with its limit in dark mode", app: app)

        pressOnScreen("today-nutrient-dietaryFiber", in: app)
        _ = element("inspector-not-listed", in: app)
        attachScreenshot(named: "11 Not listed by in dark mode", app: app)
    }

    /// iPhone has no inspector: a nutrient row stays a plain row.
    @MainActor
    func testPhoneKeepsRowsPlain() throws {
        try XCTSkipIf(hasInspector, "iPad and Mac use the inspector")
        let app = launchToday(goal: 2000, active: 350)
        pressOnScreen("today-nutrient-protein", in: app)
        XCTAssertFalse(exists("inspector-title", in: app), "iPhone shows an inspector")
        XCTAssertFalse(exists("inspector-empty", in: app), "iPhone shows an inspector")
        // Still on Today, not navigated away: the row is still there.
        _ = element("today-nutrient-protein", in: app)
    }

    // MARK: Helpers

    @MainActor
    private func launchToday(goal: Int?, active: Int?, sodiumLimit: Int? = nil, appearance: String = "light") -> XCUIApplication {
        var arguments = ["-seed-today-inspector", "YES", "-ui-appearance", appearance]
        if let goal { arguments += ["-seed-today-goal", "\(goal)"] }
        if let active { arguments += ["-seed-today-active", "\(active)"] }
        if let sodiumLimit { arguments += ["-seed-today-sodium-limit", "\(sodiumLimit)"] }
        let app = launchApp(arguments: arguments)
        select(section: "today", title: "Today", in: app)
        _ = element("today-food", in: app)
        return app
    }

    /// The element, scrolled into view on iOS, where rows below the fold
    /// aren't in the accessibility tree until shown.
    @MainActor
    private func onScreen(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        scroll(to: target, in: app)
        #endif
        return element(identifier, in: app)
    }

    @MainActor
    private func pressOnScreen(_ identifier: String, in app: XCUIApplication) {
        press(onScreen(identifier, in: app))
    }

    /// Presses a figure in its top padding, clear of the button it holds
    /// when it has no data.
    @MainActor
    private func pressPadding(_ identifier: String, in app: XCUIApplication) {
        let padding = onScreen(identifier, in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
        #if os(macOS)
        padding.click()
        #else
        padding.tap()
        #endif
    }

    @MainActor
    private func shows(_ text: String, in identifier: String, app: XCUIApplication) -> Bool {
        element(identifier, in: app).wait(for: \.[showing: text], toEqual: true, timeout: 10)
    }

    /// Waits for `text` under `identifier`. `LabeledContent` puts the value
    /// in different elements on iOS and macOS, so any of them may hold it.
    @MainActor
    private func expectText(_ text: String, in identifier: String, app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(identifier: identifier)
            .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
        XCTAssertTrue(found.waitToExist(timeout: 10), "\(identifier) doesn't show \(text)", file: file, line: line)
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }
}
