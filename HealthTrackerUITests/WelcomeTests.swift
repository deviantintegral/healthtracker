import XCTest

/// The welcome and the screen tips (plan 62). Every other test launches with
/// `-ui-testing`, which skips both; these ask for them with
/// `-show-welcome YES` and `-show-tips YES`. The Apple Health page never
/// appears here: the simulator has no Health, and the Mac has none.
final class WelcomeTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Get Started through Units (Kilojoules) and Weight Goal to Done, which
    /// closes the welcome and leaves Today in kJ.
    @MainActor
    func testWelcomeFlow() {
        let app = launchApp(arguments: ["-show-welcome", "YES"])

        _ = element("welcome-disclaimer", in: app)
        press("welcome-get-started", in: app)

        skipAppleHealthIfShown(in: app)
        chooseKilojoules(in: app)
        press("welcome-continue", in: app)

        let done = element("welcome-done", in: app)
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

    /// Every welcome page and Today's tip, in light and dark.
    @MainActor
    func testEvidenceWelcomeAndTips() {
        let app = launchApp(arguments: ["-show-welcome", "YES", "-show-tips", "YES"])

        _ = element("welcome-disclaimer", in: app)
        shoot("Welcome 1 intro", in: app)

        press("welcome-get-started", in: app)
        skipAppleHealthIfShown(in: app)
        _ = element("units-energy", in: app)
        shoot("Welcome 2 units", in: app)

        press("welcome-continue", in: app)
        _ = element("welcome-done", in: app)
        shoot("Welcome 3 weight goal", in: app)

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

    // MARK: Helpers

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
