import XCTest

/// The welcome and the screen tips (plan 62). Every other test launches with
/// `-ui-testing`, which skips both; these ask for them with
/// `-show-welcome YES` and `-show-tips YES`. The Apple Health page never
/// appears here: the simulator has no Health, and the Mac has none.
final class WelcomeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Get Started through Units (Kilojoules), Profile and Weight Goal with
    /// nothing entered: each setup page counts its step, Skip Setup is on
    /// the trailing side on iPhone, the last button reads Skip and closes
    /// the welcome, and Today is in kJ.
    @MainActor
    func testWelcomeFlow() {
        let app = launchApp(arguments: ["-show-welcome", "YES"])

        _ = element("welcome-disclaimer", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "welcome-show-tips").firstMatch.exists,
            "Show Tips is still on the intro")
        press("welcome-get-started", in: app)

        skipAppleHealthIfShown(in: app)
        let total = expectStep(1, in: app)
        expectSkipSetupTrailing(in: app)
        chooseKilojoules(in: app)
        press("welcome-continue", in: app)
        _ = element("welcome.currentWeight", in: app)
        XCTAssertEqual(expectStep(2, in: app), total)
        press("welcome-continue", in: app)

        let done = element("welcome-done", in: app)
        XCTAssertEqual(expectStep(3, in: app), total)
        XCTAssertEqual(done.label, "Skip", "Nothing was entered, but the last button reads \(done.label)")
        revealInWelcome("welcome-show-tips", in: app)
        press(done)
        XCTAssertTrue(done.waitToDisappear(timeout: 30), "The welcome didn't close")
        // The units page wrote the preference Settings shows.
        openSettings("units", in: app)
        let energy = element("units-energy", in: app)
        XCTAssertTrue(
            "\(energy.label) \(energy.value ?? "")".contains("Kilojoules"),
            "Settings doesn't show Kilojoules: \(energy.label) \(energy.value ?? "")"
        )
        #if os(macOS)
        // Settings > About's disclaimer and button (testSettingsShowsWelcomeAgain
        // presses the button on iOS and the Help command on the Mac).
        openSettings("about", in: app)
        _ = element("settings-disclaimer", in: app)
        _ = element("settings-show-welcome", in: app)
        #endif
    }

    /// The welcome finishes goal setup: a current weight (typed twice, so
    /// the second corrects the first), a birth date from the picker and a
    /// height on Profile; a goal weight and target date on Weight Goal show
    /// the recommendation, Use This Goal sets the daily goal, and the last
    /// button reads Done. Afterwards Weight has one entry and My Goals has
    /// the goal and the daily goal. On iPhone the keyboard's Done stays
    /// clear of the Daily Goal field.
    @MainActor
    func testWelcomeFinishesGoalSetup() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-bodyWeightUnit", "kg"])
        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        press("welcome-continue", in: app)

        // Profile.
        type("84.5", into: "welcome.currentWeight", in: app)
        commitField(in: app)
        // Add moves focus, which logs the weight; the picker saves on Done.
        press("profile.birthDateAdd", in: app)
        press("profile.birthDateDone", in: app)
        _ = element("profile.birthDate", in: app)
        replaceText("84.2", in: "welcome.currentWeight", app: app)
        commitField(in: app)
        type("172", into: "profile.heightCentimetres", in: app)
        commitField(in: app)
        press("welcome-continue", in: app)

        // Weight Goal.
        let done = element("welcome-done", in: app)
        XCTAssertEqual(done.label, "Done", "The profile was entered, but the last button reads \(done.label)")
        type("76", into: "weightGoal.goalField", in: app)
        commitField(in: app)
        press("weightGoal.targetDateAdd", in: app)
        press("weightGoal.targetDateDone", in: app)
        _ = element("weightGoal.targetDate", in: app)
        dismissKeyboardIfShown(in: app)
        revealInWelcome("weightGoal.result", in: app)
        let result = element("weightGoal.result", in: app)
        XCTAssertTrue(
            result.wait(for: \.[showing: "To reach 76.0 kg by"], toEqual: true, timeout: 30),
            "No recommendation: \(result.label) \(result.value as? String ?? "")")
        revealInWelcome("weightGoal.useThisGoal", in: app)
        press("weightGoal.useThisGoal", in: app)
        let useThisGoal = element("weightGoal.useThisGoal", in: app)
        XCTAssertTrue(useThisGoal.wait(for: \.isEnabled, toEqual: false, timeout: 10), "Use This Goal didn't set the daily goal")
        revealInWelcome("goal-value", in: app)
        let dailyGoal = element("goal-value", in: app).stringValue ?? ""
        XCTAssertFalse(dailyGoal.isEmpty, "The Daily Goal is empty after Use This Goal")
        #if os(iOS)
        assertKeyboardDoneClear(of: element("goal-value", in: app), in: app, name: "welcome Daily Goal")
        dismissKeyboardIfShown(in: app)
        #endif
        press(done)
        XCTAssertTrue(done.waitToDisappear(timeout: 30), "The welcome didn't close")

        // One weigh-in: the second value corrected the first.
        select(section: "weight", title: "Weight", in: app)
        _ = element("weight-row-day", in: app)
        XCTAssertEqual(
            app.descendants(matching: .any).matching(identifier: "weight-row-day").count, 1,
            "The welcome logged more than one weigh-in")

        openSettings("myGoals", in: app)
        let goalWeight = element("weightGoal.goalField", in: app)
        XCTAssertTrue(goalWeight.wait(for: \.stringValue, toEqual: "76", timeout: 10), "My Goals shows \(goalWeight.stringValue ?? "no goal weight")")
        let goal = element("goal-value", in: app)
        XCTAssertTrue(goal.wait(for: \.stringValue, toEqual: dailyGoal, timeout: 10), "My Goals' Daily Goal is \(goal.stringValue ?? "empty"), not \(dailyGoal)")
    }

    /// With a weigh-in from Apple Health, Current Weight shows it and its
    /// source. Leaving it unchanged logs nothing, so the last button still
    /// reads Skip, and Weight keeps only the Health weigh-in.
    @MainActor
    func testCurrentWeightFromAppleHealth() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-seed-weight-goal", "healthWeighIn", "-bodyWeightUnit", "kg"])
        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        press("welcome-continue", in: app)

        let weight = element("welcome.currentWeight", in: app)
        XCTAssertTrue(weight.wait(for: \.stringValue, toEqual: "84.2", timeout: 10), "Current Weight shows \(weight.stringValue ?? "nothing")")
        let source = element("welcome.currentWeightSource", in: app)
        XCTAssertTrue(source[showing: "From Apple Health"], "The source reads \(source.label) \(source.value as? String ?? "")")
        press("welcome-continue", in: app)

        let done = element("welcome-done", in: app)
        XCTAssertEqual(done.label, "Skip", "An unchanged weight counted as entered: \(done.label)")
        press(done)
        XCTAssertTrue(done.waitToDisappear(timeout: 30), "The welcome didn't close")

        select(section: "weight", title: "Weight", in: app)
        _ = element("weight-row-day", in: app)
        XCTAssertEqual(
            app.descendants(matching: .any).matching(identifier: "weight-row-day").count, 1,
            "An unchanged Current Weight was logged")
    }

    /// A normal launch has no welcome. Settings > About shows the
    /// disclaimer and Show Welcome and Tips Again, and that action (Settings
    /// on iOS, the same action from Help on the Mac) opens the welcome.
    @MainActor
    func testSettingsShowsWelcomeAgain() {
        let app = launchApp()
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "welcome-get-started").firstMatch.exists,
            "The welcome showed on a normal launch"
        )

        #if os(macOS)
        // Help > Show Welcome and Tips Again from the main window. Settings'
        // button calls the same action; testWelcomeFlow checks it and the
        // disclaimer are in Settings. Clicking in the Settings window and
        // closing it was unreliable on the VMs. Wait for the main window
        // and activate the app first: straight after launch the app can
        // still be inactive, and the menu then never opens.
        XCTAssertTrue(app.windows.firstMatch.waitToExist(timeout: 30), "No main window")
        app.activate()
        app.menuBars.menuBarItems["Help"].click()
        let command = app.menuBars.menuItems["Show Welcome and Tips Again"]
        XCTAssertTrue(command.waitToExist(timeout: 10), "No Help > Show Welcome and Tips Again")
        command.click()
        #else
        openSettings("about", in: app)
        let disclaimer = app.descendants(matching: .any).matching(identifier: "settings-disclaimer").firstMatch
        XCTAssertTrue(disclaimer.waitToExist(timeout: 30), "No disclaimer in Settings")
        press("settings-show-welcome", in: app)
        #endif
        _ = element("welcome-get-started", in: app)
        _ = element("welcome-disclaimer", in: app)
    }

    /// Today's tip has a Turn Off Tips button. Pressing it turns every tip
    /// off, so Log shows none.
    @MainActor
    func testTurnOffTips() {
        let app = launchApp(arguments: ["-show-tips", "YES"])

        let turnOff = app.buttons["Turn Off Tips"].firstMatch
        XCTAssertTrue(turnOff.waitToExist(timeout: 30), "Today's tip didn't appear")
        press(turnOff)
        XCTAssertTrue(turnOff.waitToDisappear(timeout: 10), "The tip didn't close")

        select(section: "log", title: "Log", in: app)
        _ = element("log-add-menu", in: app)
        XCTAssertFalse(
            app.buttons["Turn Off Tips"].firstMatch.waitToExist(timeout: 5),
            "Log still shows a tip after Turn Off Tips"
        )
    }

    /// Every welcome page and Today's tip, in light and dark: Profile with
    /// a weigh-in from Apple Health, Weight Goal empty, with a goal weight
    /// and no target date (the Daily Goal under the result), and with a
    /// target date (the recommendation), then Show Tips at the bottom.
    @MainActor
    func testEvidenceWelcomeAndTips() {
        let app = launchApp(arguments: [
            "-show-welcome", "YES", "-show-tips", "YES", "-seed-weight-goal", "healthWeighInWithProfile", "-bodyWeightUnit", "kg",
        ])

        _ = element("welcome-disclaimer", in: app)
        shoot("Welcome 1 intro", in: app)

        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        _ = element("units-energy", in: app)
        shoot("Welcome 2 units", in: app)

        press("welcome-continue", in: app)
        _ = element("welcome.currentWeightSource", in: app)
        shoot("Welcome 3 profile", in: app)

        press("welcome-continue", in: app)
        _ = element("welcome-done", in: app)
        shoot("Welcome 4 weight goal, empty", in: app)

        type("76", into: "weightGoal.goalField", in: app)
        commitField(in: app)
        dismissKeyboardIfShown(in: app)
        revealInWelcome("weightGoal.result", in: app)
        _ = element("weightGoal.result", in: app).wait(for: \.[showing: "Daily Goal"], toEqual: true, timeout: 30)
        revealInWelcome("goal-value", in: app)
        shoot("Welcome 5 weight goal without a target date", in: app)

        revealInWelcome("weightGoal.targetDateAdd", in: app)
        press("weightGoal.targetDateAdd", in: app)
        press("weightGoal.targetDateDone", in: app)
        revealInWelcome("weightGoal.result", in: app)
        _ = element("weightGoal.result", in: app).wait(for: \.[showing: "To reach"], toEqual: true, timeout: 30)
        shoot("Welcome 6 weight goal with a recommendation", in: app)
        revealInWelcome("welcome-show-tips", in: app)
        shoot("Welcome 7 show tips", in: app)

        let done = element("welcome-done", in: app)
        press(done)
        XCTAssertTrue(done.waitToDisappear(timeout: 30), "The welcome didn't close")
        // Tips are on by default in the welcome, so Today's shows next.
        XCTAssertTrue(app.buttons["Turn Off Tips"].firstMatch.waitToExist(timeout: 30), "Today's tip didn't appear")
        #if os(macOS)
        // The Mac's popover opens above the window, outside a window shot.
        setAppearance("light", in: app)
        attachFullScreenshot(named: "Today tip, light")
        setAppearance("dark", in: app)
        attachFullScreenshot(named: "Today tip, dark")
        #else
        shoot("Today tip", in: app)
        #endif
    }

    #if os(iOS)
    /// Profile and Weight Goal at a larger text size.
    @MainActor
    func testEvidenceWelcomeLargerText() {
        let app = launchApp(arguments: [
            "-show-welcome", "YES", "-seed-weight-goal", "healthWeighInWithProfile", "-bodyWeightUnit", "kg",
            "-ui-appearance", "light", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        press("welcome-continue", in: app)
        _ = element("welcome.currentWeight", in: app)
        attachScreenshot(named: "Welcome profile, larger text", app: app)
        press("welcome-continue", in: app)
        _ = element("welcome-done", in: app)
        attachScreenshot(named: "Welcome weight goal, larger text", app: app)
    }
    #endif

    // MARK: Helpers

    /// Checks the page's "Step N of M" (the navigation subtitle on iOS, the
    /// button bar's caption on the Mac) and returns M.
    @MainActor
    @discardableResult
    private func expectStep(_ number: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> Int {
        let prefix = "Step \(number) of "
        #if os(macOS)
        let progress = element("welcome-progress", in: app, file: file, line: line)
        XCTAssertTrue(progress.wait(for: \.[showing: prefix], toEqual: true, timeout: 10), "No \"\(prefix)…\": \(progress.value as? String ?? progress.label)", file: file, line: line)
        let text = (progress.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? progress.label
        #else
        let progress = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
        XCTAssertTrue(progress.waitToExist(timeout: 10), "No \"\(prefix)…\" on the page", file: file, line: line)
        let text = progress.label
        #endif
        return Int(text.replacingOccurrences(of: prefix, with: "")) ?? 0
    }

    /// Skip Setup sits on the trailing side of the navigation bar on iPhone
    /// and iPad, clear of Back and the title.
    @MainActor
    private func expectSkipSetupTrailing(in app: XCUIApplication) {
        #if os(iOS)
        let skip = element("welcome-skip-setup", in: app)
        XCTAssertGreaterThan(skip.frame.midX, app.windows.firstMatch.frame.midX, "Skip Setup isn't on the trailing side")
        #endif
    }

    /// Ends editing a number field: Return on the Mac. On iOS the next
    /// tap moves focus, which saves.
    @MainActor
    private func commitField(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.return, modifierFlags: [])
        #endif
    }

    /// Puts the number pad away, so rows below it can be reached.
    @MainActor
    private func dismissKeyboardIfShown(in app: XCUIApplication) {
        #if os(iOS)
        let done = app.buttons["keyboard-done"].firstMatch
        if done.exists {
            press(done)
            _ = done.waitToDisappear(timeout: 5)
        }
        #endif
    }

    /// Replaces a number field's text. On iOS the field selects its number
    /// when focused, so typing replaces it.
    @MainActor
    private func replaceText(_ text: String, in identifier: String, app: XCUIApplication) {
        let field = element(identifier, in: app)
        press(field)
        #if os(macOS)
        field.typeKey("a", modifierFlags: .command)
        #endif
        field.typeText(text)
        XCTAssertTrue(field.wait(for: \.stringValue, toEqual: text, timeout: 5), "\(identifier) shows \(field.stringValue ?? "nothing"), not \(text)")
    }

    /// Scrolls the welcome's page to an element below the fold.
    @MainActor
    private func revealInWelcome(_ identifier: String, in app: XCUIApplication) {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(iOS)
        if !(target.exists && target.isHittable) {
            scroll(to: target, in: app, direction: .down, maxDrags: 12)
        }
        #else
        if target.waitToExist(timeout: 10) { reveal(target) }
        #endif
        XCTAssertTrue(target.exists, "\(identifier) not found in the welcome")
    }

    /// A screenshot in light, then in dark, switching in place.
    @MainActor
    private func shoot(_ name: String, in app: XCUIApplication) {
        setAppearance("light", in: app)
        attachScreenshot(named: "\(name), light", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "\(name), dark", app: app)
    }

    /// The Apple Health page is there only with Health available, which
    /// the simulator and the Mac don't have; handle it if it ever is.
    @MainActor
    private func skipAppleHealthIfShown(in app: XCUIApplication) {
        #if os(iOS)
        let notNow = app.descendants(matching: .any).matching(identifier: "welcome-not-now").firstMatch
        let units = app.descendants(matching: .any).matching(identifier: "units-energy").firstMatch
        if !units.waitToExist(timeout: 2), notNow.waitToExist(timeout: 10) {
            press(notNow)
        }
        #endif
    }

    @MainActor
    private func chooseKilojoules(in app: XCUIApplication) {
        press("units-energy", in: app)
        #if os(macOS)
        let item = app.menuItems["Kilojoules (kJ)"].firstMatch
        #else
        let item = app.buttons["Kilojoules (kJ)"].firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "Kilojoules option missing")
        press(item)
    }
}
