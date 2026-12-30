import XCTest

/// Today's summary (Calories Remaining or Over, and Active Energy), and
/// today's log below it: the Log's meals and foods, edited the Log's way.
///
/// `-seed-empty-meals` logs today's breakfast (Greek Yogurt, 146 kcal) and
/// lunch (Chicken Caesar Salad, 470 kcal). `-seed-today-goal` and
/// `-seed-today-active` set today's goal and Active Energy;
/// `-seed-earlier-goal` sets a goal that started a week ago. The goal is
/// set in Settings from the Goal row's Set a Goal, and the Goal row opens
/// it again once set. `-seed-today-protein-goal` and
/// `-seed-today-sodium-limit` set today's nutrient goals: the seeded day has
/// 51 g of protein, listed by both foods, and 1,110 mg of sodium, listed by
/// the salad only.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class TodayTests: XCTestCase {
    private let dinnerFood = "Salmon with Rice"

    override func setUp() {
        continueAfterFailure = false
    }

    /// Under the goal with activity, over the goal, and an empty day with
    /// no goal and no activity. The nutrient goals: a protein goal not yet
    /// reached and an incomplete sodium total under its limit, then the
    /// goal reached and the limit passed.
    @MainActor
    func testSummaryStates() {
        // 2,000 − 616 + 350.
        var app = launchToday(goal: 2000, active: 350, protein: 120, sodium: 2300)
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,734 kcal")
        XCTAssertEqual(element("today-remaining", in: app).label, "Calories Remaining")
        XCTAssertEqual(displayedText("today-active-energy", in: app), "350 kcal")
        // The calorie bar, and the Calories section as a sum:
        // 2,000 − 616 + 350 = 1,734.
        _ = element("today-calorie-bar", in: app)
        // iOS reads a row's label with its value ("Active Energy, +350 kcal").
        XCTAssertTrue(displayedText("today-row-active-energy", in: app).hasSuffix("+350 kcal"))
        XCTAssertTrue(displayedText("today-row-remaining", in: app).hasSuffix("1,734 kcal"))
        // Today's log: the logged foods under their meals, and the meals
        // still empty, named without a time.
        XCTAssertTrue(onScreen("entry-row-Greek Yogurt", in: app)[showing: "146 kcal"])
        XCTAssertTrue(onScreen("entry-row-Chicken Caesar Salad", in: app)[showing: "470 kcal"])
        expectEmptyMealWithoutTime("Dinner", in: app)
        attachScreenshot(named: "01 Today under the goal with activity", app: app)
        // The yogurt doesn't list sodium, so the total is "at least", and
        // never "under limit".
        expectNutrientRow("sodium", "Sodium. At least 1,110 milligrams of 2,300 milligrams. May be higher: some foods don’t list it.", in: app)
        expectNutrientRow("protein", "Protein. 51 grams of 120 grams. 69 grams under goal.", in: app)
        attachScreenshot(named: "01b Today's log and nutrients", app: app)

        // 400 − 616: 216 over, shown as a positive amount.
        app.terminate()
        app = launchToday(goal: 400, protein: 50, sodium: 1000)
        XCTAssertEqual(displayedText("today-remaining", in: app), "216 kcal")
        XCTAssertEqual(element("today-remaining", in: app).label, "Calories Over")
        _ = element("today-calorie-bar", in: app)
        XCTAssertTrue(displayedText("today-row-remaining", in: app).hasSuffix("216 kcal"))
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "today-row-active-energy").firstMatch.exists,
            "Active Energy shows in the sum with no activity data"
        )
        XCTAssertTrue(app.staticTexts["No activity data"].firstMatch.waitToExist(timeout: 10), "No activity data missing")
        attachScreenshot(named: "02 Today over the goal with no activity", app: app)
        expectNutrientRow("sodium", "Sodium. At least 1,110 milligrams of 1,000 milligrams. At least 110 milligrams over limit.", in: app)
        expectNutrientRow("protein", "Protein. 51 grams of 50 grams. Goal reached.", in: app)
        attachScreenshot(named: "02b Protein goal reached and sodium limit passed", app: app)

        // Nothing at all: "No goal" instead of Remaining, Set a Goal on the
        // Goal row, every meal empty.
        app.terminate()
        app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining-no-goal", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "today-remaining").firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "today-calorie-bar").firstMatch.exists, "The calorie bar shows with no goal")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "today-row-remaining").firstMatch.exists, "Remaining shows with no goal")
        _ = onScreen("today-set-goal", in: app)
        XCTAssertTrue(app.staticTexts["No activity data"].firstMatch.waitToExist(timeout: 10), "No activity data missing")
        for type in ["Breakfast", "Lunch", "Dinner", "Snack"] {
            expectEmptyMealWithoutTime(type, in: app)
        }
        attachScreenshot(named: "03 Empty day with no goal", app: app)

        // Today's + is the Log's menu.
        chooseFromLogAddMenu("log-quick-calories", in: app)
        _ = element("quick-calories-energy", in: app)
        press("quick-calories-cancel", in: app)
    }

    /// One press on the Goal row's Set a Goal opens Settings, also where
    /// the row is selectable (Mac, iPad). Typing a goal and closing
    /// Settings (Done, or closing the window) saves it, with no Save button.
    @MainActor
    func testSetGoalFromTheGoalRow() {
        let app = launchApp(arguments: ["-seed-empty-meals", "YES", "-ui-appearance", "light"])
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining-no-goal", in: app)
        pressOnScreen("today-set-goal", in: app)
        // Set a Goal opens Settings straight on My Goals.
        _ = element("goal-value", in: app)
        expectGoalField("", in: app)
        XCTAssertFalse(exists("goal-save", in: app), "Settings still has Save Goal")

        type("2000", into: "goal-value", in: app)
        let history = app.descendants(matching: .any).matching(identifier: "goal-history-row").firstMatch
        XCTAssertFalse(history.waitToExist(timeout: 3), "The goal was saved while it was typed")
        // Wait for the last keystroke before closing (see `replaceGoal`).
        expectGoalField("2000", in: app)
        attachScreenshot(named: "09 Goal typed in Settings", app: app)
        closeSettings(in: app)

        // 2,000 − 616.
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,384 kcal")
        XCTAssertFalse(exists("today-set-goal", in: app), "Set a Goal stays once there's a goal")
        attachScreenshot(named: "10 Today after setting a goal", app: app)

        // With a goal, the Goal row leads back to My Goals, which starts
        // with the Daily Goal: on iPhone a tap on the row, on the Mac a
        // double-click, and on iPad (where a tap selects the row) the
        // inspector's Change Goal.
        #if os(macOS)
        element("today-row-goal", in: app).doubleClick()
        #else
        pressOnScreen("today-row-goal", in: app)
        if UIDevice.current.userInterfaceIdiom == .pad {
            press("inspector-set-goal", in: app)
        }
        #endif
        expectGoalField("2000", in: app)
        XCTAssertTrue(element("goal-value", in: app).isHittable, "My Goals doesn't open on the Daily Goal")
        attachScreenshot(named: "11 My Goals from Today's Goal row", app: app)
        closeSettings(in: app)
    }

    /// The goal field shows today's goal and saves only a real change: in
    /// kJ, the rounded goal isn't written back, and an empty field saves
    /// nothing. On the Mac, Return saves and Undo Set Goal restores it.
    /// `-seed-earlier-goal` starts the goal a week ago, so each save today
    /// adds a Goal History row. Then a protein goal and a sodium limit are
    /// typed one after the other, show on Today, and a cleared one comes
    /// back with Undo.
    @MainActor
    func testGoalSavesOnlyChanges() {
        let app = launchApp(arguments: [
            "-seed-empty-meals", "YES", "-ui-appearance", "light",
            "-seed-earlier-goal", "2100", "-energyUnit", "kJ",
        ])
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining", in: app)

        // 2,100 kcal is 8,786.4 kJ, shown as 8786. Closing unchanged saves
        // nothing.
        openSettings("myGoals", in: app)
        expectGoalField("8786", in: app)
        XCTAssertEqual(goalHistoryCount(expecting: 1, in: app), 1)
        attachScreenshot(named: "Goal pre-filled in kJ", app: app)
        closeSettings(in: app)
        openSettings("myGoals", in: app)
        expectGoalField("8786", in: app)
        XCTAssertEqual(goalHistoryCount(expecting: 1, in: app), 1, "Closing Settings saved the unchanged goal")

        // Empty saves nothing; the field shows the goal again.
        replaceGoal(with: "", in: app)
        closeSettings(in: app)
        openSettings("myGoals", in: app)
        expectGoalField("8786", in: app)
        XCTAssertEqual(goalHistoryCount(expecting: 1, in: app), 1, "An empty goal was saved")

        #if os(macOS)
        // Return saves at once; Undo Set Goal puts the earlier goal back.
        replaceGoal(with: "8000", in: app)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(goalHistoryRow(1, in: app).waitToExist(timeout: 10), "Return didn't save the goal")
        // Return also ends editing, so Edit > Undo is the goal's, not the
        // field's.
        app.menuBars.menuBarItems["Edit"].click()
        let undo = visibleUndoItem(in: app)
        XCTAssertTrue(undo.exists, "Edit > Undo missing")
        // The screenshot shows "Undo Set Goal"; XCTest reads the item's
        // title as plain "Undo", so the result is checked instead.
        attachFullScreenshot(named: "Edit > Undo Set Goal")
        undo.click()
        XCTAssertTrue(goalHistoryRow(1, in: app).waitToDisappear(timeout: 10), "Undo didn't remove the new goal")
        let field = element("goal-value", in: app)
        XCTAssertTrue(field.wait(for: \.stringValue, toEqual: "8786", timeout: 10), "The field doesn't show the goal Undo restored")
        #endif

        // A new value saves when Settings closes.
        replaceGoal(with: "8000", in: app)
        closeSettings(in: app)
        // 8,000 − 616 kcal (2,577.3 kJ).
        // Today already shows the old figure: wait for the new one.
        let remaining = element("today-remaining", in: app)
        XCTAssertTrue(
            remaining.wait(for: \.stringValue, toEqual: "5,423 kJ", timeout: 30),
            "Closing Settings didn't save the goal: Today shows \(remaining.stringValue ?? "nothing")"
        )
        openSettings("myGoals", in: app)
        expectGoalField("8000", in: app)
        XCTAssertEqual(goalHistoryCount(expecting: 2, in: app), 2, "Closing Settings didn't save the new goal")
        closeSettings(in: app)

        XCTContext.runActivity(named: "Protein and sodium goals: set, see on Today, clear and undo") { _ in
            setClearAndUndoNutrientGoals(in: app)
        }
    }

    /// Types a protein goal and goes straight to the sodium field, which
    /// saves the first and adds its Clear button above the second: the
    /// second field must keep its focus (#365).
    @MainActor
    private func setClearAndUndoNutrientGoals(in app: XCUIApplication) {
        openSettings("myGoals", in: app)
        #if os(iOS)
        let sodium = app.descendants(matching: .any).matching(identifier: "nutrientGoal.sodium").firstMatch
        scroll(to: sodium, in: element("settings-form", in: app), maxDrags: 16)
        #else
        // A click can land before the window is key: click again. Only here,
        // so the sodium field still has to keep the focus of one click.
        press("nutrientGoal.protein", in: app)
        if !waitForKeyboardFocus("nutrientGoal.protein", in: app, timeout: 2) {
            press("nutrientGoal.protein", in: app)
        }
        #endif
        enterNutrientGoal("120", into: "nutrientGoal.protein", in: app)
        #if os(iOS)
        bringClearOfKeyboard(sodium, in: app)
        #endif
        enterNutrientGoal("2300", into: "nutrientGoal.sodium", in: app)
        _ = element("nutrientGoal.clear.protein", in: app)
        expectField("nutrientGoal.protein", "120", in: app)
        attachScreenshot(named: "12 Protein and sodium goals typed", app: app)
        closeSettings(in: app)

        // Closing Settings saved the limit.
        expectNutrientRow("sodium", "Sodium. At least 1,110 milligrams of 2,300 milligrams. May be higher: some foods don’t list it.", in: app)
        expectNutrientRow("protein", "Protein. 51 grams of 120 grams. 69 grams under goal.", in: app)
        attachScreenshot(named: "13 Today with protein and sodium goals", app: app)

        openSettings("myGoals", in: app)
        let clear = app.descendants(matching: .any).matching(identifier: "nutrientGoal.clear.protein").firstMatch
        #if os(iOS)
        scroll(to: clear, in: element("settings-form", in: app), maxDrags: 16)
        #endif
        press("nutrientGoal.clear.protein", in: app)
        XCTAssertTrue(clear.waitToDisappear(timeout: 10), "Clear stays once there is no Protein Goal")
        #if os(macOS)
        expectField("nutrientGoal.protein", "", in: app)
        attachScreenshot(named: "14 Protein Goal cleared", app: app)
        // The sodium field had the focus since it was typed in: Undo is
        // still the clear's, not that typing's.
        app.typeKey("z", modifierFlags: .command)
        expectField("nutrientGoal.protein", "120", in: app)
        expectField("nutrientGoal.sodium", "2300", in: app)
        // The same while the field to clear is being typed in.
        press("nutrientGoal.protein", in: app)
        app.typeKey("a", modifierFlags: .command)
        app.typeText("130")
        expectField("nutrientGoal.protein", "130", in: app)
        press("nutrientGoal.clear.protein", in: app)
        XCTAssertTrue(clear.waitToDisappear(timeout: 10), "Clear stays after clearing a goal being typed")
        expectField("nutrientGoal.protein", "", in: app)
        app.typeKey("z", modifierFlags: .command)
        #else
        // The banner goes by itself, so Undo comes before the other checks.
        let undo = element("undo-banner-undo", in: app)
        XCTAssertTrue(element("undo-banner", in: app).wait(for: \.[showing: "Cleared Protein Goal"], toEqual: true, timeout: 10), "No Cleared Protein Goal banner")
        waitUntilSettled(undo)
        attachScreenshot(named: "14 Protein Goal cleared", app: app)
        press(undo)
        #endif
        expectField("nutrientGoal.protein", "120", in: app)
        _ = element("nutrientGoal.clear.protein", in: app)
        attachScreenshot(named: "15 Protein Goal back after Undo", app: app)
        closeSettings(in: app)
    }

    /// One launch, two stages. The cancelled Add Food saves nothing, so
    /// the dinner stage starts from the seeded day; it comes second
    /// because it adds the Dinner.
    @MainActor
    func testLogDinnerFromToday() {
        let app = launchToday(goal: 2000, active: 350)
        XCTContext.runActivity(named: "testCancelAddFoodFromTodaySavesNothing") { _ in
            cancelAddFoodFromTodaySavesNothing(in: app)
        }
        XCTContext.runActivity(named: "testLogDinnerFromToday") { _ in
            logDinnerFromToday(in: app)
        }
    }

    /// Cancelling Add Food from Today's empty Dinner saves nothing.
    @MainActor
    private func cancelAddFoodFromTodaySavesNothing(in app: XCUIApplication) {
        pressOnScreen("empty-meal-add-Dinner", in: app)
        _ = element("entry-food-\(dinnerFood)", in: app)
        attachScreenshot(named: "Add Food from Today's Dinner", app: app)
        #if os(macOS)
        // Escape only leaves the search field, so press Cancel.
        press(app.sheets.firstMatch.buttons["Cancel"].firstMatch)
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "Add Food didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #endif
        _ = onScreen("empty-meal-Dinner", in: app)
        XCTAssertEqual(remaining(in: app), "1,734 kcal")
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Chicken Caesar Salad", in: app)
        XCTAssertFalse(exists("entry-row-\(dinnerFood)", in: app), "Cancelling added a food")
    }

    /// Add Food on Today's empty Dinner saves a Dinner with the food,
    /// updates Today, shows in the Log, opens the Log's amount editor from
    /// Today, and is deleted from Today (macOS: undone in one step).
    @MainActor
    private func logDinnerFromToday(in app: XCUIApplication) {
        // Back on Today from the Log, at its top as after a launch.
        select(section: "today", title: "Today", in: app)
        #if os(iOS)
        scroll(to: element("today-remaining", in: app), in: app, direction: .up)
        #endif
        attachScreenshot(named: "04 Today before logging dinner", app: app)
        pressOnScreen("empty-meal-add-Dinner", in: app)
        _ = element("entry-food-\(dinnerFood)", in: app)
        attachScreenshot(named: "05 Add Food for Dinner from Today", app: app)
        press("entry-food-\(dinnerFood)", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "06 Dinner amount", app: app)
        saveAndCloseAddFood(in: app)

        // The food shows under a saved Dinner on Today, and the empty
        // Dinner is gone.
        XCTAssertTrue(waitFor(rowShowing: "620 kcal", identifier: "entry-row-\(dinnerFood)", in: app), "Today's Dinner didn't show the food")
        _ = onScreen("meal-actions-Dinner", in: app)
        XCTAssertFalse(exists("empty-meal-Dinner", in: app), "Today still shows an empty Dinner")
        // 1,734 − 620.
        XCTAssertEqual(remaining(in: app), "1,114 kcal")
        attachScreenshot(named: "07 Today after logging dinner", app: app)

        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-\(dinnerFood)", in: app)
        _ = element("meal-actions-Dinner", in: app)
        XCTAssertFalse(exists("empty-meal-Dinner", in: app), "The Log still shows an empty Dinner")
        attachScreenshot(named: "08 Log with the new Dinner", app: app)

        select(section: "today", title: "Today", in: app)
        let entry = app.descendants(matching: .any).matching(identifier: "entry-row-\(dinnerFood)").firstMatch
        #if os(macOS)
        // Selecting the food opens the Log's amount editor in the
        // inspector; one undo removes the meal and its food.
        press(onScreen("entry-row-\(dinnerFood)", in: app))
        _ = element("inspector-amount", in: app)
        attachScreenshot(named: "08b Today's food in the inspector", app: app)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(entry.waitToDisappear(timeout: 10), "Undo left the dinner entry")
        _ = element("empty-meal-Dinner", in: app)
        XCTAssertFalse(exists("meal-actions-Dinner", in: app), "Undo left the Dinner meal behind")
        #else
        if UIDevice.current.userInterfaceIdiom != .pad {
            // A tap opens the Log's Edit Amount sheet.
            pressOnScreen("entry-row-\(dinnerFood)", in: app)
            _ = element("entry-amount", in: app)
            attachScreenshot(named: "08b Edit Amount from Today", app: app)
            press(app.navigationBars.buttons["Cancel"].firstMatch)
        }
        // The context menu's Delete removes it.
        onScreen("entry-row-\(dinnerFood)", in: app).press(forDuration: 1)
        let delete = app.buttons["Delete"].firstMatch
        XCTAssertTrue(delete.waitToExist(timeout: 10), "Delete missing from the food's menu")
        press(delete)
        XCTAssertTrue(entry.waitToDisappear(timeout: 10), "Delete left the dinner entry")
        XCTAssertEqual(remaining(in: app), "1,734 kcal")
        #endif
    }

    #if os(iOS)
    /// Today in dark mode and at an accessibility text size, for the PR.
    /// Dark mode switches in place; larger text needs its launch argument.
    @MainActor
    func testEvidenceLargeTextAndDarkModeScreenshots() {
        var app = launchToday(goal: 2000, active: 350, protein: 120, sodium: 2300)
        setAppearance("dark", in: app)
        _ = element("today-remaining", in: app)
        attachScreenshot(named: "Today in dark mode", app: app)
        _ = onScreen("today-nutrient-sodium", in: app)
        _ = onScreen("today-nutrient-protein", in: app)
        attachScreenshot(named: "Today's nutrient goals in dark mode", app: app)
        setAppearance("light", in: app)
        attachScreenshot(named: "Today's nutrient goals", app: app)

        app.terminate()
        // Goal reached and limit passed: the longest lines, with symbols.
        app = launchToday(goal: 2000, active: 350, protein: 50, sodium: 1000, extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        XCTAssertEqual(displayedText("today-remaining", in: app), "1,734 kcal")
        attachScreenshot(named: "Today at an accessibility text size", app: app)
        _ = onScreen("entry-row-Chicken Caesar Salad", in: app)
        attachScreenshot(named: "Today's log at an accessibility text size", app: app)
        _ = onScreen("empty-meal-Dinner", in: app)
        attachScreenshot(named: "Today's empty meals at an accessibility text size", app: app)
        _ = onScreen("today-nutrient-sodium", in: app)
        attachScreenshot(named: "Today's sodium limit at an accessibility text size", app: app)
        _ = onScreen("today-nutrient-protein", in: app)
        attachScreenshot(named: "Today's protein goal at an accessibility text size", app: app)
    }
    #endif

    /// Without a goal, for the PR: Today's "No goal" and the Goal row's Set
    /// a Goal, and the empty goal field, in light and dark; on iPhone also at
    /// the largest accessibility text size. Then the field pre-filled, the
    /// protein and sodium goals filled in, and Today's rows for them.
    @MainActor
    func testEvidenceNoGoalScreenshots() {
        var app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining-no-goal", in: app)
        attachScreenshot(named: "Today without a goal", app: app)
        _ = onScreen("today-set-goal", in: app)
        attachScreenshot(named: "Today's Goal row without a goal", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "Today's Goal row without a goal in dark mode", app: app)
        _ = onScreen("today-remaining-no-goal", in: app)
        attachScreenshot(named: "Today without a goal in dark mode", app: app)
        openSettings("myGoals", in: app)
        expectGoalField("", in: app)
        attachScreenshot(named: "Goal settings without a goal in dark mode", app: app)
        setAppearance("light", in: app)
        attachScreenshot(named: "Goal settings without a goal", app: app)
        closeSettings(in: app)

        #if os(iOS)
        app.terminate()
        app = launchApp(arguments: [
            "-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining-no-goal", in: app)
        attachScreenshot(named: "Today without a goal at the largest text size", app: app)
        _ = onScreen("today-set-goal", in: app)
        attachScreenshot(named: "Today's Goal row at the largest text size", app: app)
        #endif

        app.terminate()
        app = launchToday(goal: 2000, active: 350, protein: 120, sodium: 2300)
        openSettings("myGoals", in: app)
        expectGoalField("2000", in: app)
        attachScreenshot(named: "Goal settings pre-filled", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "Goal settings pre-filled in dark mode", app: app)

        #if os(iOS)
        let sodium = app.descendants(matching: .any).matching(identifier: "nutrientGoal.sodium").firstMatch
        scroll(to: sodium, in: element("settings-form", in: app), maxDrags: 16)
        #else
        reveal(element("nutrientGoal.sodium", in: app))
        #endif
        expectField("nutrientGoal.sodium", "2300", in: app)
        attachScreenshot(named: "Protein and sodium settings filled in dark mode", app: app)
        setAppearance("light", in: app)
        attachScreenshot(named: "Protein and sodium settings filled", app: app)
        closeSettings(in: app)

        scrollNearNutrients(in: app)
        _ = onScreen("today-nutrient-sodium", in: app)
        _ = onScreen("today-nutrient-protein", in: app)
        attachScreenshot(named: "Today's nutrient goal rows", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "Today's nutrient goal rows in dark mode", app: app)
    }

    // MARK: Helpers

    /// Waits for the goal field to show `text` ("" when empty).
    @MainActor
    private func expectGoalField(_ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        expectField("goal-value", text, in: app, file: file, line: line)
    }

    /// Waits for the field with `identifier` to show `text` ("" when empty).
    @MainActor
    private func expectField(_ identifier: String, _ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = element(identifier, in: app, file: file, line: line)
        XCTAssertTrue(
            field.wait(for: \.stringValue, toEqual: text, timeout: 10),
            "\(identifier) shows \(field.stringValue ?? "nothing"), not \(text)",
            file: file, line: line
        )
    }

    /// Types `text` into an empty nutrient goal field with one press, so a
    /// field that loses its focus fails.
    @MainActor
    private func enterNutrientGoal(_ text: String, into identifier: String, in app: XCUIApplication) {
        let field = element(identifier, in: app)
        press(field)
        #if os(macOS)
        field.typeText(text)
        #else
        // XCTest's typing sometimes loses a key (#283): retype, without
        // pressing the field again.
        for attempt in 0..<3 {
            if attempt > 0 {
                XCTContext.runActivity(named: "Retype \(text): \(identifier) shows \(field.stringValue ?? "nothing")") { _ in }
            }
            let current = field.stringValue ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2) + text)
            if field.wait(for: \.stringValue, toEqual: text, timeout: 5) { break }
        }
        #endif
        expectField(identifier, text, in: app)
    }

    #if os(iOS)
    /// Drags Settings up until `field` is above the number pad's Done bar.
    /// The keypad covers the rows under the focused one, and `scroll(to:in:)`
    /// drags from where the keypad is.
    @MainActor
    private func bringClearOfKeyboard(_ field: XCUIElement, in app: XCUIApplication) {
        let form = element("settings-form", in: app)
        let done = app.buttons["keyboard-done"].firstMatch
        for _ in 0..<3 {
            if field.exists, field.isHittable, !done.exists || field.frame.maxY <= done.frame.minY { break }
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
                .press(forDuration: 0.05, thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)), withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        waitUntilSettled(field)
    }
    #endif

    /// The Mac's list lays out only rows near the screen: scroll to the
    /// empty Dinner, just above Nutrients, before looking for a row there.
    /// iOS scrolls down to the row itself.
    @MainActor
    private func scrollNearNutrients(in app: XCUIApplication) {
        #if os(macOS)
        _ = onScreen("empty-meal-Dinner", in: app)
        #endif
    }

    /// Waits for Today's row for the nutrient to read `text`, its
    /// accessibility label.
    @MainActor
    private func expectNutrientRow(_ nutrient: String, _ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        scrollNearNutrients(in: app)
        let row = onScreen("today-nutrient-\(nutrient)", in: app)
        XCTAssertTrue(
            row.wait(for: \.label, toEqual: text, timeout: 10),
            "Today's \(nutrient) row reads \(row.label), not \(text)",
            file: file, line: line
        )
    }

    /// Replaces the goal field's text with `text` (nothing, to clear it),
    /// leaving the field focused.
    @MainActor
    private func replaceGoal(with text: String, in app: XCUIApplication) {
        let field = element("goal-value", in: app)
        #if os(macOS)
        press(field)
        field.typeKey("a", modifierFlags: .command)
        field.typeText(text.isEmpty ? XCUIKeyboardKey.delete.rawValue : text)
        #else
        // One tap, at the end of the right-aligned text: it focuses the
        // field and puts the cursor there. A second tap would land on the
        // number pad, which covers the field now that it sits low in My
        // Goals. Delete it all.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        // XCTest's typing sometimes loses a key ("8000" read "800", #283):
        // retype until the field shows the text. The field keeps the focus,
        // with the cursor after what it shows, so no second tap is needed.
        for attempt in 0..<3 {
            if attempt > 0 {
                XCTContext.runActivity(named: "Retype \(text): the goal field shows \(field.stringValue ?? "nothing")") { _ in }
            }
            let current = field.stringValue ?? ""
            let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2)
            field.typeText(deletes + text)
            if field.wait(for: \.stringValue, toEqual: text, timeout: 5) { break }
        }
        #endif
        // On iOS the last keystroke can still be on its way when typeText
        // returns; closing Settings before it lands would save without it.
        expectGoalField(text, in: app)
    }

    #if os(macOS)
    /// The open Edit menu's Undo item, or an element that doesn't exist.
    @MainActor
    private func visibleUndoItem(in app: XCUIApplication) -> XCUIElement {
        let query = app.menuItems.matching(NSPredicate(format: "title BEGINSWITH %@", "Undo"))
        let deadline = Date.now.addingTimeInterval(10)
        repeat {
            if let item = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return item }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return app.menuItems["Undo (not shown)"]
    }
    #endif

    /// The Goal History row at `index`, newest first.
    @MainActor
    private func goalHistoryRow(_ index: Int, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "goal-history-row").element(boundBy: index)
    }

    /// How many goals Goal History lists, once the first has appeared. On
    /// iOS it scrolls down until the last of the `expected` rows is on the
    /// screen, because the form loads rows as they appear, and back up to the
    /// Daily Goal.
    @MainActor
    private func goalHistoryCount(expecting expected: Int, in app: XCUIApplication) -> Int {
        #if os(iOS)
        let form = element("settings-form", in: app)
        scroll(to: goalHistoryRow(expected - 1, in: app), in: form, maxDrags: 8)
        #endif
        _ = element("goal-history-row", in: app)
        let count = app.descendants(matching: .any).matching(identifier: "goal-history-row").count
        #if os(iOS)
        let field = app.descendants(matching: .any).matching(identifier: "goal-value").firstMatch
        scroll(to: field, in: form, direction: .up, maxDrags: 8)
        // In iPad's short sheet the field can stop behind the sheet's bar,
        // where it counts as hittable but a tap at its end reaches the bar:
        // bring it clear.
        let bar = app.navigationBars["My Goals"].firstMatch
        if bar.exists, field.exists, field.frame.minY < bar.frame.maxY {
            form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
                .press(forDuration: 0.05, thenDragTo: form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)), withVelocity: .slow, thenHoldForDuration: 0.2)
            waitUntilSettled(field)
        }
        #endif
        return count
    }

    @MainActor
    private func launchToday(goal: Int, active: Int? = nil, protein: Int? = nil, sodium: Int? = nil, extra: [String] = []) -> XCUIApplication {
        var arguments = ["-seed-empty-meals", "YES", "-ui-appearance", "light", "-seed-today-goal", "\(goal)"]
        if let active { arguments += ["-seed-today-active", "\(active)"] }
        if let protein { arguments += ["-seed-today-protein-goal", "\(protein)"] }
        if let sodium { arguments += ["-seed-today-sodium-limit", "\(sodium)"] }
        let app = launchApp(arguments: arguments + extra)
        select(section: "today", title: "Today", in: app)
        _ = element("today-remaining", in: app)
        return app
    }

    /// Today's empty meal of `type` is named without a time: "Dinner" (VoiceOver
    /// adds "nothing logged"), never "Dinner · 12:33 PM".
    @MainActor
    private func expectEmptyMealWithoutTime(_ type: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        _ = onScreen("empty-meal-\(type)", in: app)
        let title = displayedText("empty-meal-\(type)", in: app, file: file, line: line)
        XCTAssertTrue(title.hasPrefix(type), "Today's empty \(type) reads \(title)", file: file, line: line)
        XCTAssertFalse(title.contains(":"), "Today's empty \(type) shows a time: \(title)", file: file, line: line)
    }

    @MainActor
    private func waitFor(rowShowing text: String, identifier: String, in app: XCUIApplication) -> Bool {
        // As `element(_:in:)`: macOS can take far longer to update
        // accessibility after a sheet closes.
        #if os(macOS)
        let timeout: TimeInterval = 40
        #else
        let timeout: TimeInterval = 10
        #endif
        let row = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        scroll(to: row, in: app)
        #endif
        return row.wait(for: \.[showing: text], toEqual: true, timeout: timeout)
    }

    /// The element, scrolled into view on iOS, where rows below the fold
    /// aren't in the accessibility tree until shown.
    @MainActor
    private func onScreen(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        scroll(to: target, in: app)
        #else
        // The Mac doesn't scroll before a click, and a row below the
        // window's bottom edge takes no click: scroll its list until the
        // row is inside the window (meals by time put Dinner last).
        if target.waitToExist(timeout: 10) {
            let window = app.windows.firstMatch
            let list = app.scrollViews.containing(.any, identifier: identifier).firstMatch
            var delta: CGFloat = target.frame.midY > window.frame.midY ? -150 : 150
            for _ in 0..<12 {
                if target.frame.minY >= window.frame.minY && target.frame.maxY <= window.frame.maxY { break }
                let before = abs(target.frame.midY - window.frame.midY)
                list.scroll(byDeltaX: 0, deltaY: delta)
                if abs(target.frame.midY - window.frame.midY) > before { delta = -delta }
            }
        }
        #endif
        return element(identifier, in: app)
    }

    /// Today's remaining calories. On iOS, after scrolling up to them:
    /// Dinner is listed last (meals by time), so from Dinner the summary is
    /// above the screen.
    @MainActor
    private func remaining(in app: XCUIApplication) -> String {
        #if os(iOS)
        _ = scroll(to: app.descendants(matching: .any).matching(identifier: "today-remaining").firstMatch, in: app, direction: .up)
        #endif
        return displayedText("today-remaining", in: app)
    }

    @MainActor
    private func pressOnScreen(_ identifier: String, in app: XCUIApplication) {
        press(onScreen(identifier, in: app))
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }
}
