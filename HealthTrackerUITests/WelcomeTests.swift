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
        openSettings(app)
        #if os(iOS)
        // Units is below the fold of Settings' lazy list.
        scroll(
            to: app.descendants(matching: .any).matching(identifier: "units-energy").firstMatch,
            in: element("settings-form", in: app)
        )
        #endif
        let energy = element("units-energy", in: app)
        XCTAssertTrue(
            "\(energy.label) \(energy.value ?? "")".contains("Kilojoules"),
            "Settings doesn't show Kilojoules: \(energy.label) \(energy.value ?? "")"
        )
        #if os(macOS)
        // Settings > About's disclaimer and button (testSettingsShowsWelcomeAgain
        // presses the button on iOS and the Help command on the Mac).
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
        openSettings(app)
        let disclaimer = app.descendants(matching: .any).matching(identifier: "settings-disclaimer").firstMatch
        // About is the last section, below the fold of the lazy list; the
        // disclaimer is its footer.
        scroll(to: disclaimer, in: element("settings-form", in: app))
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
        _ = element("add-meal", in: app)
        XCTAssertFalse(
            app.buttons["Turn Off Tips"].firstMatch.waitToExist(timeout: 5),
            "Log still shows a tip after Turn Off Tips"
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

    // MARK: Helpers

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

    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(",", modifierFlags: .command)
        // macOS remembers the last Settings tab across launches.
        let general = app.toolbars.buttons["General"].firstMatch
        if general.waitToExist(timeout: 30) { general.click() }
        #else
        press("open-settings", in: app)
        #endif
    }
}
