import XCTest

/// The weight goal: Settings' Weight Goal and Profile sections, the Weight
/// tab's progress header, its history and empty state, and Trends' goal
/// line.
///
/// Launched with `-seed-weight-goal <variant>` (`UITestSeed+WeightGoal`):
/// about six weeks of meals and weigh-ins trending from 82 to 79 kg, Active
/// Energy and a profile, relative to today. Variants: `full` (a 75 kg goal
/// with a target date, a 2,000 kcal Daily Goal), `noGoal`, `noDate` (a
/// projection), `lowGoal` (a Daily Goal below the floor), `reached`,
/// `sparse` (no profile, almost no data), `steep` (a recommendation
/// under the floor that a later target date clears) and `outOfReach` (a
/// target date no daily goal above zero reaches).
///
/// The gate tests cover the flows. The `testEvidence…` tests only take
/// screenshots (light, then dark, in place) for the PR.
final class WeightGoalTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Gate tests

    /// A goal weight and a target date give a recommended daily goal. Use
    /// This Goal sets it as today's goal, and on the Mac Undo puts the old
    /// goal back.
    @MainActor
    func testSetGoalWithDateAndUseTheRecommendation() {
        let app = launch("noGoal")
        openSettings("myGoals", in: app)
        expectField("goal-value", "2000", in: app)

        // Nothing to compare yet: no weight goal, no result.
        let useThisGoal = app.descendants(matching: .any).matching(identifier: "weightGoal.useThisGoal").firstMatch
        XCTAssertFalse(useThisGoal.exists, "Use This Goal shows before there is a goal")

        reveal("weightGoal.goalField", in: app)
        type("75", into: "weightGoal.goalField", in: app)
        #if os(macOS)
        // Return saves and ends editing; on iOS, the next control's tap
        // moves focus and saves.
        app.typeKey(.return, modifierFlags: [])
        #endif
        // Add saves the typed goal weight with the picked date, on Done.
        reveal("weightGoal.targetDateAdd", in: app)
        press("weightGoal.targetDateAdd", in: app)
        press("weightGoal.targetDateDone", in: app)
        _ = element("weightGoal.targetDate", in: app)

        // The goal weight is saved. Reopen Settings to put the number pad
        // away, which on iOS covers the rows below.
        reopenSettings(app)
        reveal("weightGoal.result", in: app)
        waitForText("To reach 75.0 kg by", in: "weightGoal.result", app: app)
        reveal("weightGoal.maintenanceFootnote", in: app)
        reveal("weightGoal.useThisGoal", in: app)
        waitForUseThisGoal(enabled: true, in: app)
        attachSettingsScreenshot(named: "Weight goal set with a date", app: app)

        press("weightGoal.useThisGoal", in: app)
        // Today's goal is now the recommendation, so the button disables.
        waitForUseThisGoal(enabled: false, in: app)
        reveal("goal-value", in: app)
        let recommended = element("goal-value", in: app).stringValue ?? ""
        XCTAssertFalse(["", "2000"].contains(recommended), "Use This Goal didn't change the Daily Goal: \(recommended)")

        #if os(macOS)
        // Settings focuses its first field, whose own typing undo would take
        // ⌘Z. Return on the unchanged Daily Goal ends editing without saving,
        // so ⌘Z is Undo Set Goal.
        press("goal-value", in: app)
        app.typeKey(.return, modifierFlags: [])
        app.typeKey("z", modifierFlags: .command)
        expectField("goal-value", "2000", in: app)
        waitForUseThisGoal(enabled: true, in: app)
        press("weightGoal.useThisGoal", in: app)
        expectField("goal-value", recommended, in: app)
        #endif

        // Goal History says where today's goal came from. Downwards only:
        // on iPhone a drag down at the top of the form closes Settings.
        revealBelow("goal-history-row", in: app)
        attachSettingsScreenshot(named: "Goal History with a goal from the weight goal", app: app)

        // Today's Goal row shows the recommendation, and that it came from
        // the weight goal (#309).
        closeSettings(in: app)
        let goalRow = app.descendants(matching: .any).matching(identifier: "today-row-goal").firstMatch
        let shown = Self.grouped(recommended)
        XCTAssertTrue(
            goalRow.wait(for: \.[showing: shown], toEqual: true, timeout: 30),
            "Today's Goal row doesn't show \(shown): \(goalRow.label)"
        )
        // On iPhone the row is one button with the source in its value;
        // on the Mac and iPad it is the caption's own text.
        let source = app.descendants(matching: .any).matching(NSPredicate(
            format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", "from your weight goal", "from your weight goal"
        )).firstMatch
        XCTAssertTrue(source.waitToExist(timeout: 30), "Today doesn't say the goal came from the weight goal")
        attachScreenshot(named: "Today with a goal from the weight goal", app: app)
    }

    /// Clear Weight Goal removes the goal, its result and Weight's goal
    /// header. Undo (⌘Z on the Mac, the banner on iOS) brings the goal
    /// back.
    @MainActor
    func testClearGoal() {
        let app = launch("full")
        select(section: "weight", title: "Weight", in: app)
        let header = element("weight.goalHeader", in: app)

        openSettings("myGoals", in: app)
        reveal("weightGoal.result", in: app)
        waitForText("To reach", in: "weightGoal.result", app: app)
        reveal("weightGoal.clear", in: app)
        press("weightGoal.clear", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "weightGoal.result").firstMatch.waitToDisappear(timeout: 10),
            "The result stays after Clear Weight Goal"
        )
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "weightGoal.clear").firstMatch.exists, "Clear stays once there is no goal")

        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        #else
        // iPhone and iPad offer Undo in a banner (plan 72).
        let undo = element("undo-banner-undo", in: app)
        XCTAssertTrue(element("undo-banner", in: app).wait(for: \.[showing: "Cleared Weight Goal"], toEqual: true, timeout: 10), "No Cleared Weight Goal banner")
        waitUntilSettled(undo)
        press(undo)
        #endif
        _ = element("weightGoal.result", in: app)
        reveal("weightGoal.clear", in: app)
        press("weightGoal.clear", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "weightGoal.result").firstMatch.waitToDisappear(timeout: 10),
            "The result stays after Clear Weight Goal"
        )

        closeSettings(in: app)
        // On iOS Settings opens from Today, so go back to Weight.
        select(section: "weight", title: "Weight", in: app)
        XCTAssertTrue(header.waitToDisappear(timeout: 30), "Weight still shows the goal header")
        // The weigh-ins are still there, so the trend header takes its place.
        _ = element("weight.setGoal", in: app)
    }

    /// The Weight header with the seeded goal: the trend weight, the goal,
    /// the progress line without the trend and the change since the goal
    /// was set, read as one element; a tap opens My Goals. The history
    /// names the day, and Trends' goal line names the trend weight.
    @MainActor
    func testWeightHeaderShowsProgressAndOpensMyGoals() {
        let app = launch("full")
        select(section: "weight", title: "Weight", in: app)
        let header = element("weight.goalHeader", in: app)
        XCTAssertTrue(header.label.contains("Trend Weight"), "The header doesn't name the trend weight: \(header.label)")
        XCTAssertTrue(header.label.contains("Goal 75.0 kg"), "The header doesn't show the goal: \(header.label)")
        let value = header.value as? String ?? ""
        for part in ["kilograms to go", "Down", "from 82", "of the way to your goal"] {
            XCTAssertTrue(value.contains(part), "The header's value is missing \"\(part)\": \(value)")
        }
        XCTAssertFalse(value.contains("Trend weight"), "The progress line repeats the trend weight: \(value)")

        // The newest weigh-in is today's, titled by its day.
        XCTAssertEqual(displayedText("weight-row-day", in: app), "Today")

        press(header)
        _ = element("goal-value", in: app)
        closeSettings(in: app)

        select(section: "trends", title: "Trends", in: app)
        // Month fits the weigh-ins (about 79 to 81 kg), so the 75 kg Goal
        // Weight is named at the chart's bottom edge instead of drawn.
        let edge = element("trends.weightGoalEdge", in: app)
        XCTAssertTrue(
            edge.wait(for: \.[showing: "below the chart"], toEqual: true, timeout: 30),
            "The edge label doesn't say where the Goal Weight is: \(edge.label) \(edge.value as? String ?? "")"
        )
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "trends.weightGoalLine").firstMatch.exists, "Month draws the goal line and the edge label")
        let goalLine = element("trends.weightGoalSummary", in: app)
        XCTAssertTrue(
            goalLine.wait(for: \.[showing: "Trend weight"], toEqual: true, timeout: 30),
            "Trends' goal line doesn't name the trend weight: \(goalLine.label) \(goalLine.value as? String ?? "")"
        )
    }

    /// Weigh-ins without a goal: the trend weight and Set a Goal, which
    /// opens My Goals. With no weights at all: the empty state's Log Weight.
    @MainActor
    func testWeightHeaderWithoutAGoalAndEmptyWeight() {
        var app = launch("noGoal")
        select(section: "weight", title: "Weight", in: app)
        _ = element("weight.trendValue", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "weight.goalHeader").firstMatch.exists,
            "The goal header shows without a goal"
        )
        press("weight.setGoal", in: app)
        _ = element("goal-value", in: app)
        closeSettings(in: app)

        app.terminate()
        app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "weight", title: "Weight", in: app)
        press("weight-empty-log", in: app)
        XCTAssertTrue(waitForKeyboardFocus("weight-value", in: app), "Log Weight didn't focus the weight field")
    }

    /// With no profile and almost no data, nothing can be estimated. A
    /// birth date and a height are enough for the formula. The birth date
    /// saves only on Done: Cancel writes nothing, and Remove clears it.
    @MainActor
    func testEnterProfile() {
        let app = launch("sparse", animations: true)
        openSettings("myGoals", in: app)
        reveal("weightGoal.result", in: app)
        waitForText("birth date and height", in: "weightGoal.result", app: app)

        reveal("profile.heightCentimetres", in: app)
        type("165", into: "profile.heightCentimetres", in: app)
        #if os(macOS)
        app.typeKey(.return, modifierFlags: [])
        #endif
        // Closing Settings saves the height (the number pad has no Return
        // key to end editing).
        reopenSettings(app)

        // Cancel writes nothing: the row still offers Add.
        reveal("profile.birthDateAdd", in: app)
        press("profile.birthDateAdd", in: app)
        press("profile.birthDateCancel", in: app)
        let add = element("profile.birthDateAdd", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "profile.birthDate").firstMatch.exists,
            "Cancel saved a birth date")
        press(add)
        press("profile.birthDateDone", in: app)
        _ = element("profile.birthDate", in: app)
        attachSettingsScreenshot(named: "Profile entered", app: app)

        reveal("weightGoal.result", in: app)
        waitForText("To reach 75.0 kg by", in: "weightGoal.result", app: app)
        reveal("weightGoal.maintenanceFootnote", in: app)
        waitForText("calories a day, from your profile", in: "weightGoal.maintenanceFootnote", app: app)

        // Remove clears it, and the result asks for it again.
        reveal("profile.birthDate", in: app)
        press("profile.birthDate", in: app)
        press("profile.birthDateRemove", in: app)
        _ = element("profile.birthDateAdd", in: app)
        reveal("weightGoal.result", in: app)
        waitForText("birth date and height", in: "weightGoal.result", app: app)
    }

    /// A recommendation under the floor and too fast shows one calm warning
    /// row and offers the earliest target date that clears it. Use This
    /// Goal stays enabled. Changing the date removes the warning.
    @MainActor
    func testGentlerTargetDateClearsTheWarning() {
        let app = launch("steep")
        openSettings("myGoals", in: app)
        reveal("weightGoal.result", in: app)
        waitForText("To reach 74.0 kg by", in: "weightGoal.result", app: app)
        // In screen order, scrolling down only: a drag down from the top of
        // the form closes the sheet (see `launch`).
        revealBelow("weightGoal.warning", in: app)
        XCTAssertEqual(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").count, 1,
            "The warnings aren't one row")
        waitForText("A later target date", in: "weightGoal.warning", app: app)
        revealBelow("weightGoal.gentlerDate", in: app)
        let gentler = element("weightGoal.gentlerDate", in: app)
        XCTAssertTrue(gentler.label.contains("Change Target Date to"), "The offer reads \(gentler.label)")
        revealBelow("weightGoal.useThisGoal", in: app)
        waitForUseThisGoal(enabled: true, in: app)
        press(gentler)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").firstMatch.waitToDisappear(timeout: 10),
            "The warning stays after the gentler date")
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "weightGoal.gentlerDate").firstMatch.exists,
            "A date is still offered once there's no warning")
        waitForText("To reach 74.0 kg by", in: "weightGoal.result", app: app)
        #if os(macOS)
        // One undoable change: Undo brings the warning back.
        app.typeKey("z", modifierFlags: .command)
        _ = element("weightGoal.warning", in: app)
        #endif
    }

    /// A target date that would need a daily goal of zero or less gets no
    /// recommendation, warning or Use This Goal (issue #351): the result says
    /// the date can't be reached and offers a later one, which recommends
    /// a goal again.
    @MainActor
    func testDateOutOfReachOffersALaterDate() {
        let app = launch("outOfReach")
        openSettings("myGoals", in: app)
        reveal("weightGoal.result", in: app)
        waitForText("You can’t reach 70.0 kg by", in: "weightGoal.result", app: app)
        let result = element("weightGoal.result", in: app)
        XCTAssertFalse(result.label.contains("-"), "The result shows a negative number: \(result.label)")
        revealBelow("weightGoal.gentlerDate", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "weightGoal.useThisGoal").firstMatch.exists,
            "Use This Goal is offered with no goal to use")
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").firstMatch.exists,
            "A warning shows with no goal to warn about")
        attachSettingsScreenshot(named: "Weight Goal with a target date out of reach", app: app)
        press("weightGoal.gentlerDate", in: app)
        waitForText("To reach 70.0 kg by", in: "weightGoal.result", app: app)
        reveal("weightGoal.useThisGoal", in: app)
        waitForUseThisGoal(enabled: true, in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").firstMatch.exists,
            "The later date still warns")
    }

    /// A Daily Goal below the floor warns as it is typed, and still saves.
    @MainActor
    func testDailyGoalFloorWarning() {
        let app = launch("full")
        openSettings("myGoals", in: app)
        reveal("goal-value", in: app)
        expectField("goal-value", "2000", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "dailyGoal.warning").firstMatch.exists,
            "2,000 kcal warns"
        )
        replaceGoal(with: "1000", in: app)
        waitForText("1,200 calories a day is lower than usually advised", in: "dailyGoal.warning", app: app)
        attachSettingsScreenshot(named: "Daily Goal below the floor", app: app)

        closeSettings(in: app)
        let goalRow = app.descendants(matching: .any).matching(identifier: "today-row-goal").firstMatch
        XCTAssertTrue(
            goalRow.wait(for: \.[showing: "1,000"], toEqual: true, timeout: 30),
            "A goal below the floor wasn't saved: \(goalRow.label)"
        )
    }

    /// My Goals runs the Daily Goal, Weight Goal, the result, Profile and
    /// the goal history, and the Daily Goal's header names it.
    @MainActor
    func testMyGoalsOrderAndDailyGoalHeader() {
        let app = launch("full")
        openSettings("myGoals", in: app)
        // The first section, so it's on screen as My Goals opens.
        let header = displayedText("dailyGoal.header", in: app)
        XCTAssertEqual(header.lowercased(), "daily calorie goal", "The Daily Goal's header reads \(header)")
        let order = ["goal-value", "weightGoal.goalField", "weightGoal.result", "profile.birthDate", "goal-history-row"]
        var previous: XCUIElement?
        for identifier in order {
            revealBelow(identifier, in: app)
            let current = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
            // Both on screen at once, so their frames compare. A row that
            // has left the accessibility tree is above (scrolling only goes
            // down), which is the order too.
            if let previous, previous.exists {
                XCTAssertLessThan(previous.frame.minY, current.frame.minY, "\(identifier) isn't below the control before it")
            }
            previous = current
        }
    }

    /// A recommendation that breaks the floor warns beside the result until
    /// Use This Goal sets it; then the Daily Goal field warns instead. A
    /// projection never warns beside the result.
    @MainActor
    func testWarningMovesToTheDailyGoal() {
        var app = launch("full", animations: true)
        openSettings("myGoals", in: app)
        reveal("weightGoal.goalField", in: app)
        replace("weightGoal.goalField", with: "62", in: app)
        #if os(macOS)
        app.typeKey(.return, modifierFlags: [])
        #endif
        // Reopen Settings to save the field and put the number pad away.
        reopenSettings(app)
        reveal("weightGoal.result", in: app)
        waitForText("To reach 62.0 kg by", in: "weightGoal.result", app: app)
        reveal("weightGoal.warning", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "dailyGoal.warning").firstMatch.exists,
            "The Daily Goal warns about 2,000 kcal"
        )
        reveal("weightGoal.useThisGoal", in: app)
        press("weightGoal.useThisGoal", in: app)
        #if os(macOS)
        // A click on a Settings window that isn't key can only make it key:
        // press once more if the first one didn't set the goal.
        let useThisGoal = element("weightGoal.useThisGoal", in: app)
        if !useThisGoal.wait(for: \.isEnabled, toEqual: false, timeout: 3) {
            press(useThisGoal)
        }
        #endif
        waitForUseThisGoal(enabled: false, in: app)
        reveal("dailyGoal.warning", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").firstMatch.waitToDisappear(timeout: 10),
            "The warning stays beside the result once the goal is set"
        )

        // A projection (no target date) with a Daily Goal below the floor:
        // the warning is the Daily Goal's only.
        app.terminate()
        app = launch("lowGoal")
        openSettings("myGoals", in: app)
        reveal("weightGoal.result", in: app)
        waitForText("At your current daily goal", in: "weightGoal.result", app: app)
        reveal("dailyGoal.warning", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").firstMatch.exists,
            "A projection warns beside the result"
        )
    }

    /// A Daily Goal and a Goal Weight typed but not submitted are kept when
    /// the pane is left and opened again.
    @MainActor
    func testTypedGoalsAreSavedOnLeavingThePane() {
        let app = launch("full")
        openSettings("myGoals", in: app)
        // One field at a time, each followed by leaving the pane: with the
        // number pad up, iOS can't scroll to the other field reliably.
        reveal("weightGoal.goalField", in: app)
        replace("weightGoal.goalField", with: "70", in: app)
        leaveAndReturnToMyGoals(app)
        reveal("weightGoal.goalField", in: app)
        expectField("weightGoal.goalField", "70", in: app)

        reveal("goal-value", in: app)
        replace("goal-value", with: "1900", in: app)
        leaveAndReturnToMyGoals(app)
        reveal("goal-value", in: app)
        expectField("goal-value", "1900", in: app)
    }

    /// Leaves My Goals without submitting a field, then opens it again:
    /// Back on iOS, the Units tab on the Mac.
    @MainActor
    private func leaveAndReturnToMyGoals(_ app: XCUIApplication) {
        #if os(iOS)
        goBackInSheet(in: app)
        press("settings-pane-myGoals", in: app)
        #else
        openSettings("units", in: app)
        openSettings("myGoals", in: app)
        #endif
    }

    // MARK: Evidence tests

    /// Settings' Weight Goal with its recommendation, the Profile, Today's
    /// Weight Goal row, the Weight header and Trends' goal line.
    @MainActor
    func testEvidenceWeightGoalScreens() {
        let app = launch("full", animations: true)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)

            select(section: "today", title: "Today", in: app)
            openSettings("myGoals", in: app)
            reveal("weightGoal.result", in: app)
            waitForText("To reach", in: "weightGoal.result", app: app)
            reveal("weightGoal.goalField", in: app)
            attachSettingsScreenshot(named: "Weight Goal with a recommendation, \(appearance)", app: app)
            reveal("weightGoal.maintenanceFootnote", in: app)
            attachSettingsScreenshot(named: "Weight Goal result and footnote, \(appearance)", app: app)
            reveal("profile.heightCentimetres", in: app)
            attachSettingsScreenshot(named: "Profile, \(appearance)", app: app)
            closeSettings(in: app)

            select(section: "weight", title: "Weight", in: app)
            _ = element("weight.goalHeader", in: app)
            attachScreenshot(named: "Weight header with the goal, \(appearance)", app: app)
            press("add-weight", in: app)
            _ = waitForKeyboardFocus("weight-value", in: app)
            attachScreenshot(named: "Log Weight form, focused, \(appearance)", app: app)
            press(app.buttons["Cancel"].firstMatch)
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "weight-value").firstMatch.waitToDisappear(timeout: 30), "Log Weight didn't close")

            // Month shows detail, with the Goal Weight named at the edge;
            // 6 Months shows the whole gap to the goal line.
            select(section: "trends", title: "Trends", in: app)
            chooseTrendRange("Month", key: "2", in: app)
            _ = element("trends.weightGoalEdge", in: app)
            showTrendsGoalRow(in: app)
            attachScreenshot(named: "Trends Month with the Goal Weight at the edge, \(appearance)", app: app)
            chooseTrendRange("6 Months", key: "3", in: app)
            _ = element("trends.weightGoalLine", in: app)
            showTrendsGoalRow(in: app)
            attachScreenshot(named: "Trends 6 Months with the goal line, \(appearance)", app: app)
        }
    }

    /// Chooses a Trends range: View > Month (⌥⌘2) on the Mac, the picker's
    /// segment on iOS.
    @MainActor
    private func chooseTrendRange(_ title: String, key: String, in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(key, modifierFlags: [.command, .option])
        #else
        let picker = app.descendants(matching: .any).matching(identifier: "trends-range").firstMatch
        scroll(to: picker, in: app, direction: .up, maxDrags: 4)
        press(app.buttons[title].firstMatch)
        #endif
        _ = element("trends-weight-chart", in: app)
    }

    /// The Goal Weight row is below the weight chart: on iOS, scroll to it.
    @MainActor
    private func showTrendsGoalRow(in app: XCUIApplication) {
        let row = element("trends.weightGoalSummary", in: app)
        #if os(iOS)
        scroll(to: row, in: app, maxDrags: 3)
        #endif
        XCTAssertTrue(row.exists, "The Goal Weight row is missing from Trends")
    }

    /// The Weight header once the goal is reached, and without a goal.
    @MainActor
    func testEvidenceWeightHeaderReachedAndWithoutAGoal() {
        for (variant, name, identifier) in [("reached", "reached", "weight.goalHeader"), ("noGoal", "without a goal", "weight.trendValue")] {
            let app = launch(variant)
            select(section: "weight", title: "Weight", in: app)
            _ = element(identifier, in: app)
            for appearance in ["light", "dark"] {
                setAppearance(appearance, in: app)
                attachScreenshot(named: "Weight header \(name), \(appearance)", app: app)
            }
            app.terminate()
        }
    }

    /// The Weight header, history and the empty Weight screen at a larger
    /// text size.
    @MainActor
    func testEvidenceWeightLargerText() {
        let larger = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        var app = launchApp(arguments: ["-seed-weight-goal", "full", "-ui-appearance", "light", "-bodyWeightUnit", "kg"] + larger)
        select(section: "weight", title: "Weight", in: app)
        _ = element("weight.goalHeader", in: app)
        attachScreenshot(named: "Weight header with the goal, larger text", app: app)
        app.terminate()

        app = launchApp(arguments: ["-ui-appearance", "light"] + larger)
        select(section: "weight", title: "Weight", in: app)
        _ = element("weight-empty-log", in: app)
        attachScreenshot(named: "Empty Weight, larger text", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "Empty Weight, dark, larger text", app: app)
    }

    /// Settings' Weight Goal with a Daily Goal below the floor.
    @MainActor
    func testEvidenceWeightGoalFloorWarning() {
        let app = launch("lowGoal")
        captureSettings(
            "Weight Goal with a floor warning", result: "weightGoal.result", containing: "At your current daily goal",
            extra: "dailyGoal.warning", in: app
        )
    }

    /// The calm warning row with the gentler target date, and the target
    /// date picker before Done (the row still empty behind it).
    @MainActor
    func testEvidenceWeightGoalWarningAndDatePicker() {
        var app = launch("steep")
        captureSettings(
            "Weight Goal warning and gentler date", result: "weightGoal.result", containing: "To reach",
            extra: "weightGoal.gentlerDate", extraIsBelow: true, in: app
        )
        revealBelow("weightGoal.gentlerDate", in: app)
        press("weightGoal.gentlerDate", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "weightGoal.warning").firstMatch.waitToDisappear(timeout: 10),
            "The warning stays after the gentler date")
        reveal("weightGoal.result", in: app)
        attachSettingsScreenshot(named: "Weight Goal after the gentler date, dark", app: app)
        app.terminate()

        app = launch("sparse")
        openSettings("myGoals", in: app)
        reveal("profile.birthDateAdd", in: app)
        attachSettingsScreenshot(named: "Birth Date and Target Date rows, light", app: app)
        // The colour scheme switches before the picker opens (iOS sheets
        // keep the scheme they opened with).
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            reveal("profile.birthDateAdd", in: app)
            press("profile.birthDateAdd", in: app)
            _ = element("profile.birthDateDone", in: app)
            #if os(macOS)
            attachFullScreenshot(named: "Birth Date picker before Done, \(appearance)")
            #else
            attachScreenshot(named: "Birth Date picker before Done, \(appearance)", app: app)
            #endif
            press("profile.birthDateCancel", in: app)
            _ = element("profile.birthDateAdd", in: app)
        }
    }

    /// Settings' Weight Goal with no target date: where today's goal leads.
    @MainActor
    func testEvidenceWeightGoalProjection() {
        let app = launch("noDate")
        captureSettings("Weight Goal projection", result: "weightGoal.result", containing: "you would reach", in: app)
    }

    /// Settings' Weight Goal with no profile and little data.
    @MainActor
    func testEvidenceWeightGoalNothingAvailable() {
        let app = launch("sparse")
        captureSettings("Weight Goal with nothing available", result: "weightGoal.result", containing: "birth date and height", in: app)
    }

    /// Settings' Weight Goal once the trend has passed the goal.
    @MainActor
    func testEvidenceWeightGoalReached() {
        let app = launch("reached")
        captureSettings("Weight Goal reached", result: "weightGoal.result", containing: "Goal Reached", in: app)
    }

    // MARK: Helpers

    @MainActor
    private func launch(_ variant: String, animations: Bool = false) -> XCUIApplication {
        // `animations`: keeps UIKit's animations on iPhone (`launchApp`
        // turns them off, #288). With them off, `reveal`'s first drag, down
        // from the top of the form, closes the Settings sheet at once.
        let app = launchApp(arguments: ["-seed-weight-goal", variant, "-ui-appearance", "light", "-bodyWeightUnit", "kg"]
            + (animations ? ["-ui-animations", "YES"] : []))
        select(section: "today", title: "Today", in: app)
        _ = element("today-row-goal", in: app)
        return app
    }

    /// A screenshot of the open Settings: the whole screen on iOS, where
    /// it is a sheet, and its own window on the Mac.
    @MainActor
    private func attachSettingsScreenshot(named name: String, app: XCUIApplication) {
        #if os(macOS)
        let attachment = XCTAttachment(screenshot: app.windows["com_apple_SwiftUI_Settings_window"].screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
        #else
        attachScreenshot(named: name, app: app)
        #endif
    }

    @MainActor
    private func reopenSettings(_ app: XCUIApplication) {
        closeSettings(in: app)
        openSettings("myGoals", in: app)
    }

    /// Screenshots a Weight Goal state in Settings, light then dark.
    @MainActor
    private func captureSettings(
        _ name: String, result: String, containing text: String, extra: String? = nil, extraIsBelow: Bool = false,
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        openSettings("myGoals", in: app)
        reveal(result, in: app)
        waitForText(text, in: result, app: app, file: file, line: line)
        if let extra {
            // Below the result, `reveal`'s first drag, down, could close the
            // sheet from the top of the form (see `launch`).
            if extraIsBelow { revealBelow(extra, in: app) } else { reveal(extra, in: app, file: file, line: line) }
        }
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app, file: file, line: line)
            reveal(result, in: app)
            attachSettingsScreenshot(named: "\(name), \(appearance)", app: app)
        }
    }

    /// Scrolls Settings until the element is on screen, in the Settings
    /// form (iOS) or window (macOS). Rows below the fold aren't in the
    /// accessibility tree until shown, and rows above it can leave the
    /// screen as the result changes height.
    @MainActor
    private func reveal(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        let form = element("settings-form", in: app, file: file, line: line)
        if !(target.exists && target.isHittable) {
            scroll(to: target, in: form, direction: .up, maxDrags: 8)
        }
        if !(target.exists && target.isHittable) {
            scroll(to: target, in: form, direction: .down, maxDrags: 16)
        }
        #else
        _ = element(identifier, in: app, file: file, line: line)
        // As DeveloperSettingsUITests.revealInSettings: scroll the Settings
        // form until the element is inside it.
        let scrollView = app.scrollViews.containing(.any, identifier: "goal-value").firstMatch
        guard scrollView.exists, target.exists else { return }
        func inside() -> Bool {
            let visible = scrollView.frame
            return target.frame.minY >= visible.minY && target.frame.maxY <= visible.maxY
        }
        var delta: CGFloat = target.frame.midY > scrollView.frame.midY ? -120 : 120
        for _ in 0..<15 {
            if inside() { break }
            let before = abs(target.frame.midY - scrollView.frame.midY)
            scrollView.scroll(byDeltaX: 0, deltaY: delta)
            // Flip if that moved the element further away.
            if abs(target.frame.midY - scrollView.frame.midY) > before { delta = -delta }
        }
        #endif
        XCTAssertTrue(target.exists, "\(identifier) not found in Settings", file: file, line: line)
    }

    /// Waits for a text element to contain `text`.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(target.waitToExist(timeout: 30), "\(identifier) not found", file: file, line: line)
        XCTAssertTrue(
            target.wait(for: \.[showing: text], toEqual: true, timeout: 30),
            "\(identifier) doesn't show \"\(text)\": \(target.label) \(target.value as? String ?? "")",
            file: file, line: line
        )
    }

    @MainActor
    private func expectField(_ identifier: String, _ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = element(identifier, in: app, file: file, line: line)
        XCTAssertTrue(
            field.wait(for: \.stringValue, toEqual: text, timeout: 10),
            "\(identifier) shows \(field.stringValue ?? "nothing"), not \(text)",
            file: file, line: line
        )
    }

    @MainActor
    private func waitForUseThisGoal(enabled: Bool, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let button = element("weightGoal.useThisGoal", in: app, file: file, line: line)
        XCTAssertTrue(
            button.wait(for: \.isEnabled, toEqual: enabled, timeout: 10),
            "Use This Goal is \(enabled ? "disabled" : "enabled")", file: file, line: line
        )
    }

    /// Scrolls Settings down to the element, from the top. On iOS rows below
    /// the fold aren't in the accessibility tree until shown, so scrolling
    /// down only keeps every earlier row above the one revealed.
    @MainActor
    private func revealBelow(_ identifier: String, in app: XCUIApplication) {
        #if os(iOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        if !(target.exists && target.isHittable) {
            scroll(to: target, in: element("settings-form", in: app), direction: .down, maxDrags: 16)
        }
        XCTAssertTrue(target.exists, "\(identifier) not found in Settings")
        #else
        reveal(identifier, in: app)
        #endif
    }

    /// Replaces a number field's text, leaving it focused.
    @MainActor
    private func replace(_ identifier: String, with text: String, in app: XCUIApplication) {
        let field = element(identifier, in: app)
        #if os(macOS)
        press(field)
        // A click can land before the window is key: click again, a second
        // apart, until the field has the keyboard focus (as `type` does).
        let focused = app.descendants(matching: .any).matching(identifier: identifier)
            .matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
        for _ in 0..<3 {
            if focused.exists { break }
            sleep(1)
            press(field)
        }
        field.typeKey("a", modifierFlags: .command)
        field.typeText(text)
        #else
        // One tap, at the end of the right-aligned text: it focuses the
        // field and puts the cursor there. A second tap would land on the
        // number pad, which covers a field low on the screen. Delete it
        // all.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        // XCTest's typing sometimes loses a key ("1000" read "100", #283):
        // retype until the field shows the text. The field keeps the focus,
        // with the cursor after what it shows, so no second tap is needed.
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

    /// Replaces the Daily Goal field's text, leaving it focused.
    @MainActor
    private func replaceGoal(with text: String, in app: XCUIApplication) {
        replace("goal-value", with: text, in: app)
    }

    /// "1890" as "1,890", the way Today formats a goal.
    private static func grouped(_ digits: String) -> String {
        guard digits.count > 3 else { return digits }
        return "\(digits.dropLast(3)),\(digits.suffix(3))"
    }
}
