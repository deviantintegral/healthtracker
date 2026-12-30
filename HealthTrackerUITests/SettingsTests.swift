import XCTest

/// The Settings structure: its panes (rows on iPhone and iPad, tabs on the
/// Mac), About, Backup & Restore with its iCloud Sync section, and the Set a
/// Goal buttons that open My Goals. My Goals' own flows are in `WeightGoalTests`.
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
    /// The tabs, Today first: section identifier and title.
    private static let tabs = [
        ("today", "Today"), ("log", "Log"), ("foods", "Foods"), ("weight", "Weight"), ("trends", "Trends"),
    ]
    #endif

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Gate tests

    /// The Settings button is on Today only (iPhone and iPad). The panes
    /// are in order. About shows the version and opens Food Data Sources;
    /// Backup & Restore has iCloud Sync (off in this build, then a scripted
    /// problem whose details can be copied), the export and, in Debug, the
    /// Developer section.
    @MainActor
    func testPanesAboutAndBackup() {
        let app = launchApp(arguments: ["-ui-appearance", "light"])
        #if os(iOS)
        XCTContext.runActivity(named: "The Settings button is on Today only") { _ in
            settingsButtonIsOnTodayOnly(app)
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
        XCTContext.runActivity(named: "iCloud Sync is off, then shows a problem") { _ in
            iCloudSyncShowsAProblem(app)
        }
        _ = element("data-export-backup", in: app)
        let developer = app.descendants(matching: .any).matching(identifier: "developer-fill-sample-data").firstMatch
        #if os(iOS)
        scroll(to: developer, in: element("settings-form", in: app))
        #endif
        XCTAssertTrue(developer.waitToExist(timeout: 30), "No Developer section in Backup & Restore")
        closeSettings(in: app)

        openSettings("about", in: app)
        _ = element("settings-version", in: app)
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
        let field = app.descendants(matching: .any).matching(identifier: "nutrientGoal.sodium").firstMatch
        scroll(to: field, in: element("settings-form", in: app), maxDrags: 16)
        assertKeyboardDoneClear(of: field, in: app, name: "My Goals Sodium Limit")
    }
    #endif

    // MARK: Evidence tests

    /// Every pane, light then dark: the Settings root (iPhone, iPad) or tab
    /// bar (Mac), then My Goals with nothing set (its top, then Protein and
    /// Sodium), Units, Apple Health,
    /// Backup & Restore, About and, on iPhone and iPad, Reminders. Then each
    /// iCloud Sync state in light, and some in dark.
    @MainActor
    func testEvidenceSettingsPanes() {
        let app = launchApp(arguments: ["-ui-appearance", "light"])
        select(section: "today", title: "Today", in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)

            #if os(iOS)
            // Tabs other than Today, without the Settings button.
            for (id, title) in [("log", "Log"), ("foods", "Foods")] {
                showTab(id, title, in: app)
                let gear = app.buttons.matching(identifier: "open-settings").firstMatch
                XCTAssertTrue(gear.waitToDisappear(timeout: 10), "A Settings button on \(title)")
                attachSettingsScreenshot(named: "\(title) toolbar, \(appearance)", app: app)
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
                if pane.id == "myGoals" {
                    #if os(iOS)
                    let sodium = app.descendants(matching: .any).matching(identifier: "nutrientGoal.sodium").firstMatch
                    scroll(to: sodium, in: element("settings-form", in: app), maxDrags: 16)
                    #else
                    reveal(element("nutrientGoal.sodium", in: app))
                    #endif
                    attachSettingsScreenshot(named: "My Goals Protein and Sodium, \(appearance)", app: app)
                }
                closeSettings(in: app)
            }
        }

        // The app is dark now, and Settings follows a switch while open.
        openSettings("backup", in: app)
        waitUntilSettled(element("settings-form", in: app))
        for appearance in ["dark", "light"] {
            setAppearance(appearance, in: app)
            for (script, text) in Self.iCloudSyncStates {
                // The rest differ only in their words.
                if appearance == "dark", !["completed", "syncing", "not-accepted"].contains(script) { continue }
                setICloudSync(script, showing: text, in: app)
                // The accessibility tree changes just before the screen does.
                sleep(1)
                attachSettingsScreenshot(named: "iCloud Sync \(script), \(appearance)", app: app)
            }
        }
    }

    #if os(iOS)
    /// My Goals with a goal, a recommendation and protein and sodium goals,
    /// and an iCloud Sync problem, at a large text size.
    @MainActor
    func testEvidenceMyGoalsLargerText() {
        let app = launchApp(arguments: [
            "-seed-weight-goal", "full", "-ui-appearance", "light", "-bodyWeightUnit", "kg",
            "-seed-today-protein-goal", "120", "-seed-today-sodium-limit", "2300",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        select(section: "today", title: "Today", in: app)
        openSettingsRoot(app)
        attachSettingsScreenshot(named: "Settings root at the largest text size", app: app)
        closeSettings(in: app)

        openSettings("myGoals", in: app)
        let form = element("settings-form", in: app)
        // Let the push finish, or the screenshot shows it halfway.
        waitUntilSettled(form)
        attachSettingsScreenshot(named: "My Goals at the largest text size", app: app)
        for identifier in [
            "weightGoal.result", "profile.birthDate", "profile.heightCentimetres",
            "nutrientGoal.protein", "nutrientGoal.clear.sodium", "nutrient-goal-history-row",
        ] {
            scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: form, maxDrags: 16)
            attachSettingsScreenshot(named: "My Goals \(identifier) at the largest text size", app: app)
        }
        closeSettings(in: app)

        openSettings("backup", in: app)
        setICloudSync("storage-full", showing: "Sync problem", in: app)
        sleep(1)
        attachSettingsScreenshot(named: "iCloud Sync problem at the largest text size", app: app)
        scroll(
            to: app.descendants(matching: .any).matching(identifier: "icloud-copy-details").firstMatch,
            in: element("settings-form", in: app)
        )
        attachSettingsScreenshot(named: "iCloud Sync Copy Details at the largest text size", app: app)
        for identifier in ["data-export-backup", "data-fresh-start"] {
            scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: element("settings-form", in: app))
            attachSettingsScreenshot(named: "Backup rows \(identifier) at the largest text size", app: app)
        }
    }
    #endif

    // MARK: Helpers

    /// The scripted states (`ICloudSyncMonitor.Script`) and text that only
    /// that state's Status has.
    private static let iCloudSyncStates = [
        ("completed", "Last sync completed"), ("syncing", "Syncing…"), ("first-sync", "Waiting for first sync"),
        ("waiting", "Waiting for iCloud"), ("offline", "Offline"), ("not-signed-in", "Not signed in to iCloud"),
        ("storage-full", "Sync problem. Your iCloud storage is full."), ("not-accepted", "Sync problem. iCloud didn’t accept"),
    ]

    /// Switches the scripted iCloud of the running app, and waits for Status
    /// to show `text`. Settings is open on Backup & Restore.
    @MainActor
    private func setICloudSync(_ script: String, showing text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let name = "ca.furrypaws.healthtracker.uitest.icloud-sync.\(script)"
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true
        )
        let status = app.descendants(matching: .any).matching(identifier: "icloud-status")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "Status, \(text)")).firstMatch
        XCTAssertTrue(status.waitToExist(timeout: 10), "iCloud Sync didn't show \(text)", file: file, line: line)
    }

    /// Off has no times and nothing to copy. A problem says what is wrong,
    /// Copy Details copies it, and it goes once sync works again.
    @MainActor
    private func iCloudSyncShowsAProblem(_ app: XCUIApplication) {
        let status = element("icloud-status", in: app)
        XCTAssertTrue(status.label.hasPrefix("Status, Off."), "iCloud Sync isn't off: \(status.label)")
        let upload = app.descendants(matching: .any).matching(identifier: "icloud-last-upload").firstMatch
        let copy = app.descendants(matching: .any).matching(identifier: "icloud-copy-details").firstMatch
        XCTAssertFalse(upload.exists, "Last Upload shows with sync off")
        XCTAssertFalse(copy.exists, "Copy Details shows with sync off")

        setICloudSync("not-accepted", showing: "Sync problem", in: app)
        XCTAssertTrue(upload.waitToExist(timeout: 10), "No Last Upload")
        press("icloud-copy-details", in: app)
        XCTAssertTrue(copy.wait(for: \.label, toEqual: "Details Copied", timeout: 10), "Copy Details didn't say it copied")
        #if os(macOS)
        // Reading it on iOS would ask for permission.
        let copied = NSPasteboard.general.string(forType: .string) ?? ""
        XCTAssertTrue(copied.contains("CKErrorDomain 10: Invalid bundle ID for container"), "Copied: \(copied)")
        #endif

        setICloudSync("completed", showing: "Last sync completed", in: app)
        XCTAssertTrue(copy.waitToDisappear(timeout: 10), "Copy Details stayed without a problem")
    }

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
    /// Selects a tab and waits for its own title, so a check for something
    /// missing doesn't pass on the tab before it.
    @MainActor
    private func showTab(_ id: String, _ title: String, in app: XCUIApplication) {
        select(section: id, title: title, in: app)
        XCTAssertTrue(app.navigationBars[title].firstMatch.waitToExist(timeout: 10), "\(title) didn't appear")
    }

    /// Today has the Settings button, on the leading edge; no other tab
    /// does.
    @MainActor
    private func settingsButtonIsOnTodayOnly(_ app: XCUIApplication) {
        let gear = app.buttons.matching(identifier: "open-settings").firstMatch
        for (id, title) in Self.tabs.dropFirst() {
            showTab(id, title, in: app)
            XCTAssertTrue(gear.waitToDisappear(timeout: 10), "A Settings button on \(title)")
        }
        select(section: "today", title: "Today", in: app)
        XCTAssertTrue(gear.wait(for: \.isHittable, toEqual: true, timeout: 10), "No Settings button on Today")
        XCTAssertLessThan(gear.frame.minX, app.windows.firstMatch.frame.midX, "The Settings button isn't on the leading edge")
    }
    #endif

    /// Presses a Set a Goal button, scrolling to it.
    @MainActor
    private func pressSetGoal(_ identifier: String, in app: XCUIApplication) {
        #if os(iOS)
        scroll(to: app.descendants(matching: .any).matching(identifier: identifier).firstMatch, in: app)
        #else
        // With Settings already open, its window can cover the button: bring
        // the main window forward with a click on its sidebar's empty foot.
        let button = element(identifier, in: app)
        if settingsWindow(in: app).exists, !button.isHittable {
            let main = app.windows.matching(NSPredicate(format: "identifier != %@", "com_apple_SwiftUI_Settings_window")).firstMatch
            main.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.97)).click()
            _ = button.wait(for: \.isHittable, toEqual: true, timeout: 5)
        }
        // Trends' button is below the fold. XCTest scrolls to it as part of
        // the click, which could then land before the scroll had finished,
        // on the window's edge. Scroll first, and let it settle.
        let scrollView = app.scrollViews.containing(.any, identifier: identifier).firstMatch
        if scrollView.exists {
            for _ in 0..<12 {
                if scrollView.frame.contains(button.frame) { break }
                scrollView.scroll(byDeltaX: 0, deltaY: -120)
            }
            waitUntilSettled(button)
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
