import XCTest

/// The weight goal: Settings' Weight Goal and Profile sections, Today's
/// Weight Goal row, the Weight header and Trends' goal line.
///
/// Launched with `-seed-weight-goal <variant>` (`UITestSeed+WeightGoal`):
/// about six weeks of meals and weigh-ins trending from 82 to 79 kg, Active
/// Energy and a profile, relative to today. Variants: `full` (a 75 kg goal
/// with a target date, a 2,000 kcal Daily Goal), `noGoal`, `noDate` (a
/// projection), `lowGoal` (a Daily Goal below the floor), `reached` and
/// `sparse` (no profile, almost no data).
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
        openSettings(app)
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
        reveal("weightGoal.targetDateToggle", in: app)
        flip("weightGoal.targetDateToggle", in: app)
        _ = element("weightGoal.datePicker", in: app)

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

        // Today's Goal row shows the recommendation.
        closeSettings(app)
        let goalRow = app.descendants(matching: .any).matching(identifier: "today-row-goal").firstMatch
        let shown = Self.grouped(recommended)
        XCTAssertTrue(
            goalRow.wait(for: \.[showing: shown], toEqual: true, timeout: 30),
            "Today's Goal row doesn't show \(shown): \(goalRow.label)"
        )
    }

    /// Clear Weight Goal removes the goal, its result and Today's Weight
    /// Goal row. On the Mac Undo brings the goal back.
    @MainActor
    func testClearGoal() {
        let app = launch("full")
        let todayRow = app.descendants(matching: .any).matching(identifier: "today.weightGoalRow").firstMatch
        #if os(iOS)
        scroll(to: todayRow, in: app)
        #endif
        _ = element("today.weightGoalRow", in: app)

        openSettings(app)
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
        _ = element("weightGoal.result", in: app)
        _ = element("weightGoal.clear", in: app)
        press("weightGoal.clear", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "weightGoal.result").firstMatch.waitToDisappear(timeout: 10),
            "The result stays after Clear Weight Goal"
        )
        #endif

        closeSettings(app)
        XCTAssertTrue(todayRow.waitToDisappear(timeout: 30), "Today still shows the Weight Goal row")
    }

    /// With no profile and almost no data, nothing can be estimated. A
    /// birth date and a height are enough for the formula.
    @MainActor
    func testEnterProfile() {
        let app = launch("sparse")
        openSettings(app)
        reveal("weightGoal.result", in: app)
        waitForText("birth date and height", in: "weightGoal.result", app: app)

        reveal("profile.heightCentimetres", in: app)
        type("165", into: "profile.heightCentimetres", in: app)
        #if os(macOS)
        app.typeKey(.return, modifierFlags: [])
        #endif
        reveal("profile.birthDateToggle", in: app)
        flip("profile.birthDateToggle", in: app)
        _ = element("profile.birthDate", in: app)
        attachSettingsScreenshot(named: "Profile entered", app: app)

        // Closing Settings saves the height (the number pad has no Return
        // key to end editing), and reopening shows the result without it.
        reopenSettings(app)
        reveal("weightGoal.result", in: app)
        waitForText("To reach 75.0 kg by", in: "weightGoal.result", app: app)
        reveal("weightGoal.maintenanceFootnote", in: app)
        waitForText("profile", in: "weightGoal.maintenanceFootnote", app: app)
    }

    /// A Daily Goal below the floor warns as it is typed, and still saves.
    @MainActor
    func testDailyGoalFloorWarning() {
        let app = launch("full")
        openSettings(app)
        expectField("goal-value", "2000", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "dailyGoal.warning").firstMatch.exists,
            "2,000 kcal warns"
        )
        replaceGoal(with: "1000", in: app)
        waitForText("below 1,200", in: "dailyGoal.warning", app: app)
        attachSettingsScreenshot(named: "Daily Goal below the floor", app: app)

        closeSettings(app)
        let goalRow = app.descendants(matching: .any).matching(identifier: "today-row-goal").firstMatch
        XCTAssertTrue(
            goalRow.wait(for: \.[showing: "1,000"], toEqual: true, timeout: 30),
            "A goal below the floor wasn't saved: \(goalRow.label)"
        )
    }

    // MARK: Evidence tests

    /// Settings' Weight Goal with its recommendation, the Profile, Today's
    /// Weight Goal row, the Weight header and Trends' goal line.
    @MainActor
    func testEvidenceWeightGoalScreens() {
        let app = launch("full")
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)

            select(section: "today", title: "Today", in: app)
            openSettings(app)
            reveal("weightGoal.result", in: app)
            waitForText("To reach", in: "weightGoal.result", app: app)
            reveal("weightGoal.goalField", in: app)
            attachSettingsScreenshot(named: "Weight Goal with a recommendation, \(appearance)", app: app)
            reveal("weightGoal.maintenanceFootnote", in: app)
            attachSettingsScreenshot(named: "Weight Goal result and footnote, \(appearance)", app: app)
            reveal("profile.heightCentimetres", in: app)
            attachSettingsScreenshot(named: "Profile, \(appearance)", app: app)
            closeSettings(app)

            select(section: "today", title: "Today", in: app)
            let todayRow = app.descendants(matching: .any).matching(identifier: "today.weightGoalRow").firstMatch
            #if os(iOS)
            scroll(to: todayRow, in: app)
            #endif
            _ = element("today.weightGoalRow", in: app)
            attachScreenshot(named: "Today's Weight Goal row, \(appearance)", app: app)

            select(section: "weight", title: "Weight", in: app)
            _ = element("weight.goalHeader", in: app)
            attachScreenshot(named: "Weight header with the goal, \(appearance)", app: app)

            select(section: "trends", title: "Trends", in: app)
            _ = element("trends.weightGoalLine", in: app)
            _ = element("trends.weightGoalSummary", in: app)
            attachScreenshot(named: "Trends weight chart with the goal line, \(appearance)", app: app)
        }
    }

    /// Settings' Weight Goal with a Daily Goal below the floor.
    @MainActor
    func testEvidenceWeightGoalFloorWarning() {
        let app = launch("lowGoal")
        captureSettings(
            "Weight Goal with a floor warning", result: "weightGoal.result", containing: "At your current daily goal",
            extra: "weightGoal.warning", in: app
        )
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
    private func launch(_ variant: String) -> XCUIApplication {
        let app = launchApp(arguments: ["-seed-weight-goal", variant, "-ui-appearance", "light", "-bodyWeightUnit", "kg"])
        select(section: "today", title: "Today", in: app)
        _ = element("today-row-goal", in: app)
        return app
    }

    /// Opens Settings (General on the Mac) and waits for the Daily Goal.
    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        let general = app.toolbars.buttons["General"].firstMatch
        if general.waitToExist(timeout: 30) { general.click() }
        #else
        press("open-settings", in: app)
        #endif
        _ = element("goal-value", in: app)
    }

    /// Closes Settings: Done on iPhone and iPad, ⌘W on the Mac.
    @MainActor
    private func closeSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("w", modifierFlags: .command)
        #else
        press(app.navigationBars.buttons["Done"].firstMatch)
        #endif
        let field = app.descendants(matching: .any).matching(identifier: "goal-value").firstMatch
        XCTAssertTrue(field.waitToDisappear(timeout: 30), "Settings didn't close")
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
        closeSettings(app)
        openSettings(app)
    }

    /// Screenshots a Weight Goal state in Settings, light then dark.
    @MainActor
    private func captureSettings(
        _ name: String, result: String, containing text: String, extra: String? = nil,
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        openSettings(app)
        reveal(result, in: app)
        waitForText(text, in: result, app: app, file: file, line: line)
        if let extra { reveal(extra, in: app, file: file, line: line) }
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
        for _ in 0..<15 where !inside() {
            let before = abs(target.frame.midY - scrollView.frame.midY)
            scrollView.scroll(byDeltaX: 0, deltaY: delta)
            // Flip if that moved the element further away.
            if abs(target.frame.midY - scrollView.frame.midY) > before { delta = -delta }
        }
        #endif
        XCTAssertTrue(target.exists, "\(identifier) not found in Settings", file: file, line: line)
    }

    /// Flips a switch. On iOS a tap in the middle of the row hits its
    /// label, which doesn't flip it.
    @MainActor
    private func flip(_ identifier: String, in app: XCUIApplication) {
        let toggle = element(identifier, in: app)
        #if os(macOS)
        toggle.click()
        #else
        let control = toggle.switches.firstMatch
        if control.exists {
            control.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        #endif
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

    /// Replaces the Daily Goal field's text, leaving it focused.
    @MainActor
    private func replaceGoal(with text: String, in app: XCUIApplication) {
        let field = element("goal-value", in: app)
        press(field)
        #if os(macOS)
        field.typeKey("a", modifierFlags: .command)
        field.typeText(text)
        #else
        // Put the cursor at the end of the right-aligned text and delete
        // it all.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let current = field.stringValue ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2) + text)
        #endif
        expectField("goal-value", text, in: app)
    }

    /// "1890" as "1,890", the way Today formats a goal.
    private static func grouped(_ digits: String) -> String {
        guard digits.count > 3 else { return digits }
        return "\(digits.dropLast(3)),\(digits.suffix(3))"
    }
}
