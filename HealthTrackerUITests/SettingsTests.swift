import XCTest

/// The Settings structure: its panes (rows on iPhone and iPad, tabs on the
/// Mac), About, Backup & Restore, and the Set a Goal buttons that open My
/// Goals. My Goals' own flows are in `WeightGoalTests`.
///
/// The gate tests cover the flows. `testEvidence…` takes the screenshots
/// for the PR: each pane in light, then dark, switched in place.
final class SettingsTests: XCTestCase {
    /// The panes this platform shows, in order: raw value and title.
    private static let panes: [(id: String, title: String)] = {
        var panes = [("myGoals", "My Goals")]
        #if os(iOS)
        panes.append(("reminders", "Reminders"))
        #endif
        panes += [("units", "Units"), ("health", "Apple Health"), ("backup", "Backup & Restore"), ("about", "About")]
        return panes
    }()

    #if os(iOS)
    /// The tabs, in order: section identifier and title.
    private static let tabs = [
        ("today", "Today"), ("log", "Log"), ("foods", "Foods"), ("weight", "Weight"), ("trends", "Trends"),
    ]
    #endif

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Gate tests

    /// The Settings button is on every tab (iPhone and iPad). The panes
    /// are in order. About shows the version, that iCloud sync is
    /// off and opens Food Data Sources; Backup & Restore has the export
    /// and, in Debug, the Developer section.
    @MainActor
    func testPanesAboutAndBackup() {
        let app = launchApp(arguments: ["-ui-appearance", "light"])
        #if os(iOS)
        XCTContext.runActivity(named: "The Settings button is on every tab, in one place") { _ in
            settingsOpensFromEveryTab(app)
        }
        #endif
        select(section: "today", title: "Today", in: app)
        openSettingsRoot(app)

        #if os(iOS)
        let positions = Self.panes.map { element("settings-pane-\($0.id)", in: app).frame.minY }
        #else
        let positions = Self.panes.map { pane in
            let tab = app.toolbars.buttons[pane.title].firstMatch
            XCTAssertTrue(tab.waitToExist(timeout: 30), "No \(pane.title) tab")
            return tab.frame.minX
        }
        #endif
        XCTAssertEqual(positions, positions.sorted(), "The panes aren't in order: \(Self.panes.map(\.title))")
        XCTAssertEqual(Set(positions).count, positions.count, "Two panes share a position")
        closeSettings(in: app)

        openSettings("backup", in: app)
        _ = element("data-export-backup", in: app)
        let developer = app.descendants(matching: .any).matching(identifier: "developer-fill-sample-data").firstMatch
        #if os(iOS)
        scroll(to: developer, in: element("settings-form", in: app))
        #endif
        XCTAssertTrue(developer.waitToExist(timeout: 30), "No Developer section in Backup & Restore")
        closeSettings(in: app)

        openSettings("about", in: app)
        _ = element("settings-version", in: app)
        _ = element("settings-icloud-off", in: app)
        press("settings-food-data-sources", in: app)
        _ = element("food-data-source-cnf", in: app)
    }

    /// Today's Set a Goal and Trends' Set Goal open My Goals itself, with
    /// no pane chosen, on its first section, the Daily Goal. On the Mac
    /// also while Settings is open on Units.
    @MainActor
    func testSetAGoalOpensMyGoals() {
        // Sparse: a meal yesterday, so Trends has a Calories card, and no
        // Daily Goal, so both buttons show.
        let app = launchApp(arguments: ["-seed-weight-goal", "sparse", "-ui-appearance", "light", "-bodyWeightUnit", "kg"])
        select(section: "today", title: "Today", in: app)
        _ = element("today-row-goal", in: app)

        pressSetGoal("today-set-goal", in: app)
        _ = element("goal-value", in: app)
        closeSettings(in: app)

        select(section: "trends", title: "Trends", in: app)
        _ = element("trends-range", in: app)
        pressSetGoal("trends-set-goal", in: app)
        _ = element("goal-value", in: app)
        closeSettings(in: app)

        #if os(macOS)
        // Settings open on Units: Set a Goal switches it to My Goals.
        openSettings("units", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "goal-value").firstMatch.exists, "Units shows My Goals")
        pressSetGoal("trends-set-goal", in: app)
        _ = element("goal-value", in: app)
        XCTAssertEqual(settingsWindow(in: app).title, "My Goals")

        openSettings("units", in: app)
        select(section: "today", title: "Today", in: app)
        pressSetGoal("today-set-goal", in: app)
        _ = element("goal-value", in: app)
        XCTAssertEqual(settingsWindow(in: app).title, "My Goals")
        #endif
    }

    #if os(iOS)
    /// The number pad's Done button never covers the field being typed:
    /// the last number field in My Goals, low on the form, is clear of it
    /// once the keyboard has settled.
    @MainActor
    func testKeyboardDoneClearsTheLastField() {
        let app = launchApp(arguments: ["-seed-weight-goal", "full", "-ui-appearance", "light", "-bodyWeightUnit", "kg"])
        select(section: "today", title: "Today", in: app)
        openSettings("myGoals", in: app)
        let field = app.descendants(matching: .any).matching(identifier: "profile.heightCentimetres").firstMatch
        scroll(to: field, in: element("settings-form", in: app), maxDrags: 16)
        assertKeyboardDoneClear(of: field, in: app, name: "My Goals height")
    }
    #endif

    // MARK: Evidence tests

    /// Every pane, light then dark: the Settings root (iPhone, iPad) or tab
    /// bar (Mac), then My Goals with nothing set, Units, Apple Health,
    /// Backup & Restore, About and, on iPhone and iPad, Reminders.
    @MainActor
    func testEvidenceSettingsPanes() {
        let app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "today", title: "Today", in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)

            #if os(iOS)
            // The Settings button on tabs other than Today.
            for (id, title) in [("log", "Log"), ("foods", "Foods")] {
                select(section: id, title: title, in: app)
                _ = settingsButton(in: app).wait(for: \.isHittable, toEqual: true, timeout: 10)
                attachSettingsScreenshot(named: "Settings button on \(title), \(appearance)", app: app)
            }
            select(section: "today", title: "Today", in: app)
            #endif

            openSettingsRoot(app)
            attachSettingsScreenshot(named: "Settings root, \(appearance)", app: app)
            closeSettings(in: app)

            for pane in Self.panes {
                openSettings(pane.id, in: app)
                // Let the push finish: a Done tap during it finds no button.
                waitUntilSettled(element("settings-form", in: app))
                attachSettingsScreenshot(named: "\(pane.title), \(appearance)", app: app)
                closeSettings(in: app)
            }
        }
    }

    #if os(iOS)
    /// My Goals with a goal and a recommendation at a large text size.
    @MainActor
    func testEvidenceMyGoalsLargerText() {
        let app = launchApp(arguments: [
            "-seed-weight-goal", "full", "-ui-appearance", "light", "-bodyWeightUnit", "kg",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        select(section: "today", title: "Today", in: app)
        openSettingsRoot(app)
        attachSettingsScreenshot(named: "Settings root at the largest text size", app: app)
        closeSettings(in: app)

        openSettings("myGoals", in: app)
        attachSettingsScreenshot(named: "My Goals at the largest text size", app: app)
        let form = element("settings-form", in: app)
        for identifier in ["weightGoal.result", "profile.heightCentimetres"] {
            scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: form, maxDrags: 16)
            attachSettingsScreenshot(named: "My Goals \(identifier) at the largest text size", app: app)
        }
    }
    #endif

    // MARK: Helpers

    /// Opens Settings without choosing a pane: the root list on iPhone and
    /// iPad, the window (on My Goals) on the Mac.
    @MainActor
    private func openSettingsRoot(_ app: XCUIApplication) {
        #if os(macOS)
        app.activate()
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(settingsWindow(in: app).waitToExist(timeout: 30), "No Settings window")
        #else
        press("open-settings", in: app)
        _ = element("settings-root", in: app)
        #endif
    }

    #if os(iOS)
    /// On each tab the Settings button is there, at the same place on the
    /// leading edge, and opens Settings.
    @MainActor
    private func settingsOpensFromEveryTab(_ app: XCUIApplication) {
        var positions: [String: CGFloat] = [:]
        for (id, title) in Self.tabs {
            select(section: id, title: title, in: app)
            let gear = settingsButton(in: app)
            XCTAssertTrue(gear.wait(for: \.isHittable, toEqual: true, timeout: 10), "No Settings button on \(title)")
            waitUntilSettled(gear)
            positions[title] = gear.frame.minX
            press(gear)
            _ = element("settings-root", in: app)
            closeSettings(in: app)
        }
        let leading = positions.values.min() ?? 0
        for (title, position) in positions {
            XCTAssertEqual(position, leading, accuracy: 1, "The Settings button moves on \(title): \(positions)")
        }
        // The leading edge: left of the middle of the screen.
        XCTAssertLessThan(leading, app.windows.firstMatch.frame.midX, "The Settings button isn't on the leading edge")
    }

    /// The Settings button of the tab that is showing.
    @MainActor
    private func settingsButton(in app: XCUIApplication) -> XCUIElement {
        let button = app.buttons.matching(identifier: "open-settings").firstMatch
        XCTAssertTrue(button.waitToExist(timeout: 10), "No Settings button")
        return button
    }
    #endif

    /// Presses a Set a Goal button, scrolling to it on iOS.
    @MainActor
    private func pressSetGoal(_ identifier: String, in app: XCUIApplication) {
        #if os(iOS)
        scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: app)
        #else
        // With Settings already open, its window can cover the button: bring
        // the main window forward with a click on its sidebar's empty foot.
        let button = element(identifier, in: app)
        if !button.isHittable {
            let main = app.windows.matching(NSPredicate(format: "identifier != %@", "com_apple_SwiftUI_Settings_window")).firstMatch
            main.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.97)).click()
            _ = button.wait(for: \.isHittable, toEqual: true, timeout: 5)
        }
        #endif
        press(identifier, in: app)
    }

    #if os(macOS)
    @MainActor
    private func settingsWindow(in app: XCUIApplication) -> XCUIElement {
        app.windows["com_apple_SwiftUI_Settings_window"].firstMatch
    }
    #endif

    /// The whole screen on iOS, where Settings is a sheet, and Settings' own
    /// window on the Mac.
    @MainActor
    private func attachSettingsScreenshot(named name: String, app: XCUIApplication) {
        #if os(macOS)
        let attachment = XCTAttachment(screenshot: settingsWindow(in: app).screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
        #else
        attachScreenshot(named: name, app: app)
        #endif
    }
}

#if os(iOS)
extension XCTestCase {
    /// Focuses a number field and checks that the keyboard's Done button
    /// (`NumberField`'s, above the number pad) doesn't overlap or hide it once both
    /// have stopped moving, with a screenshot. Leaves the keyboard up.
    @MainActor
    func assertKeyboardDoneClear(of field: XCUIElement, in app: XCUIApplication, name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(field.waitToExist(timeout: 10), "\(name): no field", file: file, line: line)
        press(field)
        let done = app.buttons["keyboard-done"].firstMatch
        XCTAssertTrue(done.waitToExist(timeout: 10), "\(name): no keyboard Done button", file: file, line: line)
        waitUntilSettled(done)
        waitUntilSettled(field)
        attachScreenshot(named: "Keyboard Done and \(name)", app: app)
        // Above the bar, not just beside it: a field behind the keyboard
        // wouldn't intersect the button either.
        XCTAssertFalse(field.frame.intersects(done.frame), "\(name): the keyboard's Done (\(done.frame)) covers the field (\(field.frame))", file: file, line: line)
        XCTAssertLessThanOrEqual(field.frame.maxY, done.frame.minY, "\(name): the field (\(field.frame)) is below the keyboard's Done (\(done.frame))", file: file, line: line)
    }
}
#endif
