import XCTest
#if os(iOS)
import UIKit
#endif

/// The amount screen's grams and millilitres, size presets and Package
/// toggle (`-seed-amounts`): oat crackers (30 g serving, 500 g package,
/// 1 cup of 60 g), sourdough with a "1 slice" serving and no weight, and
/// a chicken chili (310 g serving, 900 g package) logged today at lunch
/// as one serving. The Mac and iPad inspector shows the chili in grams and
/// doesn't save it again unless the amount changes.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class AmountTests: XCTestCase {
    private let crackers = "Oat crackers"
    private let sourdough = "Sourdough toast"
    private let chili = "Chicken chili"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(appearance: String) -> XCUIApplication {
        launchApp(arguments: ["-seed-amounts", "YES", "-ui-appearance", appearance])
    }

    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    /// A food opens at its serving in grams with Serving, Package and the
    /// other sizes as presets; Package fills in 500 g and logs it. The next
    /// Add Food opens at the amount last logged, in the unit it was logged.
    @MainActor
    func testDefaultPresetsAndLastAmount() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        // 1. A 30 g serving: Serving and Package, then the 1 cup size.
        press("empty-meal-add-Dinner", in: app)
        press("entry-food-\(crackers)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "30")
        XCTAssertTrue(element("amount-preset-serving", in: app).label.contains("30"))
        XCTAssertTrue(element("amount-preset-package", in: app).label.contains("500"))
        XCTAssertTrue(element("amount-preset-0", in: app).label.contains("60"))
        attachScreenshot(named: "01 Amount opens at the serving", app: app)
        pressPreset("package", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "500")
        attachScreenshot(named: "02 Package preset", app: app)
        press("entry-save", in: app)
        XCTAssertTrue(waitForText("500 g", in: "entry-row-\(crackers)", app: app), "The Log didn't show the package's 500 g")

        // 2. It now opens at 500 g; 45 g typed in the Unit picker's grams
        // is logged.
        press("add-entry", in: app)
        press("entry-recent-\(crackers)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "500")
        setAmount("45", unit: "grams (g)", in: app)
        attachScreenshot(named: "03 45 g typed", app: app)
        press("entry-save", in: app)
        _ = element("entry-row-\(crackers)", in: app)

        // 3. And then at 45 g.
        press("add-entry", in: app)
        press("entry-recent-\(crackers)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "45")
        attachScreenshot(named: "04 Opens at the last amount", app: app)
    }

    /// The inspector (Mac and iPad) shows an entry stored as servings in
    /// grams. Selecting it and moving focus away saves nothing, so Undo
    /// stays unavailable (Mac); a preset saves one "Change Amount".
    @MainActor
    func testInspectorShowsGramsAndOnlySavesChanges() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        press("entry-row-\(chili)", in: app)
        let amount = element("inspector-amount", in: app)
        XCTAssertEqual(amount.stringValue, "310")
        XCTAssertTrue(element("amount-preset-serving", in: app).label.contains("310"))
        attachScreenshot(named: "10 Inspector shows the servings in grams", app: app)

        // Focus in and out of the field changes nothing.
        press(amount)
        press("entry-row-\(chili)", in: app)
        XCTAssertEqual(amount.stringValue, "310")
        #if os(macOS)
        XCTAssertFalse(undoIsAvailable(app, screenshot: "11 Edit > Undo after moving focus"), "Moving focus away saved the unchanged amount")
        #endif

        // The package preset is a change.
        pressPreset("package", in: app)
        XCTAssertEqual(element("inspector-amount", in: app).stringValue, "900")
        XCTAssertTrue(waitForText("1,365 kcal", in: "entry-row-\(chili)", app: app), "The Log row didn't follow the preset")
        #if os(macOS)
        XCTAssertTrue(undoIsAvailable(app, screenshot: "12 Edit > Undo Change Amount"), "The preset wasn't an undoable change")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("470 kcal", in: "entry-row-\(chili)", app: app), "Undo didn't restore the amount")
        XCTAssertEqual(element("inspector-amount", in: app).stringValue, "310")
        #endif
    }

    /// Turning Package on for one size turns it off for another.
    @MainActor
    func testPackageToggleIsExclusive() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        press("add-food", in: app)
        addServingSize(app)
        addServingSize(app)

        // Looked up each time: on iOS the lazy form scrolls between them.
        flip(packageToggle(0, in: app))
        XCTAssertTrue(waitForSwitch(packageToggle(0, in: app), on: true), "Package didn't turn on")
        flip(packageToggle(1, in: app))
        XCTAssertTrue(waitForSwitch(packageToggle(1, in: app), on: true), "Package didn't turn on for the second size")
        XCTAssertTrue(waitForSwitch(packageToggle(0, in: app), on: false), "Two sizes were packages")
        attachScreenshot(named: "20 Package on the second size only", app: app)
    }

    /// The amount screen with presets, the no-weight fallback, the
    /// inspector and the food form's Package toggle, in light and dark.
    @MainActor
    func testEvidenceAmountScreens() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        for appearance in ["light", "dark"] {
            // On iOS a sheet keeps the scheme it was presented in, so
            // switch before presenting.
            setAppearance(appearance, in: app)
            let name = appearance == "dark" ? "Dark" : "Light"

            // Each sheet is closed by saving.
            press("add-entry", in: app)
            pick(crackers, in: app)
            _ = element("amount-preset-package", in: app)
            attachScreenshot(named: "\(name) amount screen with presets", app: app)
            press("entry-save", in: app)
            _ = element("entry-row-\(crackers)", in: app)

            press("add-entry", in: app)
            pick(sourdough, in: app)
            _ = element("entry-amount", in: app)
            attachScreenshot(named: "\(name) amount screen without a weight", app: app)
            press("entry-save", in: app)
            _ = element("entry-row-\(sourdough)", in: app)

            if hasInspector {
                press("entry-row-\(chili)", in: app)
                _ = element("amount-preset-package", in: app)
                attachScreenshot(named: "\(name) inspector with presets", app: app)
            }
        }

        // The form's Package toggle, on for the crackers' box.
        setAppearance("light", in: app)
        select(section: "foods", title: "Foods", in: app)
        openForEditing(crackers, app: app)
        XCTAssertTrue(isOn(packageToggle(0, in: app)), "The box isn't marked as the package")
        attachScreenshot(named: "Food form Package toggle", app: app)
    }

    /// Edit… from a Foods row's context menu.
    @MainActor
    private func openForEditing(_ name: String, app: XCUIApplication) {
        let row = element("food-row-\(name)", in: app)
        #if os(macOS)
        row.rightClick()
        let item = app.menuItems.matching(NSPredicate(format: "title == %@", "Edit…")).firstMatch
        #else
        row.press(forDuration: 1)
        let item = app.buttons["Edit…"].firstMatch
        #endif
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Edit… missing for \(name)")
        press(item)
        _ = element("food-name", in: app)
    }

    // MARK: Helpers

    /// Presses Add Serving Size, scrolling to it on iOS.
    @MainActor
    private func addServingSize(_ app: XCUIApplication) {
        #if os(iOS)
        // The form is lazy: the button doesn't exist until it scrolls near.
        let button = app.descendants(matching: .any).matching(identifier: "food-add-serving-size").firstMatch
        for _ in 0..<12 {
            if button.exists && button.isHittable { break }
            app.swipeUp()
        }
        #else
        let button = element("food-add-serving-size", in: app)
        #endif
        press(button)
    }

    /// Picks a food in Add Food: under Recent once it has been logged, else
    /// under All Foods.
    @MainActor
    private func pick(_ food: String, in app: XCUIApplication) {
        let recent = app.descendants(matching: .any).matching(identifier: "entry-recent-\(food)").firstMatch
        press(recent.waitToExist(timeout: 3) ? recent : element("entry-food-\(food)", in: app))
    }

    /// The Package switch of the nth serving size, scrolled into view.
    @MainActor
    private func packageToggle(_ index: Int, in app: XCUIApplication) -> XCUIElement {
        #if os(iOS)
        // The form is lazy, and the row may be above or below the screen:
        // look down to the end of the form first, then back up.
        let toggle = app.descendants(matching: .any).matching(identifier: "food-serving-package-\(index)").firstMatch
        for _ in 0..<6 {
            if toggle.exists && toggle.isHittable { break }
            app.swipeUp()
        }
        for _ in 0..<12 {
            if toggle.exists && toggle.isHittable { break }
            app.swipeDown()
        }
        return toggle
        #else
        return element("food-serving-package-\(index)", in: app)
        #endif
    }

    /// Flips a switch. On iOS the middle of the row is its label, which
    /// doesn't flip it, so tap the switch at the trailing edge.
    @MainActor
    private func flip(_ toggle: XCUIElement) {
        #if os(iOS)
        let control = toggle.switches.firstMatch
        if control.exists {
            control.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        #else
        press(toggle)
        #endif
    }

    /// A switch's state: "1" on iOS, a number on macOS.
    @MainActor
    private func isOn(_ toggle: XCUIElement) -> Bool {
        if let number = toggle.value as? NSNumber { return number.boolValue }
        return toggle.stringValue == "1"
    }

    /// Waits until a switch shows `on`. A tapped switch's value changes a
    /// moment after the tap; packageToggle's loop used to give it that
    /// moment by reading the screen after it was done.
    @MainActor
    private func waitForSwitch(_ toggle: XCUIElement, on: Bool, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if isOn(toggle) == on { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return isOn(toggle) == on
    }

    /// Waits until the element's label or value contains `text`.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        let found = element(identifier, in: app)
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if found.label.contains(text) || found.stringValue?.contains(text) == true { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        print("waitForText: \(identifier) shows label \"\(found.label)\", value \"\(found.value ?? "")\"")
        return false
    }

    #if os(macOS)
    /// Whether Edit > Undo is enabled, with a screenshot of the menu.
    /// XCTest reads the item's title as plain "Undo" even when the menu
    /// shows the action name (see TodayTests), so the screenshot carries
    /// the name and the tests check what Undo does.
    @MainActor
    private func undoIsAvailable(_ app: XCUIApplication, screenshot name: String) -> Bool {
        app.menuBars.menuBarItems["Edit"].click()
        let item = app.menuBars.menuItems.matching(NSPredicate(format: "title BEGINSWITH 'Undo'")).firstMatch
        XCTAssertTrue(item.waitToExist(timeout: 10), "Edit > Undo missing")
        let enabled = item.isEnabled
        attachFullScreenshot(named: name)
        app.typeKey(.escape, modifierFlags: [])
        // A ⌘Z typed while the menu is still closing can be lost.
        _ = item.waitForNonExistence(timeout: 5)
        return enabled
    }
    #endif
}
