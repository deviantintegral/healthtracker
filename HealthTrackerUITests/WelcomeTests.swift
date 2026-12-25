import XCTest

/// The welcome and the screen tips (plan 62). Every other test launches with
/// `-ui-testing`, which skips both; these ask for them with
/// `-show-welcome YES` and `-show-tips YES`. The Apple Health page appears
/// on iOS only with `-fake-health YES`: otherwise the tests take it to have
/// no Health, and the Mac has none. `-icloud-check` scripts
/// the check of iCloud before the welcome (`ICloudArrival.Script`).
final class WelcomeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Get Started through Apple Health (iOS, with the fake held connecting:
    /// progress shows, with no Back and a disabled Skip Setup), Units
    /// (Kilojoules), Profile and Weight Goal with nothing entered: each
    /// setup page counts its step, Skip Setup is on
    /// the trailing side on iPhone, the last button reads Skip and closes
    /// the welcome, and Today is in kJ. Connecting fills the empty profile
    /// from Health (iOS), which doesn't count as entered.
    @MainActor
    func testWelcomeFlow() {
        let app = launchApp(arguments: [
            "-show-welcome", "YES", "-fake-health", "YES", "-fake-health-profile", "YES",
            "-fake-health-connect-delay", "15", "-bodyWeightUnit", "kg",
        ])

        _ = element("welcome-disclaimer", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "welcome-show-tips").firstMatch.exists,
            "Show Tips is still on the intro")
        press("welcome-get-started", in: app)

        #if os(iOS)
        connectFakeHealth(in: app)
        #endif
        // Units is step 1 of 3, or 2 of 4 after the Apple Health step.
        let units = step("Units", in: app, oneOf: ["Step 1 of 3", "Step 2 of 4"])
        XCTAssertEqual(units.total - units.number, 2, "Units isn't two steps from the end: \(units)")
        expectSkipSetupTrailing(in: app)
        chooseKilojoules(in: app)
        press("welcome-continue", in: app)
        _ = element("welcome.currentWeight", in: app)
        let profile = step("Profile", in: app, after: units)
        XCTAssertEqual([profile.number, profile.total], [units.number + 1, units.total])
        #if os(iOS)
        expectHeight("180", in: app)
        #endif
        press("welcome-continue", in: app)

        let done = element("welcome-done", in: app)
        let weightGoal = step("Weight Goal", in: app, after: profile)
        XCTAssertEqual([weightGoal.number, weightGoal.total], [units.total, units.total])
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
        dismissKeyboardIfShown(in: app)
        // Leaving the field logged it.
        let source = element("welcome.currentWeightSource", in: app)
        XCTAssertTrue(source.wait(for: \.[showing: "Logged"], toEqual: true, timeout: 10), "84.5 wasn't logged: \(source.label)")
        // The picker saves on Done.
        press("profile.birthDateAdd", in: app)
        press("profile.birthDateDone", in: app)
        _ = element("profile.birthDate", in: app)
        replaceText("84.2", in: "welcome.currentWeight", app: app)
        commitField(in: app)
        dismissKeyboardIfShown(in: app)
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
        // Show Tips is below the Daily Goal, so this brings the field well
        // clear of the button bar.
        revealInWelcome("welcome-show-tips", in: app)
        revealInWelcome("goal-value", in: app)
        let dailyGoal = element("goal-value", in: app).stringValue ?? ""
        XCTAssertFalse(dailyGoal.isEmpty, "The Daily Goal is empty after Use This Goal")
        // The Daily Goal's footer is about past days, and there are none yet.
        let pastDays = app.staticTexts.matching(NSPredicate(
            format: "label CONTAINS %@ OR value CONTAINS %@", "Past days keep", "Past days keep")).firstMatch
        XCTAssertFalse(pastDays.exists, "The welcome shows the Daily Goal's footer")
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
        let value = element("weight-row-value", in: app)
        XCTAssertTrue(value[showing: "84.2"], "The weigh-in wasn't corrected to 84.2: \(value.label)")

        openSettings("myGoals", in: app)
        let goalWeight = element("weightGoal.goalField", in: app)
        XCTAssertTrue(goalWeight.wait(for: \.stringValue, toEqual: "76", timeout: 10), "My Goals shows \(goalWeight.stringValue ?? "no goal weight")")
        let goal = element("goal-value", in: app)
        XCTAssertTrue(goal.wait(for: \.stringValue, toEqual: dailyGoal, timeout: 10), "My Goals' Daily Goal is \(goal.stringValue ?? "empty"), not \(dailyGoal)")
        XCTAssertTrue(pastDays.waitToExist(timeout: 10), "My Goals lost the Daily Goal's footer")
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

        // Skip above already shows nothing was logged (the latest weigh-in
        // is unchanged); Weight still shows the Health weigh-in.
        select(section: "weight", title: "Weight", in: app)
        let row = element("weight-row-health", in: app)
        XCTAssertTrue(row[showing: "84.2"], "Weight doesn't show the Health weigh-in: \(row.label)")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "weight-row-health").count, 1)
    }

    /// Issue #346. A goal typed on Weight Goal isn't saved while its field
    /// has the keyboard, so the last button still reads Skip: it asks before
    /// closing. Cancel keeps the welcome and the goal, which saves once its
    /// field loses focus, and the button reads Done. A Daily Goal typed next
    /// is thrown away when Skip Setup's question is answered with Skip, and
    /// the saved Goal Weight stays.
    @MainActor
    func testSkipAsksBeforeLosingATypedGoal() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-bodyWeightUnit", "kg"])
        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        press("welcome-continue", in: app)
        _ = element("welcome.currentWeight", in: app)
        press("welcome-continue", in: app)

        // The last button's Skip, with a Goal Weight still being typed.
        let done = element("welcome-done", in: app)
        type("76", into: "weightGoal.goalField", in: app)
        XCTAssertEqual(done.label, "Skip", "A goal still being typed counted as entered: \(done.label)")
        press(done)
        let skip = skipQuestionButton("welcome-confirm-skip", title: "Skip", in: app)
        XCTAssertTrue(skip.waitToExist(timeout: 10), "Skip closed the welcome without asking about the typed goal")
        XCTAssertTrue(
            skipQuestionText("Are you sure you want to skip setup?", in: app).exists,
            "The question doesn't name skipping setup")
        XCTAssertTrue(
            skipQuestionText("Any changes to your goals will be lost.", in: app).exists,
            "The question doesn't say what is lost")
        // The whole screen: on the Mac the question is outside a window shot.
        attachFullScreenshot(named: "Welcome skip question")
        press(skipQuestionButton("welcome-cancel-skip", title: "Cancel", in: app))
        XCTAssertTrue(skip.waitToDisappear(timeout: 10), "The question didn't close")
        XCTAssertTrue(done.exists, "Cancel closed the welcome")

        // Cancel kept the goal. It is saved once its field has lost focus:
        // to the question, to the keyboard's Done, or to another field.
        dismissKeyboardIfShown(in: app)
        if !done.wait(for: \.label, toEqual: "Done", timeout: 5) {
            revealInWelcome("goal-value", in: app)
            press("goal-value", in: app)
        }
        XCTAssertTrue(
            done.wait(for: \.label, toEqual: "Done", timeout: 10),
            "76 wasn't saved after Cancel: the last button reads \(done.label)")
        // The saved goal's result appears above the Daily Goal and moves it:
        // wait for it, so the press below lands on the field.
        _ = element("weightGoal.result", in: app)
        revealInWelcome("welcome-show-tips", in: app)
        revealInWelcome("goal-value", in: app)
        waitUntilSettled(element("goal-value", in: app))
        type("1800", into: "goal-value", in: app)

        // Skip Setup, with a Daily Goal still being typed.
        press("welcome-skip-setup", in: app)
        let confirm = skipQuestionButton("welcome-confirm-skip", title: "Skip", in: app)
        XCTAssertTrue(confirm.waitToExist(timeout: 10), "Skip Setup closed the welcome without asking about the typed Daily Goal")
        press(confirm)
        XCTAssertTrue(done.waitToDisappear(timeout: 30), "The welcome didn't close")

        openSettings("myGoals", in: app)
        let goalWeight = element("weightGoal.goalField", in: app)
        XCTAssertTrue(
            goalWeight.wait(for: \.stringValue, toEqual: "76", timeout: 10),
            "My Goals shows \(goalWeight.stringValue ?? "no goal weight"), not the saved 76")
        let goal = element("goal-value", in: app)
        XCTAssertNotEqual(goal.stringValue, "1800", "Skip kept the Daily Goal it asked about")
    }

    /// Another device's data arrives during the check of iCloud, one old
    /// weight first and the rest 6 seconds later. The check stays up between
    /// them (it closed at the first record before). Then the Mac
    /// goes straight to the app, and iPhone and iPad offer only Apple Health,
    /// with no steps to count or skip. Connecting keeps the height that
    /// arrived (168 cm), not Health's (180 cm).
    @MainActor
    func testDataFromICloudSkipsTheWelcome() {
        let app = launchApp(arguments: [
            "-show-welcome", "YES", "-icloud-check", "arrives", "-fake-health", "YES", "-fake-health-profile", "YES",
            "-bodyWeightUnit", "kg",
        ])
        let getStarted = app.descendants(matching: .any).matching(identifier: "welcome-get-started").firstMatch
        // The first weight arrives 2 seconds after the check appears.
        let check = element("welcome-checking-icloud", in: app)
        XCTAssertEqual(displayedText("welcome-icloud-note", in: app), "This can take a minute.")
        XCTAssertFalse(check.waitToDisappear(timeout: 4), "The check closed when the first record arrived")

        #if os(iOS)
        let connect = element("welcome-connect-health", in: app)
        XCTAssertFalse(getStarted.exists, "The whole welcome shows")
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "welcome-skip-setup").firstMatch.exists,
            "Skip Setup is beside Not Now")
        XCTAssertFalse(
            app.navigationBars["Apple Health"].staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Step "))
                .firstMatch.exists,
            "The only page counts steps")
        waitUntilSettled(connect)
        press(connect)
        XCTAssertTrue(connect.waitToDisappear(timeout: 60), "Connecting didn't close the welcome")
        #else
        XCTAssertTrue(check.waitToDisappear(timeout: 30), "The check didn't close")
        XCTAssertFalse(getStarted.exists, "The welcome shows")
        #endif

        openSettings("myGoals", in: app)
        expectHeight("168", in: app)
    }

    /// iCloud has nothing: the check gives way to the whole welcome.
    @MainActor
    func testNoDataInICloudShowsTheWholeWelcome() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-icloud-check", "none"])
        _ = element("welcome-get-started", in: app)
        _ = element("welcome-disclaimer", in: app)
    }

    /// Set Up Now ends the check with the whole welcome. Another device's
    /// data then arrives after a height was typed: the welcome offers it, and
    /// Use iCloud Data leaves only the Apple Health page on iPhone and iPad,
    /// closes the welcome on the Mac, and shows that device's height (168 cm)
    /// rather than the one typed (180 cm).
    @MainActor
    func testSetUpNowThenDataFromICloudArrives() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-icloud-check", "late", "-bodyWeightUnit", "kg"])
        _ = element("welcome-checking-icloud", in: app)
        press("welcome-set-up-now", in: app)
        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        press("welcome-continue", in: app)
        type("180", into: "profile.heightCentimetres", in: app)
        commitField(in: app)
        dismissKeyboardIfShown(in: app)

        let use = skipQuestionButton("welcome-use-icloud-data", title: "Use iCloud Data", in: app)
        XCTAssertTrue(use.waitToExist(timeout: 20), "The data that arrived wasn't offered")
        attachScreenshot(named: "Welcome iCloud data offer", app: app)
        press(use)
        let page = app.descendants(matching: .any).matching(identifier: "welcome-continue").firstMatch
        XCTAssertTrue(page.waitToDisappear(timeout: 30), "The welcome didn't leave Profile")
        #if os(iOS)
        let notNow = element("welcome-not-now", in: app)
        waitUntilSettled(notNow)
        press(notNow)
        XCTAssertTrue(notNow.waitToDisappear(timeout: 30), "Not Now didn't close the welcome")
        #endif

        openSettings("myGoals", in: app)
        expectHeight("168", in: app)
        let goalWeight = element("weightGoal.goalField", in: app)
        XCTAssertTrue(
            goalWeight.wait(for: \.stringValue, toEqual: "65", timeout: 10),
            "My Goals shows \(goalWeight.stringValue ?? "no goal weight"), not the other device's 65")
    }

    /// After an update (`-show-whats-new YES`), What's New opens with the
    /// notes and closes with Continue (Escape on the Mac), with no welcome.
    /// It can be opened again from Settings > About, or from Help on the Mac.
    /// Then Settings > About shows the disclaimer and Show Welcome and Tips Again, and that action (Settings
    /// on iOS, the same action from Help on the Mac) opens the welcome.
    @MainActor
    func testSettingsShowsWelcomeAgain() {
        let app = launchApp(arguments: ["-show-whats-new", "YES"])
        let closeNotes = element("whats-new-continue", in: app)
        // The newest release leads the list, with its notes right under its
        // version, and no release is drawn twice.
        // Any type: a header isn't a static text on the Mac.
        let versions = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "whats-new-version-"))
        XCTAssertTrue(versions.firstMatch.waitToExist(timeout: 10), "What’s New has no release")
        let shown = versions.allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(Set(shown).count, shown.count, "What’s New repeats a release: \(shown)")
        let note = element("whats-new-note", in: app)
        let gap = note.frame.minY - versions.firstMatch.frame.maxY
        XCTAssertTrue((0..<80).contains(gap), "The first release has no notes under it: \(gap) points")
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        press(closeNotes)
        #endif
        XCTAssertTrue(closeNotes.waitToDisappear(timeout: 30), "What’s New didn't close")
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
        XCTAssertTrue(app.menuBars.menuItems["What’s New in HealthTracker"].exists, "No Help > What’s New in HealthTracker")
        command.click()
        #else
        openSettings("about", in: app)
        let disclaimer = app.descendants(matching: .any).matching(identifier: "settings-disclaimer").firstMatch
        XCTAssertTrue(disclaimer.waitToExist(timeout: 30), "No disclaimer in Settings")
        _ = element("settings-whats-new", in: app)
        press("settings-show-welcome", in: app)
        #endif
        _ = element("welcome-get-started", in: app)
        _ = element("welcome-disclaimer", in: app)
    }

    /// Today's tip has no Turn Off Tips button and closes with its close
    /// button. Settings > About's Show Tips, switched off, turns every tip
    /// off, so Log shows none.
    @MainActor
    func testTipsCloseAndShowTipsTurnsThemOff() {
        let app = launchApp(arguments: ["-show-tips", "YES"])

        let today = tipTitle("Your Day at a Glance", in: app)
        XCTAssertTrue(today.waitToExist(timeout: 30), "Today's tip didn't appear")
        XCTAssertFalse(app.buttons["Turn Off Tips"].firstMatch.exists, "The tip still has Turn Off Tips")
        closeTip(in: app)
        XCTAssertTrue(today.waitToDisappear(timeout: 10), "The tip didn't close")

        openSettings("about", in: app)
        let showTips = element("settings-show-tips", in: app)
        XCTAssertEqual(showTips.stringValue, "1", "Show Tips isn't on")
        attachScreenshot(named: "Settings > About, Show Tips on", app: app)
        // Let the pane's push finish: a tap during it misses the switch.
        _ = showTips.wait(for: \.isHittable, toEqual: true, timeout: 10)
        waitUntilSettled(showTips)
        flip(showTips)
        XCTAssertTrue(showTips.wait(for: \.stringValue, toEqual: "0", timeout: 10), "Show Tips didn't turn off")
        closeSettings(in: app)

        select(section: "log", title: "Log", in: app)
        _ = element("log-add-menu", in: app)
        XCTAssertFalse(
            tipTitle("Log Food", in: app).waitToExist(timeout: 5),
            "Log still shows a tip with Show Tips off"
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
        XCTAssertTrue(tipTitle("Your Day at a Glance", in: app).waitToExist(timeout: 30), "Today's tip didn't appear")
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

    /// What's New with every release's notes, in light and dark.
    @MainActor
    func testEvidenceWhatsNew() {
        let app = launchApp(arguments: ["-show-whats-new", "YES"])
        waitUntilSettled(element("whats-new-continue", in: app))
        shoot("Whats New", in: app)
    }

    /// The check of iCloud, with its notes at first, for a slow sync and for no
    /// network,
    /// and, on iPhone and iPad, the Apple Health page alone, in light and
    /// dark, then the check at a larger text size.
    @MainActor
    func testEvidenceWelcomeICloud() {
        for (script, name) in [("waiting", ""), ("slow", ", slow"), ("offline", ", offline")] {
            let app = launchApp(arguments: ["-show-welcome", "YES", "-icloud-check", script])
            _ = element("welcome-icloud-note", in: app)
            shoot("Welcome checking iCloud\(name)", in: app)
        }

        #if os(iOS)
        var app = launchApp(arguments: ["-show-welcome", "YES", "-icloud-check", "arrives", "-fake-health", "YES"])
        waitUntilSettled(element("welcome-connect-health", in: app))
        shoot("Welcome Apple Health only", in: app)

        app = launchApp(arguments: [
            "-show-welcome", "YES", "-icloud-check", "slow",
            "-ui-appearance", "light", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        _ = element("welcome-icloud-note", in: app)
        attachScreenshot(named: "Welcome checking iCloud, larger text", app: app)
        #endif
    }

    #if os(iOS)
    /// The Apple Health page, before and while connecting, in light and
    /// dark. The fake is held long enough for both screenshots.
    @MainActor
    func testEvidenceWelcomeAppleHealth() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-fake-health", "YES", "-fake-health-connect-delay", "30"])
        press("welcome-get-started", in: app)
        let connect = element("welcome-connect-health", in: app)
        waitUntilSettled(connect)
        shoot("Welcome Apple Health", in: app)

        press(connect)
        _ = element("welcome-connecting", in: app)
        shoot("Welcome Apple Health, connecting", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "units-energy").firstMatch.waitToExist(timeout: 60),
            "Connecting didn't move on to Units")
    }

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

    #if os(iOS)
    /// Connects on the Apple Health page. While it connects: progress, no
    /// Back, and Skip Setup and both buttons disabled. Then Units, where
    /// Skip Setup works again.
    @MainActor
    private func connectFakeHealth(in app: XCUIApplication) {
        let connect = element("welcome-connect-health", in: app)
        // The page slides in: a press mid-push lands where the button was.
        waitUntilSettled(connect)
        let back = app.navigationBars["Apple Health"].buttons.matching(identifier: "BackButton").firstMatch
        XCTAssertTrue(back.waitToExist(timeout: 10), "No Back before connecting")
        press(connect)
        _ = element("welcome-connecting", in: app)
        XCTAssertFalse(element("welcome-skip-setup", in: app).isEnabled, "Skip Setup works while connecting")
        XCTAssertFalse(element("welcome-not-now", in: app).isEnabled, "Not Now works while connecting")
        XCTAssertFalse(connect.isEnabled, "Connect Apple Health works while connecting")
        XCTAssertTrue(back.waitToDisappear(timeout: 5), "Back shows while connecting")

        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "units-energy").firstMatch.waitToExist(timeout: 30),
            "Connecting didn't move on to Units")
        XCTAssertTrue(element("welcome-skip-setup", in: app).isEnabled, "Skip Setup stayed disabled")
    }
    #endif

    /// Waits for the profile's height field, in cm, to show `height`.
    @MainActor
    private func expectHeight(_ height: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = element("profile.heightCentimetres", in: app, file: file, line: line)
        XCTAssertTrue(
            field.wait(for: \.stringValue, toEqual: height, timeout: 10),
            "Height shows \(field.stringValue ?? "nothing"), not \(height)", file: file, line: line)
    }

    /// A tip's title, which is how a tip is found: it has no button of its
    /// own, only the system's close button. Found by label among all
    /// elements: a static-text query doesn't find a Mac tip's title.
    @MainActor
    private func tipTitle(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
    }

    /// Presses the showing tip's close button.
    @MainActor
    private func closeTip(in app: XCUIApplication) {
        let close = app.popovers.buttons.firstMatch
        XCTAssertTrue(close.waitToExist(timeout: 10), "The tip has no close button")
        press(close)
    }

    /// The page's "Step N of M" (the navigation subtitle on iOS, read from
    /// the bar titled `title`, so a page still leaving can't answer; the
    /// button bar's caption on the Mac). With `after`, waits for the step
    /// after it; with `oneOf`, for one of those texts. During the push the
    /// new bar can still show the old page's step, so the wait names the
    /// text it expects.
    @MainActor
    private func step(
        _ title: String, in app: XCUIApplication, after previous: (number: Int, total: Int)? = nil,
        oneOf accepted: [String] = [], file: StaticString = #filePath, line: UInt = #line
    ) -> (number: Int, total: Int) {
        let prefix = previous.map { "Step \($0.number + 1) of " } ?? "Step "
        #if os(macOS)
        let progress = element("welcome-progress", in: app, file: file, line: line)
        XCTAssertTrue(progress.wait(for: \.[showing: prefix], toEqual: true, timeout: 10), "No \"\(prefix)…\": \(progress.value as? String ?? progress.label)", file: file, line: line)
        let text = (progress.value as? String).flatMap { $0.isEmpty ? nil : $0 } ?? progress.label
        #else
        let predicate = accepted.isEmpty
            ? NSPredicate(format: "label BEGINSWITH %@", prefix)
            : NSPredicate(format: "label IN %@", accepted)
        let progress = app.navigationBars[title].staticTexts.matching(predicate).firstMatch
        XCTAssertTrue(progress.waitToExist(timeout: 10), "No \"\(prefix)…\" on the page", file: file, line: line)
        let text = progress.label
        #endif
        let numbers = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        XCTAssertEqual(numbers.count, 2, "Unexpected step text: \(text)", file: file, line: line)
        return (numbers.first ?? 0, numbers.last ?? 0)
    }

    /// A button of the question Skip asks, by identifier, else by its title
    /// among the buttons that aren't the welcome's own (its last button can
    /// read Skip too).
    @MainActor
    private func skipQuestionButton(_ identifier: String, title: String, in app: XCUIApplication) -> XCUIElement {
        let byIdentifier = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        if byIdentifier.waitToExist(timeout: 5) { return byIdentifier }
        return app.buttons.matching(NSPredicate(
            format: "label == %@ AND NOT (identifier IN %@)", title, ["welcome-done", "welcome-skip-setup"]
        )).firstMatch
    }

    /// A line of the question Skip asks. iOS exposes a static text's string
    /// as its label, macOS as its value.
    @MainActor
    private func skipQuestionText(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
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
    /// these launches don't expect; handle it if it ever is.
    @MainActor
    private func skipAppleHealthIfShown(in app: XCUIApplication) {
        #if os(iOS)
        let notNow = app.descendants(matching: .any).matching(identifier: "welcome-not-now").firstMatch
        let units = app.descendants(matching: .any).matching(identifier: "units-energy").firstMatch
        if !units.waitToExist(timeout: 2), notNow.waitToExist(timeout: 10) {
            // The page slides in: a press mid-push lands where Not Now was.
            waitUntilSettled(notNow)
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
