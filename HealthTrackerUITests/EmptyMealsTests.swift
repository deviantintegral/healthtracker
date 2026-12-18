import XCTest
#if os(iOS)
import UIKit
#endif

/// Empty meals in the Log: one per meal type the day hasn't logged, saved
/// only with their first food, and extra unsaved meals from +.
///
/// `-seed-empty-meals` logs today's breakfast (Greek Yogurt) and lunch
/// (Chicken Caesar Salad). UI tests run at about 12:30 local time
/// (`middayTimeZone`), so + defaults to Lunch.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class EmptyMealsTests: XCTestCase {
    private let types = ["Breakfast", "Lunch", "Dinner", "Snack"]
    private let dinnerFood = "Salmon with Rice"

    override func setUp() {
        continueAfterFailure = false
    }

    /// A day with nothing logged shows the four empty meals in the order
    /// of their typical times: Breakfast, Lunch, Snack, Dinner.
    @MainActor
    func testEmptyDayShowsAnEmptyMealPerType() {
        let app = launchApp()
        select(section: "log", title: "Log", in: app)
        let tops = ["Breakfast", "Lunch", "Snack", "Dinner"].map { element("empty-meal-\($0)", in: app).frame.minY }
        XCTAssertEqual(tops, tops.sorted(), "Empty meals aren't in Breakfast, Lunch, Snack, Dinner order")
        XCTAssertFalse(exists("meal-header", in: app), "An empty store shows a saved meal")
        attachScreenshot(named: "01 Empty day", app: app)
    }

    @MainActor
    func testEmptyMealsAlongsideSavedOnesAndTheFirstFoodSavesTheMeal() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)

        // Today: Breakfast and Lunch are logged, so only Dinner and Snack
        // are empty.
        _ = element("entry-row-Greek Yogurt", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        _ = element("empty-meal-Dinner", in: app)
        _ = element("empty-meal-Snack", in: app)
        XCTAssertFalse(exists("empty-meal-Breakfast", in: app))
        XCTAssertFalse(exists("empty-meal-Lunch", in: app))
        // Today's empty meals have no time of their own yet: just the name.
        XCTAssertFalse(displayedText("empty-meal-Dinner", in: app).contains(":"), "Today's empty Dinner shows a time")
        attachScreenshot(named: "02 Today with saved and empty meals", app: app)

        // Another day: no time there either (issue #312), in the order of
        // the types' typical times.
        previousDay(app)
        for type in types {
            let header = displayedText("empty-meal-\(type)", in: app)
            XCTAssertFalse(header.contains(":") || header.contains("kcal"), "Yesterday's empty \(type) shows a time or energy: \(header)")
        }
        let tops = ["Breakfast", "Lunch", "Snack", "Dinner"].map { element("empty-meal-\($0)", in: app).frame.minY }
        XCTAssertEqual(tops, tops.sorted(), "Yesterday's empty meals aren't in Breakfast, Lunch, Snack, Dinner order")
        attachScreenshot(named: "03 Yesterday with names only", app: app)

        // Edit Meal… is the empty meal's only action. (Moved here from the
        // dark-mode evidence test, which only takes screenshots.)
        press("empty-meal-actions-Breakfast", in: app)
        #if os(macOS)
        let edit = app.menuItems["Edit Meal…"].firstMatch
        #else
        let edit = app.buttons["Edit Meal…"].firstMatch
        #endif
        XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit Meal… missing")
        press(edit)
        if hasInspector {
            // The inspector edits it in place (InspectorTests covers it).
            _ = element("inspector-meal-time", in: app)
        } else {
            // The day is fixed, so the form asks only for a time: Save
            // keeps the 8:00 it showed, and the header now shows it.
            _ = element("meal-save", in: app)
            attachScreenshot(named: "03a Edit Meal with a time only", app: app)
            press("meal-save", in: app)
            XCTAssertTrue(
                element("empty-meal-Breakfast", in: app).wait(for: \.[showing: "8:00"], toEqual: true, timeout: 10),
                "An empty meal with a time the user set doesn't show it")
            attachScreenshot(named: "03b Empty meal with a set time", app: app)
        }
        _ = element("empty-meal-Breakfast", in: app)

        // The empty Dinner's Add Food saves Dinner with the food.
        nextDay(app)
        _ = element("empty-meal-Dinner", in: app)
        attachScreenshot(named: "04 Empty Dinner", app: app)
        press("empty-meal-add-Dinner", in: app)
        _ = element("entry-food-\(dinnerFood)", in: app)
        attachScreenshot(named: "05 Add Food for Dinner", app: app)
        press("entry-food-\(dinnerFood)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "06 Dinner amount", app: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(dinnerFood)", in: app)
        _ = element("meal-actions-Dinner", in: app)
        waitUntilGone("empty-meal-Dinner", in: app)
        attachScreenshot(named: "07 Dinner saved with its first food", app: app)
        #if os(macOS)
        // One undo removes the meal and its food; the empty Dinner returns.
        app.typeKey("z", modifierFlags: .command)
        waitUntilGone("entry-row-\(dinnerFood)", in: app)
        _ = element("empty-meal-Dinner", in: app)
        XCTAssertFalse(exists("meal-actions-Dinner", in: app), "Undo left the Dinner meal behind")
        #endif

        // + adds an unsaved meal, a second Lunch, and its Save goes
        // straight on to Add Food for it (issue #312). Cancelled there, it
        // is shown empty next to the logged one, and gone after a change
        // of day.
        openNewMeal(app)
        type("Leftovers", into: "meal-note", in: app)
        attachScreenshot(named: "08 New Meal form", app: app)
        press("meal-save", in: app)
        _ = element("entry-food-\(dinnerFood)", in: app)
        XCTAssertFalse(exists("meal-save", in: app), "New Meal is still open")
        attachScreenshot(named: "08a Add Food after New Meal", app: app)
        press("entry-cancel", in: app)
        _ = element("empty-meal-Lunch", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        attachScreenshot(named: "09 Unsaved extra Lunch", app: app)
        previousDay(app)
        nextDay(app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        XCTAssertFalse(exists("empty-meal-Lunch", in: app), "The unsaved Lunch survived a change of day")
    }

    /// The new screens in dark mode, with a larger text size on iOS, for
    /// the PR's evidence. An evidence test: it only takes screenshots (the
    /// Edit Meal… check it used to make is in the gate test above).
    @MainActor
    func testEvidenceDarkModeScreenshots() {
        let app = launchApp(arguments: [
            "-seed-empty-meals", "YES", "-ui-appearance", "dark",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL",
        ])
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Greek Yogurt", in: app)
        attachScreenshot(named: "Dark today with saved and empty meals", app: app)

        previousDay(app)
        _ = element("empty-meal-Breakfast", in: app)
        attachScreenshot(named: "Dark yesterday with typical times", app: app)

        // Edit Meal… is the empty meal's only action.
        press("empty-meal-actions-Breakfast", in: app)
        #if os(macOS)
        let edit = app.menuItems["Edit Meal…"].firstMatch
        #else
        let edit = app.buttons["Edit Meal…"].firstMatch
        #endif
        XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit Meal… missing")
        press(edit)
        if hasInspector {
            // The inspector edits it in place (InspectorTests covers it).
            _ = element("inspector-meal-time", in: app)
            attachScreenshot(named: "Dark Edit Meal for an empty Breakfast", app: app)
        } else {
            _ = element("meal-save", in: app)
            attachScreenshot(named: "Dark Edit Meal for an empty Breakfast", app: app)
            press("meal-save", in: app)
        }
        _ = element("empty-meal-Breakfast", in: app)
    }

    /// Mac and iPad edit meals in the inspector; iPhone uses the sheet.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    // MARK: Helpers

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval = 10) {
        let element = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(element.waitToDisappear(timeout: timeout), "\(identifier) still shown")
    }

    /// File > New Meal on macOS (the toolbar button sometimes doesn't
    /// present its sheet there, issue #34); the toolbar + on iOS.
    @MainActor
    private func openNewMeal(_ app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["New Meal"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "File > New Meal missing")
        item.click()
        #else
        chooseFromLogAddMenu("add-meal", in: app)
        #endif
        _ = element("meal-save", in: app)
    }

    @MainActor
    private func previousDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        press(app.buttons["Previous Day"].firstMatch)
        #endif
    }

    @MainActor
    private func nextDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("]", modifierFlags: .command)
        #else
        press(app.buttons["Next Day"].firstMatch)
        #endif
    }
}
