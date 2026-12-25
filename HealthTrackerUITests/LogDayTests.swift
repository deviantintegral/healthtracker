import XCTest
#if os(iOS)
import UIKit
#endif

/// The Log's day view (plan 71), with `-seed-log-day`: a 2,000 kcal goal;
/// today's Breakfast 8:00 (Oatmeal), Lunch 12:00 (Turkey Sandwich, Greek
/// Yogurt), Snack 15:00 (Apple) and Dinner 18:00 (Salmon with Rice), 1,401
/// kcal; yesterday's Lunch and Dinner, 2,176 kcal (over the goal); and a
/// Lunch five days ago, before the goal. UI tests run between 12:00 and
/// 13:00, so the + menu's Add Food goes to Lunch.
final class LogDayTests: XCTestCase {
    private let meals = ["Breakfast", "Lunch", "Dinner", "Snack"]

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    @MainActor
    private func launch(appearance: String = "light", arguments: [String] = []) -> XCUIApplication {
        let app = launchApp(arguments: ["-seed-log-day", "YES", "-ui-appearance", appearance] + arguments)
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Oatmeal", in: app)
        return app
    }

    // MARK: Gate tests

    /// The day bar names the day, the summary line shows eaten and left
    /// (or over), and meals are listed by time: the 3 pm Snack above the
    /// 6 pm Dinner.
    @MainActor
    func testDayLabelSummaryAndMealsByTime() {
        let app = launch()
        XCTAssertTrue(element("log-day-label", in: app).label.hasPrefix("Today,"), "The day bar doesn't say Today")
        XCTAssertTrue(waitForText("1,401 kcal eaten · 599 kcal left", in: "log-calorie-summary", app: app), "Today's summary line is wrong")
        let snack = header("Snack", in: app)
        let dinner = header("Dinner", in: app)
        XCTAssertLessThan(snack.frame.minY, dinner.frame.minY, "The 3 pm Snack isn't above the 6 pm Dinner")
        attachScreenshot(named: "Log Day 01 Today by time", app: app)

        previousDay(app)
        XCTAssertTrue(waitForLabel("Yesterday,", app: app), "The day bar doesn't say Yesterday")
        XCTAssertTrue(waitForText("2,176 kcal eaten · 176 kcal over", in: "log-calorie-summary", app: app), "Yesterday's summary isn't over")
        attachScreenshot(named: "Log Day 02 Yesterday over the goal", app: app)

        // Five days ago, before the goal: eaten only.
        for _ in 0..<4 { previousDay(app) }
        XCTAssertTrue(waitForText("475 kcal eaten", in: "log-calorie-summary", app: app), "A day without a goal doesn't show eaten only")
        XCTAssertFalse(displayedText("log-calorie-summary", in: app).contains("left"), "A day without a goal shows calories left")
    }

    /// The + menu's Add Food opens Add Food for the current hour's meal
    /// (Lunch); the logged food then shows in the summary line.
    @MainActor
    func testAddFoodFromThePlusMenu() {
        let app = launch()
        press("log-add-menu", in: app)
        let item = app.descendants(matching: .any).matching(identifier: "log-add-food").firstMatch
        XCTAssertTrue(item.waitToExist(timeout: 10), "Add Food missing from the + menu")
        XCTAssertTrue(item.label.contains("Add Food to Lunch") || (item.value as? String)?.contains("Add Food to Lunch") == true || item.title.contains("Add Food to Lunch"), "+ doesn't offer Add Food to Lunch: \(item.label)")
        attachFullScreenshot(named: "Log Day 03 The + menu")
        waitUntilSettled(item)
        press(item)
        // Apple was logged today, so it's under Recent.
        press("entry-recent-Apple", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        XCTAssertTrue(waitForMeal("Lunch", of: "Apple", in: app, count: 2), "Apple wasn't logged to Lunch")
        XCTAssertTrue(waitForText("1,496 kcal eaten · 504 kcal left", in: "log-calorie-summary", app: app), "The summary didn't follow the new food")
    }

    /// Move To in a food's context menu moves it to another meal; one undo
    /// (⌘Z, on iPhone and iPad from a hardware keyboard) puts it back.
    @MainActor
    func testMoveToMovesAFood() {
        let app = launch()
        openContextMenu(of: element("entry-row-Apple", in: app))
        let moveTo = menuItem("Move To", in: app)
        #if os(macOS)
        // A submenu opens on hover.
        moveTo.hover()
        #else
        press(moveTo)
        #endif
        let lunch = menuItem("Lunch", in: app)
        attachFullScreenshot(named: "Log Day 04 Move To open")
        waitUntilSettled(lunch)
        press(lunch)
        XCTAssertTrue(waitForMeal("Lunch", of: "Apple", in: app), "Move To didn't move Apple to Lunch")
        // Snack was emptied, so it's deleted and its empty meal shows.
        _ = element("empty-meal-Snack", in: app)
        attachScreenshot(named: "Log Day 05 After Move To", app: app)
        undo(in: app) { waitForMeal("Snack", of: "Apple", in: app, timeout: $0) }
        XCTAssertTrue(waitForMeal("Snack", of: "Apple", in: app), "Undo didn't put Apple back in Snack")
    }

    /// The logged-food editor's Meal field fills the day's unsaved meal of
    /// that type, as Move To does, rather than storing a second meal
    /// beside it (issue #354). With `-seed-empty-meals`: today's Breakfast
    /// (Greek Yogurt) and Lunch are logged, Dinner and Snack aren't.
    @MainActor
    func testEditorMoveFillsAnUnsavedMeal() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Greek Yogurt", in: app)

        // New Meal: an unsaved Dinner with a time of its own. Its Save
        // goes on to Add Food, cancelled here.
        #if os(macOS)
        app.menuBars.menuBarItems["File"].click()
        let newMeal = app.menuBars.menuItems["New Meal"]
        XCTAssertTrue(newMeal.waitToExist(timeout: 10), "File > New Meal missing")
        newMeal.click()
        #else
        chooseFromLogAddMenu("add-meal", in: app)
        #endif
        _ = element("meal-save", in: app)
        choose("Dinner", in: "meal-type", app: app)
        press("meal-save", in: app)
        press("entry-cancel", in: app)
        XCTAssertTrue(
            element("empty-meal-Dinner", in: app).wait(for: \.[showing: ":"], toEqual: true, timeout: 10),
            "The unsaved Dinner doesn't show the time it was given")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "empty-meal-Dinner").count, 1, "The unsaved Dinner didn't replace the day's empty Dinner")
        attachScreenshot(named: "Log Day 08 Unsaved Dinner", app: app)

        press("entry-row-Greek Yogurt", in: app)
        if hasInspector {
            XCTAssertTrue(waitForText("Greek Yogurt", in: "inspector-title", app: app))
            choose("Dinner", in: "inspector-entry-meal", app: app)
        } else {
            _ = element("entry-date", in: app)
            choose("Dinner", in: "entry-meal", app: app)
            press("entry-save", in: app)
        }
        XCTAssertTrue(waitForMeal("Dinner", of: "Greek Yogurt", in: app), "The Meal field didn't move Greek Yogurt to Dinner")
        // One Dinner, now saved: the unsaved one was filled, not left
        // empty beside a new meal.
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "empty-meal-Dinner").firstMatch.waitToDisappear(timeout: 10),
            "The unsaved Dinner is still shown beside the stored one")
        _ = element("meal-actions-Dinner", in: app)
        _ = element("empty-meal-Breakfast", in: app)
        attachScreenshot(named: "Log Day 09 Unsaved Dinner filled", app: app)

        // One undo puts the food back and removes the Dinner.
        undo(in: app) { waitForMeal("Breakfast", of: "Greek Yogurt", in: app, timeout: $0) }
        XCTAssertTrue(waitForMeal("Breakfast", of: "Greek Yogurt", in: app), "Undo didn't put Greek Yogurt back in Breakfast")
    }

    #if os(iOS)
    /// A horizontal swipe on the day bar changes the day, wherever it
    /// starts, and taps on its buttons still work (issue #332).
    @MainActor
    func testDayBarSwipeChangesTheDay() {
        let app = launch()
        XCTAssertTrue(waitForLabel("Today,", app: app))

        // To the right, starting on the day's name: the previous day.
        swipeDayBar(by: 160, in: app)
        XCTAssertTrue(waitForLabel("Yesterday,", app: app), "A swipe to the right didn't show yesterday")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "log-day-picker").firstMatch.exists, "The swipe opened the calendar")
        attachScreenshot(named: "Log Day 10 After a swipe to the right", app: app)
        // To the left: the next day, twice.
        swipeDayBar(by: -160, in: app)
        XCTAssertTrue(waitForLabel("Today,", app: app), "A swipe to the left didn't show today")
        swipeDayBar(by: -160, in: app)
        XCTAssertTrue(waitForLabel("Tomorrow,", app: app), "A second swipe to the left didn't show tomorrow")
        // A mostly vertical drag isn't a swipe.
        swipeDayBar(by: 30, down: 120, in: app)
        XCTAssertFalse(waitForLabelNot("Tomorrow,", app: app, timeout: 2), "A vertical drag changed the day")

        // Taps still reach the buttons.
        previousDay(app)
        XCTAssertTrue(waitForLabel("Today,", app: app), "Previous Day stopped working")
        press(app.buttons["Next Day"].firstMatch)
        XCTAssertTrue(waitForLabel("Tomorrow,", app: app), "Next Day stopped working")
        press(app.buttons.matching(identifier: "log-day-today").firstMatch)
        XCTAssertTrue(waitForLabel("Today,", app: app), "Today stopped working")
        press("log-day-label", in: app)
        _ = element("log-day-picker", in: app)
        dismissPopover(in: app)
    }

    /// Drags across the day bar from the day's name.
    @MainActor
    private func swipeDayBar(by width: CGFloat, down height: CGFloat = 0, in app: XCUIApplication) {
        let start = element("log-day-label", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: width, dy: height)))
    }

    /// iPhone's Edit Amount sheet changes the food's day: a day chosen in
    /// the Date field's calendar moves it there on Save, and the Log
    /// follows it (issue #332).
    ///
    /// The calendar's day cells are found by their day number, which
    /// reads the same in every locale with Western digits; their labels
    /// ("Thursday, December 17") and the month buttons don't. So the test
    /// picks a day in the month shown: yesterday, or tomorrow on the 1st.
    @MainActor
    func testEditorSheetChangesTheDate() throws {
        try XCTSkipIf(hasInspector, "iPad uses the inspector")
        let app = launch()
        // The app's days are in the launch's time zone.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: Self.middayTimeZone)!
        let today = calendar.component(.day, from: .now)
        let (target, name) = today == 1 ? (2, "Tomorrow,") : (today - 1, "Yesterday,")

        press("entry-row-Apple", in: app)
        let field = element("entry-date", in: app)
        // The compact picker's button, which opens the calendar.
        let button = field.buttons.firstMatch
        press(button.exists ? button : field)
        let cell = app.datePickers.collectionViews.staticTexts["\(target)"].firstMatch
        XCTAssertTrue(cell.waitToExist(timeout: 10), "The calendar has no day \(target): \(app.debugDescription)")
        attachFullScreenshot(named: "Log Day 11 Sheet Date calendar")
        waitUntilSettled(cell)
        cell.tap()
        // A tap outside the calendar closes it, and also reaches what is
        // under it: tap the sheet's title, not its Delete from Log.
        app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(cell.waitToDisappear(timeout: 10), "The calendar didn't close")
        press("entry-save", in: app)

        XCTAssertTrue(waitForLabel(name, app: app), "The Log didn't follow Apple to its new day")
        _ = element("entry-row-Apple", in: app)
        attachScreenshot(named: "Log Day 12 Sheet moved the food to another day", app: app)
        press(app.buttons.matching(identifier: "log-day-today").firstMatch)
        XCTAssertTrue(waitForText("1,306 kcal eaten · 694 kcal left", in: "log-calorie-summary", app: app), "Today still counts the moved food")
        _ = element("empty-meal-Snack", in: app)
    }

    #endif

    #if os(iOS)
    /// iPhone's Edit Amount sheet changes the food's meal; Save moves it.
    @MainActor
    func testEditorSheetChangesTheMeal() throws {
        try XCTSkipIf(hasInspector, "iPad uses the inspector")
        let app = launch()
        press("entry-row-Apple", in: app)
        _ = element("entry-date", in: app)
        choose("Breakfast", in: "entry-meal", app: app)
        attachScreenshot(named: "Log Day 06 Edit sheet with Meal and Date", app: app)
        press("entry-save", in: app)
        XCTAssertTrue(waitForMeal("Breakfast", of: "Apple", in: app), "Save didn't move Apple to Breakfast")
        _ = element("empty-meal-Snack", in: app)
    }
    #endif

    #if os(macOS)
    /// The inspector's Meal field moves the selected food at once; its Date
    /// field moves it to another day, and the Log follows it there.
    @MainActor
    func testInspectorChangesTheMealAndDate() {
        let app = launch()
        press("entry-row-Apple", in: app)
        XCTAssertTrue(waitForText("Apple", in: "inspector-title", app: app))
        choose("Breakfast", in: "inspector-entry-meal", app: app)
        XCTAssertTrue(waitForMeal("Breakfast", of: "Apple", in: app), "The Meal field didn't move Apple")

        // The day field, one day back with the arrow key (or forward on the
        // 1st, where the field wraps within the month).
        let date = element("inspector-entry-date", in: app)
        date.click()
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(waitForLabelNot("Today,", app: app), "The Log didn't follow the food to its new day")
        _ = element("entry-row-Apple", in: app)
        attachScreenshot(named: "Log Day 07 Inspector moved the food to another day", app: app)

        app.typeKey("t", modifierFlags: [.command, .shift])
        XCTAssertTrue(waitForText("1,306 kcal eaten · 694 kcal left", in: "log-calorie-summary", app: app), "Today still counts the moved food")
    }

    /// Food > Move To's ⌃⌘2 moves the selected food to Lunch; File > Add
    /// Food to Lunch… (⇧⌘A) opens Add Food, from the Log and from Today.
    @MainActor
    func testFoodMenuMoveToAndAddFoodShortcuts() {
        let app = launch()
        press("entry-row-Apple", in: app)
        app.typeKey("2", modifierFlags: [.command, .control])
        XCTAssertTrue(waitForMeal("Lunch", of: "Apple", in: app), "⌃⌘2 didn't move Apple to Lunch")

        app.menuBars.menuBarItems["File"].click()
        let addFood = app.menuBars.menuItems["Add Food to Lunch…"]
        XCTAssertTrue(addFood.waitToExist(timeout: 10), "File > Add Food to Lunch… missing")
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey("a", modifierFlags: [.command, .shift])
        _ = element("entry-recent-Apple", in: app)
        press("entry-cancel", in: app)

        // On Today too, as its + menu offers it.
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining", in: app)
        app.typeKey("a", modifierFlags: [.command, .shift])
        _ = element("entry-recent-Apple", in: app)
        press("entry-cancel", in: app)
    }
    #endif

    // MARK: Evidence

    /// Screenshots of the day view in light and dark: today with the
    /// summary, the calendar, yesterday over the goal, a day without a
    /// goal, the logged-food editor's Meal and Date fields, and on the Mac
    /// the Food menu's Move To and the File menu's Add Food.
    @MainActor
    func testEvidenceDayView() {
        let app = launch()
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            if !element("log-day-label", in: app).label.hasPrefix("Today,") {
                press(app.buttons.matching(identifier: "log-day-today").firstMatch)
            }
            _ = element("entry-row-Oatmeal", in: app)
            attachScreenshot(named: "Log Day \(appearance) 01 Today", app: app)
            press("log-day-label", in: app)
            _ = element("log-day-picker", in: app)
            attachFullScreenshot(named: "Log Day \(appearance) 02 Calendar")
            dismissPopover(in: app)
            previousDay(app)
            XCTAssertTrue(waitForLabel("Yesterday,", app: app))
            attachScreenshot(named: "Log Day \(appearance) 03 Yesterday over", app: app)
            for _ in 0..<4 { previousDay(app) }
            XCTAssertTrue(waitForText("475 kcal eaten", in: "log-calorie-summary", app: app))
            attachScreenshot(named: "Log Day \(appearance) 04 No goal", app: app)
            press(app.buttons.matching(identifier: "log-day-today").firstMatch)
            XCTAssertTrue(waitForLabel("Today,", app: app))
            press("entry-row-Apple", in: app)
            #if os(macOS)
            XCTAssertTrue(waitForText("Apple", in: "inspector-title", app: app))
            _ = element("inspector-entry-meal", in: app)
            attachScreenshot(named: "Log Day \(appearance) 05 Inspector Meal and Date", app: app)
            app.menuBars.menuBarItems["Food"].click()
            let moveTo = app.menuBars.menuItems["Move To"]
            XCTAssertTrue(moveTo.waitToExist(timeout: 10))
            moveTo.hover()
            XCTAssertTrue(app.menuBars.menuItems["Lunch"].waitToExist(timeout: 5), "Food > Move To doesn't list Lunch")
            attachFullScreenshot(named: "Log Day \(appearance) 06 Food menu Move To")
            app.typeKey(.escape, modifierFlags: [])
            app.typeKey(.escape, modifierFlags: [])
            app.menuBars.menuBarItems["File"].click()
            _ = app.menuBars.menuItems["Add Food to Lunch…"].waitToExist(timeout: 5)
            attachFullScreenshot(named: "Log Day \(appearance) 07 File menu Add Food")
            app.typeKey(.escape, modifierFlags: [])
            #else
            if hasInspector {
                _ = element("inspector-entry-meal", in: app)
                attachScreenshot(named: "Log Day \(appearance) 05 Inspector Meal and Date", app: app)
            } else {
                _ = element("entry-meal", in: app)
                attachScreenshot(named: "Log Day \(appearance) 05 Sheet Meal and Date", app: app)
                press(app.buttons["Cancel"].firstMatch)
                _ = element("entry-row-Oatmeal", in: app)
            }
            #endif
        }
    }

    #if os(iOS)
    /// The Log with a Log Again banner, Add Food and the amount screen at
    /// an accessibility text size, light and dark: nothing clipped.
    @MainActor
    func testEvidenceAccessibilityTextSize() {
        let app = launch(arguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            previousDay(app)
            XCTAssertTrue(waitForLabel("Yesterday,", app: app))
            let row = element("entry-row-Turkey Sandwich", in: app)
            openContextMenu(of: row)
            press(menuItem("Log Again Today", in: app))
            _ = element("log-again-confirmation", in: app)
            // The banner slides in: a press before it settles misses.
            waitUntilSettled(element("log-again-show-today", in: app))
            attachScreenshot(named: "Log Day large text \(appearance) 01 Log Again banner", app: app)
            press("log-again-show-today", in: app)
            XCTAssertTrue(waitForLabel("Today,", app: app))
            attachScreenshot(named: "Log Day large text \(appearance) 02 Today", app: app)
            chooseFromLogAddMenu("log-add-food", in: app)
            // Large rows push the food below the fold.
            let apple = app.descendants(matching: .any).matching(identifier: "entry-recent-Apple").firstMatch
            if !apple.exists { scroll(to: apple, in: app) }
            attachScreenshot(named: "Log Day large text \(appearance) 03 Add Food", app: app)
            press(apple)
            _ = element("entry-amount", in: app)
            attachScreenshot(named: "Log Day large text \(appearance) 04 Amount", app: app)
            saveAndCloseAddFood(in: app)
            _ = element("log-add-menu", in: app)
        }
    }
    #endif

    // MARK: Helpers

    @MainActor
    private func previousDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        press(app.buttons["Previous Day"].firstMatch)
        #endif
    }

    /// Presses ⌘Z, for a change that is the only one the test can undo.
    ///
    /// In the iOS simulator, the first key press after a context menu
    /// closes doesn't reach the app, and the next one does (seen on the
    /// Mac VMs: after two Move To's, four presses undid the first move on
    /// the third). So when `undone` doesn't come true within 4 seconds of
    /// the first press, ⌘Z is pressed once more. A press that did arrive
    /// has emptied the undo stack, so the second can't undo anything else.
    @MainActor
    private func undo(in app: XCUIApplication, undone: (TimeInterval) -> Bool) {
        app.typeKey("z", modifierFlags: .command)
        #if os(iOS)
        if !undone(4) { app.typeKey("z", modifierFlags: .command) }
        #endif
    }

    /// Closes the day bar's calendar without choosing a day.
    @MainActor
    private func dismissPopover(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        // A tap outside the popover, on the dimmed list below it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        #endif
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "log-day-picker").firstMatch.waitToDisappear(timeout: 10), "The calendar didn't close")
    }

    /// A context menu's item (or submenu) titled `title`.
    @MainActor
    private func menuItem(_ title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        #if os(macOS)
        // The open menu's, not the menu bar's hidden item of the same
        // title (Food > Move To and its meals).
        let query = app.menuItems.matching(NSPredicate(format: "title == %@", title))
        let deadline = Date.now.addingTimeInterval(10)
        repeat {
            if let item = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return item }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        let item = app.menuItems["\(title) (not shown)"]
        #else
        let item = app.buttons[title].firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(title) missing from the menu", file: file, line: line)
        return item
    }

    /// Picks `option` in a picker.
    @MainActor
    private func choose(_ option: String, in identifier: String, app: XCUIApplication) {
        press(identifier, in: app)
        press(menuItem(option, in: app))
    }

    /// A meal's header, saved or empty, scrolled into view on iOS.
    @MainActor
    private func header(_ type: String, in app: XCUIApplication) -> XCUIElement {
        let saved = headerQuery(type, in: app)
        #if os(iOS)
        if !saved.exists { scroll(to: saved, in: app) }
        #endif
        XCTAssertTrue(saved.waitToExist(timeout: 10), "\(type) header missing")
        return saved
    }

    @MainActor
    private func headerQuery(_ type: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "meal-header")
            .matching(NSPredicate(format: "label BEGINSWITH %@ OR value BEGINSWITH %@", type, type)).firstMatch
    }

    /// The meal the `index`th row of a food is under: the last header above it.
    @MainActor
    private func meal(of food: String, index: Int = 0, in app: XCUIApplication) -> String? {
        let rows = app.descendants(matching: .any).matching(identifier: "entry-row-\(food)")
        guard rows.count > index else { return nil }
        let top = rows.element(boundBy: index).frame.minY
        var found: (type: String, top: CGFloat)?
        for type in meals {
            let saved = app.descendants(matching: .any).matching(identifier: "meal-header")
                .matching(NSPredicate(format: "label BEGINSWITH %@ OR value BEGINSWITH %@", type, type))
            let empty = app.descendants(matching: .any).matching(identifier: "empty-meal-\(type)")
            for query in [saved, empty] {
                for i in 0..<query.count {
                    let y = query.element(boundBy: i).frame.minY
                    if y <= top, y > (found?.top ?? -.infinity) { found = (type, y) }
                }
            }
        }
        return found?.type
    }

    /// Waits until a row of `food` is under `type`; with `count`, until
    /// there are that many rows of it.
    @MainActor
    private func waitForMeal(_ type: String, of food: String, in app: XCUIApplication, count: Int = 1, timeout: TimeInterval = 10) -> Bool {
        let rows = app.descendants(matching: .any).matching(identifier: "entry-row-\(food)")
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if rows.count == count, (0..<count).contains(where: { meal(of: food, index: $0, in: app) == type }) { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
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
        print("waitForText: \(identifier) shows label \"\(found.label)\", value \"\(found.value ?? "")\"")
        return false
    }

    /// Waits until the day bar's label starts with `prefix`.
    @MainActor
    private func waitForLabel(_ prefix: String, app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        let label = element("log-day-label", in: app)
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if label.label.hasPrefix(prefix) { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }

    /// Waits until the day bar's label no longer starts with `prefix`.
    @MainActor
    private func waitForLabelNot(_ prefix: String, app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        let label = element("log-day-label", in: app)
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if !label.label.hasPrefix(prefix) { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }
}
