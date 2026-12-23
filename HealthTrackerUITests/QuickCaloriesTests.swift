import XCTest
#if os(iOS)
import UIKit
#endif

/// Quick Calories: logging energy without a food, from Add Food's toolbar,
/// a meal's ⋯ menu and (on the Mac) Food > Log Quick Calories… (⌥⌘E), and
/// editing the entry afterwards.
///
/// The gate tests use an empty store (Add Food shows its No Foods state) or
/// `-seed-empty-meals` (today's Breakfast and Lunch logged, Dinner empty).
/// UI tests run at about 12:30 local time (`middayTimeZone`), so Add Food
/// from the + menu logs to Lunch.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class QuickCaloriesTests: XCTestCase {
    /// Matches none of the seeded foods and no reference food.
    private let noMatch = "Qzxjv"
    /// The name the evidence test gives the entry it logs from the search.
    private let loggedName = "Food Truck Tacos"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Mac and iPad edit entries in the inspector; iPhone uses a sheet.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    // MARK: Gate tests

    /// Pizza at 260 kcal × 2 from Add Food's toolbar: the form's total is
    /// 520 kcal, and the new Lunch shows 520 kcal. Add Food stays open with
    /// its banner.
    @MainActor
    func testLogQuickCaloriesFromAddFood() {
        let app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        chooseFromLogAddMenu("log-add-food", in: app)

        // Nothing to pick from: the No Foods state offers it too, and so
        // does the toolbar.
        _ = element("entry-empty-quick-calories", in: app)
        pressToolbarButton("entry-quick-calories", label: "Quick Calories", in: app)

        // Log needs an energy.
        let log = element("quick-calories-log", in: app)
        XCTAssertFalse(log.isEnabled, "Log is enabled without an energy")
        type("Pizza", into: "quick-calories-name", in: app)
        setAmount("260", identifier: "quick-calories-energy", in: app)
        setAmount("2", identifier: "quick-calories-servings", in: app)
        XCTAssertTrue(
            element("quick-calories-total", in: app).wait(for: \.[showing: "520 kcal"], toEqual: true, timeout: 10),
            "The total isn't 520 kcal: \(displayedText("quick-calories-total", in: app))")
        attachScreenshot(named: "01 Pizza, 260 kcal × 2", app: app)
        XCTAssertTrue(log.wait(for: \.isEnabled, toEqual: true, timeout: 10), "Log stayed disabled")
        press(log)

        // Back in Add Food, with the banner.
        closeAddFood(in: app)
        _ = element("entry-row-Pizza", in: app)
        assertEnergy("520 kcal", of: "Lunch", in: app)
        attachScreenshot(named: "02 Lunch with 520 kcal of Pizza", app: app)
    }

    /// From an empty meal's ⋯ menu (which saves the meal with its first
    /// entry), then from the saved meal's: a nameless entry is "Quick
    /// Calories".
    @MainActor
    func testLogQuickCaloriesFromMealMenus() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        _ = element("empty-meal-Dinner", in: app)

        chooseQuickCalories(fromMenu: "empty-meal-actions-Dinner", in: app)
        type("Pasta", into: "quick-calories-name", in: app)
        setAmount("180", identifier: "quick-calories-energy", in: app)
        attachScreenshot(named: "03 Quick Calories for the empty Dinner", app: app)
        press("quick-calories-log", in: app)
        waitUntilGone("quick-calories-log", in: app)
        waitUntilGone("empty-meal-Dinner", in: app)
        _ = element("entry-row-Pasta", in: app)
        assertEnergy("180 kcal", of: "Dinner", in: app)

        chooseQuickCalories(fromMenu: "meal-actions-Dinner", in: app)
        setAmount("100", identifier: "quick-calories-energy", in: app)
        press("quick-calories-log", in: app)
        waitUntilGone("quick-calories-log", in: app)
        _ = element("entry-row-Quick Calories", in: app)
        assertEnergy("280 kcal", of: "Dinner", in: app)
        attachScreenshot(named: "04 Dinner with two quick entries", app: app)

        // Cancel logs nothing.
        chooseQuickCalories(fromMenu: "meal-actions-Dinner", in: app)
        setAmount("999", identifier: "quick-calories-energy", in: app)
        press("quick-calories-cancel", in: app)
        waitUntilGone("quick-calories-cancel", in: app)
        assertEnergy("280 kcal", of: "Dinner", in: app)
    }

    /// Edits a quick entry: in the inspector on Mac and iPad (saved when
    /// focus or Return leaves the field, and Undo reverts it on the Mac), in
    /// the sheet on iPhone. A Mac also logs it through Food > Log Quick
    /// Calories…, which uses the current hour's meal.
    @MainActor
    func testEditQuickCaloriesEntry() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)

        #if os(macOS)
        app.menuBars.menuBarItems["Food"].click()
        let command = app.menuBars.menuItems["Log Quick Calories…"]
        XCTAssertTrue(command.waitToExist(timeout: 10), "Food > Log Quick Calories… missing")
        command.click()
        #else
        chooseQuickCalories(fromMenu: "meal-actions-Lunch", in: app)
        #endif
        type("Pizza", into: "quick-calories-name", in: app)
        setAmount("260", identifier: "quick-calories-energy", in: app)
        setAmount("2", identifier: "quick-calories-servings", in: app)
        press("quick-calories-log", in: app)
        waitUntilGone("quick-calories-log", in: app)
        _ = element("entry-row-Pizza", in: app)
        // Lunch already had the salad: 470 + 520.
        assertEnergy("990 kcal", of: "Lunch", in: app)

        if hasInspector {
            press("entry-row-Pizza", in: app)
            XCTAssertEqual(element("quick-calories-energy", in: app).value as? String, "260", "The inspector doesn't show the stored energy")
            attachScreenshot(named: "05 Inspector for a quick entry", app: app)
            replaceText(in: element("quick-calories-energy", in: app), with: "300")
            assertEnergy("1,070 kcal", of: "Lunch", in: app)
            #if os(macOS)
            // One Undo puts the old energy back in the Log, and the inspector
            // shows it when the entry is selected again (the edited field
            // keeps its text while it has focus).
            app.typeKey("z", modifierFlags: .command)
            assertEnergy("990 kcal", of: "Lunch", in: app)
            press("entry-row-Chicken Caesar Salad", in: app)
            press("entry-row-Pizza", in: app)
            XCTAssertTrue(
                element("quick-calories-energy", in: app).wait(for: \.stringValue, toEqual: "260", timeout: 10),
                "Undo didn't restore the energy in the inspector")
            attachScreenshot(named: "06 Energy change undone", app: app)
            #endif
        } else {
            press("entry-row-Pizza", in: app)
            let energy = element("quick-calories-energy", in: app)
            XCTAssertEqual(energy.value as? String, "260", "The sheet doesn't show the stored energy")
            attachScreenshot(named: "05 Edit Quick Calories", app: app)
            setAmount("300", identifier: "quick-calories-energy", in: app)
            press("quick-calories-log", in: app)
            waitUntilGone("quick-calories-log", in: app)
            assertEnergy("1,070 kcal", of: "Lunch", in: app)
            #if os(iOS)
            // Delete from Log, in the same sheet.
            press("entry-row-Pizza", in: app)
            let delete = app.buttons.matching(identifier: "entry-editor-delete").firstMatch
            scroll(to: delete, in: app)
            press(delete)
            waitUntilGone("quick-calories-log", in: app)
            assertEnergy("470 kcal", of: "Lunch", in: app)
            #endif
        }
    }

    // MARK: Evidence

    /// The screens in light and dark, for the PR: the meal menu, the empty
    /// and filled form, Add Food's no-results state with its Quick Calories
    /// action, and edit mode. Only takes screenshots (the gate tests above
    /// check the behaviour).
    @MainActor
    func testEvidenceQuickCalories() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        captureScreens(scheme: "light", emptyMeal: "Dinner", in: app)
        // On iOS a sheet takes the scheme it is presented with, so switch
        // before presenting the next.
        setAppearance("dark", in: app)
        captureScreens(scheme: "dark", emptyMeal: "Snack", in: app)
    }

    /// The form and Add Food's no-results state at a larger text size.
    @MainActor
    func testEvidenceQuickCaloriesLargerText() {
        let app = launchApp(arguments: [
            "-seed-empty-meals", "YES", "-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL",
        ])
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        chooseQuickCalories(fromMenu: "meal-actions-Lunch", in: app)
        setAmount("260", identifier: "quick-calories-energy", in: app)
        setAmount("2", identifier: "quick-calories-servings", in: app)
        _ = element("quick-calories-total", in: app)
        attachScreenshot(named: "Larger text filled form", app: app)
        press("quick-calories-cancel", in: app)
        waitUntilGone("quick-calories-cancel", in: app)

        press("empty-meal-add-Dinner", in: app)
        search(noMatch, in: app)
        _ = element("entry-no-results-quick-calories", in: app)
        attachScreenshot(named: "Larger text no results", app: app)
    }

    /// One pass of the evidence screens. Logs an entry into `emptyMeal`
    /// through Add Food's no-results action, then opens it in edit mode.
    @MainActor
    private func captureScreens(scheme: String, emptyMeal: String, in app: XCUIApplication) {
        // The meal menu, then the empty form and the filled form from it.
        let menu = element("meal-actions-Lunch", in: app)
        press(menu)
        let item = quickCaloriesMenuItem(of: menu, in: app)
        XCTAssertTrue(item.waitToExist(timeout: 10), "Log Quick Calories… missing")
        // The menu animates open on iOS; a screenshot mid-animation is blurred.
        waitUntilSettled(item)
        attachFullScreenshot(named: "Meal menu, \(scheme)")
        press(item)
        _ = element("quick-calories-energy", in: app)
        attachScreenshot(named: "Empty form, \(scheme)", app: app)
        type("Pizza", into: "quick-calories-name", in: app)
        setAmount("260", identifier: "quick-calories-energy", in: app)
        setAmount("2", identifier: "quick-calories-servings", in: app)
        _ = element("quick-calories-total", in: app)
        attachScreenshot(named: "Filled form with total, \(scheme)", app: app)
        press("quick-calories-cancel", in: app)
        waitUntilGone("quick-calories-cancel", in: app)

        // Add Food's no-results state, then its Quick Calories action: the
        // form starts with the search as its name. This is the flow the
        // PR's video follows.
        press("empty-meal-add-\(emptyMeal)", in: app)
        search(noMatch, in: app)
        _ = element("entry-no-results-quick-calories", in: app)
        attachScreenshot(named: "Add Food no results, \(scheme)", app: app)
        press("entry-no-results-quick-calories", in: app)
        let name = element("quick-calories-name", in: app)
        XCTAssertEqual(name.value as? String, noMatch, "The form isn't named from the search")
        // A realistic name for the screenshots that follow.
        replaceText(in: name, with: loggedName)
        setAmount("180", identifier: "quick-calories-energy", in: app)
        attachScreenshot(named: "Form from no results, \(scheme)", app: app)
        press("quick-calories-log", in: app)
        closeAddFood(in: app)
        _ = element("entry-row-\(loggedName)", in: app)
        attachScreenshot(named: "\(emptyMeal) after the log, \(scheme)", app: app)

        // Edit mode.
        press("entry-row-\(loggedName)", in: app)
        _ = element("quick-calories-energy", in: app)
        attachScreenshot(named: "Edit mode, \(scheme)", app: app)
        if !hasInspector {
            press("quick-calories-cancel", in: app)
            waitUntilGone("quick-calories-cancel", in: app)
        }
        #if os(macOS)
        // Move the selection off the entry, for the next pass.
        press("entry-row-Chicken Caesar Salad", in: app)
        #endif
    }

    // MARK: Helpers

    /// "Log Quick Calories…" in the open menu of `button`. On macOS it is
    /// looked up under the button: the Food menu has an item of the same
    /// name, and `app.menuItems` would find that one first.
    @MainActor
    private func quickCaloriesMenuItem(of button: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        button.menuItems["Log Quick Calories…"].firstMatch
        #else
        app.buttons["Log Quick Calories…"].firstMatch
        #endif
    }

    /// Opens the meal menu `identifier` and chooses Log Quick Calories…,
    /// then waits for the form.
    @MainActor
    private func chooseQuickCalories(fromMenu identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element(identifier, in: app, file: file, line: line)
        press(button)
        let item = quickCaloriesMenuItem(of: button, in: app)
        XCTAssertTrue(item.waitToExist(timeout: 10), "Log Quick Calories… missing from the menu", file: file, line: line)
        press(item)
        _ = element("quick-calories-energy", in: app, file: file, line: line)
    }

    /// Asserts a saved meal's header shows `text` as its energy.
    @MainActor
    private func assertEnergy(_ text: String, of meal: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let energy = element("meal-energy-\(meal)", in: app, file: file, line: line)
        XCTAssertTrue(
            energy.wait(for: \.[showing: text], toEqual: true, timeout: 10),
            "\(meal) shows \(displayedText("meal-energy-\(meal)", in: app)), not \(text)", file: file, line: line)
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        let element = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(element.waitToDisappear(timeout: timeout), "\(identifier) still shown", file: file, line: line)
    }

    /// Replaces an inspector field's text and presses Return, which saves it.
    @MainActor
    private func replaceText(in field: XCUIElement, with text: String) {
        press(field)
        #if os(macOS)
        field.typeKey("a", modifierFlags: .command)
        #else
        field.doubleTap()
        #endif
        field.typeText(text + XCUIKeyboardKey.return.rawValue)
    }
}
