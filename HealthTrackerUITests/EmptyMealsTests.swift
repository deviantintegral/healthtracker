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

    /// A day with nothing logged shows the four empty meals at their
    /// typical times: Breakfast 8:00, Lunch 12:00, Snack 15:00, Dinner 18:00.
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

        // Another day: every empty meal at its type's typical time.
        previousDay(app)
        // The 12- or 24-hour clock, whichever the system uses.
        for (type, times) in [("Breakfast", ["8:00"]), ("Lunch", ["12:00"]), ("Dinner", ["6:00", "18:00"]), ("Snack", ["3:00", "15:00"])] {
            let header = displayedText("empty-meal-\(type)", in: app)
            XCTAssertTrue(times.contains { header.contains($0) }, "\(type) isn't at \(times[0]): \(header)")
        }
        attachScreenshot(named: "03 Yesterday with typical times", app: app)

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
            _ = element("meal-save", in: app)
            press("meal-save", in: app)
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
        press("entry-save", in: app)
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

        // + adds an unsaved meal: a second Lunch, shown empty next to the
        // logged one, and gone after a change of day.
        openNewMeal(app)
        type("Leftovers", into: "meal-note", in: app)
        attachScreenshot(named: "08 New Meal form", app: app)
        press("meal-save", in: app)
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
