import XCTest

/// The core flow: set a goal, create a food, log it, check remaining
/// calories, record a weight, then switch to kJ and lb.
final class LoggingFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLogFoodAndSeeRemainingCaloriesInBothUnits() {
        let app = launchApp()

        // Goal: 2000 kcal (en_CA defaults to kcal and kg).
        openSettings(app)
        type("2000", into: "goal-value", in: app)
        press("goal-save", in: app)
        attachScreenshot(named: "Settings", app: app)
        closeSettings(app)

        // Food: 150 kcal per serving.
        select(section: "foods", title: "Foods", in: app)
        openNew("add-food", menuItem: "New Food", in: app)
        type("Test Oats", into: "food-name", in: app)
        type("150", into: "food-energy", in: app)
        press("food-save", in: app)
        _ = element("food-row-Test Oats", in: app)
        attachScreenshot(named: "Foods", app: app)

        // Log one serving in a meal now.
        select(section: "log", title: "Log", in: app)
        openNew("add-meal", menuItem: "New Meal", in: app)
        press("meal-save", in: app)
        press("add-entry", in: app)
        press("entry-food-Test Oats", in: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        _ = element("entry-row-Test Oats", in: app)
        attachScreenshot(named: "Log", app: app)

        // Today: 2000 − 150 + 0 active.
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,850 kcal")
        attachScreenshot(named: "Today kcal", app: app)

        // Weight: 80 kg.
        select(section: "weight", title: "Weight", in: app)
        openNew("add-weight", menuItem: "New Weight Entry", in: app)
        type("80", into: "weight-value", in: app)
        press("weight-save", in: app)
        XCTAssertEqual(displayedText("weight-row-value", in: app), "80.0 kg")

        // Switch units and check the conversions.
        openSettings(app)
        choose("Kilojoules (kJ)", in: "units-energy", app: app)
        choose("Pounds (lb)", in: "units-weight", app: app)
        closeSettings(app)

        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), "7,740 kJ")
        attachScreenshot(named: "Today kJ", app: app)

        select(section: "weight", title: "Weight", in: app)
        XCTAssertEqual(displayedText("weight-row-value", in: app), "176.4 lb")
        attachScreenshot(named: "Weight lb", app: app)
    }

    /// Opens a new item's form: the toolbar button on iOS, the File menu
    /// on macOS. On the macOS runner the toolbar + button sometimes doesn't
    /// present its sheet (issue #34), so the Mac flow uses File > New
    /// until that is fixed.
    @MainActor
    private func openNew(_ toolbarButton: String, menuItem: String, in app: XCUIApplication) {
        #if os(macOS)
        // Probe for #34: click the toolbar button and record what happened.
        let probe = app.staticTexts["toolbar-probe"].firstMatch
        func events() -> [String] { ((probe.value as? String) ?? "").split(separator: ",").map(String.init) }
        let before = events().count
        app.toolbars.buttons[toolbarButton].firstMatch.click()
        var presented = false
        let deadline = Date().addingTimeInterval(20)
        while Date() < deadline {
            if events().dropFirst(before).contains(where: { $0.hasSuffix("-form") }) {
                presented = true
                break
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        print("PROBE34 flow \(toolbarButton) presented=\(presented) events=\(events().dropFirst(before).joined(separator: "+"))")
        if !presented {
            attachScreenshot(named: "probe flow \(toolbarButton)", app: app)
            app.menuBars.menuBarItems["File"].click()
            app.menuBars.menuItems[menuItem].click()
        }
        #else
        press(toolbarButton, in: app)
        #endif
    }

    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        // macOS remembers the last Settings tab across launches, and
        // HealthUITests leaves it on Apple Health.
        let general = app.toolbars.buttons["General"].firstMatch
        if general.waitForExistence(timeout: 30) { general.click() }
        #else
        select(section: "today", title: "Today", in: app)
        press("open-settings", in: app)
        #endif
        _ = element("goal-value", in: app)
    }

    @MainActor
    private func closeSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("w", modifierFlags: .command)
        #else
        press(app.navigationBars.buttons["Done"].firstMatch)
        #endif
    }

    /// Picks `option` from the picker with `identifier`.
    @MainActor
    private func choose(_ option: String, in identifier: String, app: XCUIApplication) {
        press(identifier, in: app)
        #if os(macOS)
        let item = app.menuItems[option].firstMatch
        #else
        let item = app.buttons[option].firstMatch
        #endif
        XCTAssertTrue(item.waitForExistence(timeout: 10), "\(option) option missing")
        press(item)
    }
}
