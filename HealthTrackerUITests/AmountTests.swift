import XCTest
#if os(iOS)
import UIKit
#endif

/// The amount screen's units (grams, millilitres and the food's named
/// sizes), its ½ stepper and the Package toggle (`-seed-amounts`): oat
/// crackers (30 g serving, 500 g package, 1 cup of 60 g), sourdough with a
/// "1 slice" serving and no weight, and a chicken chili (310 g serving,
/// 900 g package) logged today at lunch as one serving. Reference milk
/// (CNF) offers millilitres from its measured 250 ml.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class AmountTests: XCTestCase {
    private let crackers = "Oat crackers"
    private let sourdough = "Sourdough toast"
    private let chili = "Chicken chili"
    private let milk = "cnf:61"
    private let milkName = "Milk, fluid, partly skimmed, 2% M.F."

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

    /// A food with a label serving opens at one of it; the stepper makes
    /// it 1.5, which is logged as servings. The next Add Food opens at 1.5
    /// servings; switching to grams shows 45, which is logged, and the
    /// next opens at 45 g.
    @MainActor
    func testServingsStepperAndLastUnit() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        // 1. One serving, stepped to 1.5 (195 kcal).
        press("empty-meal-add-Dinner", in: app)
        press("entry-food-\(crackers)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "1")
        XCTAssertTrue(waitForText("Serving (30 g)", in: "amount-unit", app: app), "The amount screen didn't open at the serving")
        attachScreenshot(named: "01 Amount opens at one serving", app: app)
        stepAmount(up: true, in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "1.5")
        XCTAssertTrue(waitForText("195 kcal", in: "amount-energy", app: app), "Energy didn't follow the stepper")
        attachScreenshot(named: "02 Stepped to 1.5 servings", app: app)
        saveAndCloseAddFood(in: app)
        XCTAssertTrue(waitForText("1.5 servings · 45 g", in: "entry-row-\(crackers)", app: app), "The Log didn't show 1.5 servings")

        // 2. It opens at 1.5 servings again; grams show the same 45 g.
        press("add-entry", in: app)
        press("entry-recent-\(crackers)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "1.5")
        chooseUnit("grams (g)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "45")
        attachScreenshot(named: "03 Switched to grams", app: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(crackers)", in: app)

        // 3. And then at 45 g.
        press("add-entry", in: app)
        press("entry-recent-\(crackers)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "45")
        attachScreenshot(named: "04 Opens at the last unit", app: app)
    }

    /// Reference milk offers millilitres from its source's 250 ml measure
    /// and opens at 100 ml; 250 ml is logged.
    @MainActor
    func testReferenceMilkInMillilitres() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Dinner", in: app)
        search("milk fluid partly skimmed 2%", in: app)
        press("entry-reference-\(milk)", in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "100")
        XCTAssertTrue(waitForText("millilitres", in: "amount-unit", app: app), "Milk didn't open in millilitres")
        attachScreenshot(named: "05 Reference milk in millilitres", app: app)
        setAmount("250", in: app)
        saveAndCloseAddFood(in: app)
        XCTAssertTrue(waitForText("250 ml", in: "entry-row-\(milkName)", app: app), "The Log didn't show 250 ml of milk")
    }

    /// A size with no weight is named for the amount: "slice" for one of
    /// the toast's "1 slice", "slices" for 1.5, which the Log shows as
    /// "1.5 slices" (issue #306).
    @MainActor
    func testSizeWithoutWeightIsNamedForTheAmount() {
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Dinner", in: app)
        pick(sourdough, in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "1")
        XCTAssertTrue(waitForText("slice", in: "amount-unit", app: app), "The unit isn't the slice")
        let unit = element("amount-unit", in: app)
        XCTAssertFalse(unit.label.contains("slices") || unit.stringValue?.contains("slices") == true, "One slice reads as slices")
        stepAmount(up: true, in: app)
        XCTAssertEqual(element("entry-amount", in: app).stringValue, "1.5")
        XCTAssertTrue(waitForText("slices", in: "amount-unit", app: app), "The unit didn't become slices")
        saveAndCloseAddFood(in: app)
        XCTAssertTrue(waitForText("1.5 slices", in: "entry-row-\(sourdough)", app: app), "The Log didn't show 1.5 slices")
    }

    /// The inspector (Mac and iPad) shows an entry as stored, in servings.
    /// Selecting it and moving focus away saves nothing, so Undo stays
    /// unavailable (Mac); a stepper tap saves one "Change Amount".
    @MainActor
    func testInspectorShowsServingsAndOnlySavesChanges() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launch(appearance: "light")
        select(section: "log", title: "Log", in: app)

        press("entry-row-\(chili)", in: app)
        let amount = element("inspector-amount", in: app)
        XCTAssertEqual(amount.stringValue, "1")
        attachScreenshot(named: "10 Inspector shows one serving", app: app)

        // Focus in and out of the field changes nothing.
        press(amount)
        press("entry-row-\(chili)", in: app)
        XCTAssertEqual(amount.stringValue, "1")
        #if os(macOS)
        XCTAssertFalse(undoIsAvailable(app, screenshot: "11 Edit > Undo after moving focus"), "Moving focus away saved the unchanged amount")
        #endif

        // A stepper tap is a change: 1.5 × 470 kcal.
        stepAmount(up: true, in: app)
        XCTAssertEqual(element("inspector-amount", in: app).stringValue, "1.5")
        XCTAssertTrue(waitForText("705 kcal", in: "entry-row-\(chili)", app: app), "The Log row didn't follow the stepper")
        #if os(macOS)
        XCTAssertTrue(undoIsAvailable(app, screenshot: "12 Edit > Undo Change Amount"), "The stepper wasn't an undoable change")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("470 kcal", in: "entry-row-\(chili)", app: app), "Undo didn't restore the amount")
        XCTAssertEqual(element("inspector-amount", in: app).stringValue, "1")
        #endif
    }

    /// Turning Package on for one size turns it off for another.
    @MainActor
    func testPackageToggleIsExclusive() {
        let app = launch(appearance: "light")
        select(section: "foods", title: "Foods", in: app)
        pressFoodsAddItem("add-food", in: app)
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

    /// The amount screen at a named size with the stepper, the no-weight
    /// fallback, reference milk in millilitres, the inspector and the food
    /// form's Package toggle, in light and dark.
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
            _ = element("amount-stepper", in: app)
            attachScreenshot(named: "\(name) amount screen at a serving", app: app)
            saveAndCloseAddFood(in: app)
            _ = element("entry-row-\(crackers)", in: app)

            press("add-entry", in: app)
            pick(sourdough, in: app)
            _ = element("entry-amount", in: app)
            attachScreenshot(named: "\(name) amount screen without a weight", app: app)
            saveAndCloseAddFood(in: app)
            _ = element("entry-row-\(sourdough)", in: app)

            press("add-entry", in: app)
            pickMilk(in: app)
            _ = element("entry-amount", in: app)
            attachScreenshot(named: "\(name) reference milk in millilitres", app: app)
            saveAndCloseAddFood(in: app)
            _ = element("entry-row-\(milkName)", in: app)

            if hasInspector {
                press("entry-row-\(chili)", in: app)
                _ = element("amount-stepper", in: app)
                attachScreenshot(named: "\(name) inspector at a serving", app: app)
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
    /// under My Foods.
    @MainActor
    private func pick(_ food: String, in app: XCUIApplication) {
        let recent = app.descendants(matching: .any).matching(identifier: "entry-recent-\(food)").firstMatch
        press(recent.waitToExist(timeout: 3) ? recent : element("entry-food-\(food)", in: app))
    }

    /// Searches for the reference milk and picks it: the reference row the
    /// first time, then the user's copy, which search lists instead.
    @MainActor
    private func pickMilk(in app: XCUIApplication) {
        search("milk fluid partly skimmed 2%", in: app)
        let reference = app.descendants(matching: .any).matching(identifier: "entry-reference-\(milk)").firstMatch
        press(reference.waitToExist(timeout: 5) ? reference : element("entry-food-\(milkName)", in: app))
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
