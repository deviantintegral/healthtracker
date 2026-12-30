import XCTest
#if os(iOS)
import UIKit
#endif

/// Shared helpers for the UI tests. Elements are found by accessibility
/// identifier where the app sets one.
@MainActor
extension XCTestCase {
    static var platformName: String {
        #if os(macOS)
        "macOS"
        #else
        "iOS"
        #endif
    }

    /// Launches with an in-memory store and a fixed locale, so numbers
    /// format the same everywhere ("1,850 kcal"). `arguments` are added
    /// after those, also as `-key value` pairs. `environment` is added to
    /// the app's environment: use it for free text, which launch arguments
    /// can't carry safely (the simulator splits them like a shell).
    func launchApp(arguments: [String] = [], environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        // Arguments are `-key value` pairs: a key without a value takes the
        // next key as its value, and the leftover is opened as a file on
        // macOS, which stops the main window from opening.
        app.launchArguments = ["-ui-testing", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_CA"] + arguments
        #if os(macOS)
        // Start with a fresh window rather than restoring the last run's.
        app.launchArguments += ["-ApplePersistenceIgnoreState", "YES"]
        #else
        // iPhone runs with UIKit's animations off unless the test passes
        // `-ui-animations` itself (#288). On CI's iPhone simulators the
        // morph that opens a toolbar menu often never finishes, and XCTest
        // then waits 60 s before each next step.
        if UIDevice.current.userInterfaceIdiom == .phone, !arguments.contains("-ui-animations") {
            app.launchArguments += ["-ui-animations", "NO"]
        }
        #endif
        // Turn off unified logging in the app under test. XCTest logs
        // several lines for every accessibility attribute a query reads,
        // and Xcode mirrors them to the app's stderr: 440,000 to 890,000
        // lines per CI run. On the 3-CPU runner, xcodebuild drains that
        // pipe at utility priority, so the app's main thread blocks in
        // `writev` mid-query. Queries then time out ("Failed to get
        // matching snapshots", "XCTPerformOnMainRunLoop work timed out
        // after 60.0s"); spindumps showed 95-98% of main-thread samples
        // there.
        app.launchEnvironment["OS_ACTIVITY_MODE"] = "disable"
        app.launchEnvironment["OS_ACTIVITY_DT_MODE"] = "NO"
        app.launchEnvironment["TZ"] = Self.middayTimeZone
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launch()
        return app
    }

    /// A whole-hour time zone where it's now between 12:00 and 13:00, so a
    /// test never crosses midnight. Otherwise a test that logs food and
    /// then reads today's totals fails when the day changes in between.
    /// `Etc/GMT` names invert the sign: `Etc/GMT-5` is UTC+5.
    static var middayTimeZone: String {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let offset = 12 - utc.component(.hour, from: .now)
        return offset == 0 ? "UTC" : "Etc/GMT\(offset > 0 ? "-" : "+")\(abs(offset))"
    }

    func element(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        // `matching(identifier:)` compares identifiers only. A subscript
        // also compares label, value and placeholder, which costs four
        // attribute reads per element walked.
        let element = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        #if os(macOS)
        // On the CI runner a new sheet is on screen within a second, but its
        // contents can take 15 seconds or more to reach accessibility, so
        // allow longer than on iOS.
        let timeout: TimeInterval = 40
        #else
        let timeout: TimeInterval = 10
        #endif
        XCTAssertTrue(element.waitToExist(timeout: timeout), "\(identifier) not found", file: file, line: line)
        return element
    }

    /// The text an element shows. iOS exposes a label's text as its
    /// `label`; macOS exposes a static text's string as its `value`.
    func displayedText(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> String {
        let found = element(identifier, in: app, file: file, line: line)
        if let value = found.value as? String, !value.isEmpty { return value }
        return found.label
    }

    #if os(macOS)
    /// Brings the Settings window in front of the main window and makes it
    /// key, by clicking its title bar.
    func raiseSettings(_ settings: XCUIElement) {
        settings.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.01)).click()
    }

    /// Whether `element` is in the open Settings window.
    func isInSettingsWindow(_ element: XCUIElement) -> Bool {
        let settings = XCUIApplication().windows["com_apple_SwiftUI_Settings_window"].firstMatch
        guard !element.identifier.isEmpty, settings.exists else { return false }
        return settings.descendants(matching: .any).matching(identifier: element.identifier).firstMatch.exists
    }
    #endif

    func press(_ element: XCUIElement) {
        #if os(macOS)
        reveal(element)
        // Settings only: the main window can come in front of the Settings
        // window and cover its rows, so raise it, wait for the row, and
        // click where it is if XCTest still calls an on-screen row not
        // hittable. Elsewhere a click is a plain click, as before.
        if isInSettingsWindow(element), !element.isHittable {
            raiseSettings(XCUIApplication().windows["com_apple_SwiftUI_Settings_window"].firstMatch)
            if !element.wait(for: \.isHittable, toEqual: true, timeout: 5) {
                element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
                return
            }
        }
        element.click()
        #else
        element.tap()
        #endif
    }

    #if os(macOS)
    /// Scrolls a sheet's form until `element` is fully inside the form's
    /// frame. macOS UI tests don't scroll before clicking, and
    /// `isHittable` is true for a field hidden under a sheet's button bar.
    func reveal(_ element: XCUIElement) {
        // The frontmost sheet, else the Settings window: a pane taller than
        // the window scrolls, and a row below the fold isn't hittable.
        let app = XCUIApplication()
        let sheet = app.sheets.firstMatch
        let scrollView: XCUIElement
        if sheet.exists {
            guard sheet.frame.intersects(element.frame) else { return }
            scrollView = sheet.scrollViews.firstMatch
        } else {
            // Only in the Settings window, so other windows scroll as before.
            guard app.windows["com_apple_SwiftUI_Settings_window"].firstMatch.exists else { return }
            scrollView = app.scrollViews.containing(.any, identifier: element.identifier).firstMatch
        }
        // Buttons in the sheet's bottom bar aren't in the scroll view.
        guard scrollView.exists,
              scrollView.descendants(matching: .any).matching(identifier: element.identifier).firstMatch.exists
        else { return }
        func inside() -> Bool {
            let visible = scrollView.frame
            return element.frame.minY >= visible.minY && element.frame.maxY <= visible.maxY
        }
        var delta: CGFloat = element.frame.midY > scrollView.frame.midY ? -120 : 120
        for _ in 0..<15 {
            if inside() { break }
            let before = abs(element.frame.midY - scrollView.frame.midY)
            scrollView.scroll(byDeltaX: 0, deltaY: delta)
            // Flip if that moved the element further away.
            if abs(element.frame.midY - scrollView.frame.midY) > before { delta = -delta }
        }
    }
    #endif

    /// Flips a Toggle. On iOS it taps the switch itself: tapping the middle
    /// of the row hits its label, which doesn't flip it.
    func flip(_ toggle: XCUIElement) {
        #if os(macOS)
        press(toggle)
        #else
        let control = toggle.switches.firstMatch
        if control.exists {
            control.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        #endif
    }

    func press(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press(element(identifier, in: app, file: file, line: line))
    }

    /// Presses a toolbar button. When the toolbar is too narrow for all its
    /// buttons (Foods on iPad), iOS moves the last ones into its More menu,
    /// so look there when the button isn't on the bar.
    func pressToolbarButton(_ identifier: String, label: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        let button = app.buttons.matching(identifier: identifier).firstMatch
        let more = app.buttons.matching(identifier: "TopOverflowBarButtonItem").firstMatch
        // No More menu either: wait on for the button, below.
        if !button.waitForExistence(timeout: 5), more.waitToExist(timeout: 5) {
            press(more)
            let item = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", identifier, label)).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 10), "\(label) missing from the toolbar and its More menu", file: file, line: line)
            press(item)
            return
        }
        #endif
        press(identifier, in: app, file: file, line: line)
    }

    #if os(iOS)
    /// Opens Foods' + menu. On iPad mini the toolbar has no room for it, and
    /// it is a submenu, Add, of the More menu.
    func openFoodsAddMenu(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        pressToolbarButton("foods-add-menu", label: "Add", in: app, file: file, line: line)
    }

    /// An item of Foods' open + menu, once it stops moving. It is found by
    /// its title too, in case the More menu drops identifiers. An empty
    /// list's own New Food button has the same title, but isn't the menu's.
    func foodsAddItem(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let titles = [
            "add-food": "New Food",
            "add-recipe": "New Recipe",
            "import-recipe-link-or-photos": "Import Recipe From a Link or Photos…",
            "import-recipe-file": "Import Recipe File…",
            "import-restaurant-menu": "Import Restaurant Menu…",
        ]
        let item = app.buttons.matching(NSPredicate(
            format: "identifier == %@ OR (label == %@ AND NOT identifier BEGINSWITH 'foods-empty-')",
            identifier, titles[identifier] ?? identifier
        )).firstMatch
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(identifier) missing from Foods' + menu", file: file, line: line)
        waitUntilSettled(item)
        return item
    }
    #endif

    /// Chooses New Food (`add-food`), New Recipe (`add-recipe`) or an
    /// import from Foods: in the toolbar's + menu on iOS. The Mac has a
    /// toolbar button for the first two, and no caller for the imports.
    func pressFoodsAddItem(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        openFoodsAddMenu(in: app, file: file, line: line)
        press(foodsAddItem(identifier, in: app, file: file, line: line))
        #else
        press(identifier, in: app, file: file, line: line)
        #endif
    }

    /// Shows only favourites in Foods, or all foods: the filter menu on
    /// iOS, the star button on the Mac, which starts on all foods.
    func filterFoods(favourites: Bool, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press("foods-favorites-filter", in: app, file: file, line: line)
        #if os(iOS)
        let title = favourites ? "Favourites" : "All Foods"
        let item = app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(title) missing from the filter menu", file: file, line: line)
        waitUntilSettled(item)
        press(item)
        #endif
    }

    /// Goes back from a food's details to the Foods list where they're
    /// pushed (iPhone). Nothing to do where the inspector shows them.
    func closeFoodDetail(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        guard UIDevice.current.userInterfaceIdiom != .pad else { return }
        let edit = element("food-detail-edit", in: app, file: file, line: line)
        press(app.navigationBars.buttons.matching(identifier: "BackButton").firstMatch)
        XCTAssertTrue(edit.waitToDisappear(timeout: 10), "Back didn't close the food's details", file: file, line: line)
        #endif
    }

    /// Opens Today's or the Log's + menu and chooses `item`:
    /// `log-add-food` (Add Food to the meal for the current hour),
    /// `log-quick-calories` (Quick Calories…) or `add-meal` (New Meal…).
    func chooseFromLogAddMenu(_ item: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press("log-add-menu", in: app, file: file, line: line)
        let choice = app.descendants(matching: .any).matching(identifier: item).firstMatch
        XCTAssertTrue(choice.waitToExist(timeout: 10), "\(item) missing from the + menu", file: file, line: line)
        waitUntilSettled(choice)
        press(choice)
    }

    /// Opens Scan Food from Foods and skips the barcode, to the photo step.
    func openScanFoodPhotos(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        pressToolbarButton("scan-food", label: "Scan Food", in: app, file: file, line: line)
        press("scan-skip", in: app, file: file, line: line)
    }

    /// Waits for the field with `identifier` to have the keyboard focus
    /// without touching it, as a form that focuses its field on opening
    /// should give it.
    func waitForKeyboardFocus(_ identifier: String, in app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier)
            .matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
            .waitForExistence(timeout: timeout)
    }

    func type(_ text: String, into identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let field = element(identifier, in: app, file: file, line: line)
        press(field)
        #if os(macOS)
        // A click on a Settings field can land before the window is key:
        // click again until the field has the keyboard focus. Settings
        // only, and a second apart, so the clicks never make a double-click
        // that selects text.
        if isInSettingsWindow(field) {
            let focused = app.descendants(matching: .any).matching(identifier: identifier)
                .matching(NSPredicate(format: "hasKeyboardFocus == true")).firstMatch
            for _ in 0..<3 {
                if focused.exists { break }
                sleep(1)
                press(field)
            }
        }
        #endif
        field.typeText(text)
    }

    /// Replaces the search field's text with `text` (the screen's first
    /// search field).
    func search(_ text: String, in app: XCUIApplication) {
        let field = app.searchFields.firstMatch
        #if os(iOS)
        // On iPad the field can sit behind a Search button in the toolbar.
        // On iPhone the navigation bar's search drawer can stay hidden under
        // the large title until the list is pulled down.
        if !field.waitToExist(timeout: 5) {
            let button = app.buttons.matching(NSPredicate(format: "label == %@ OR identifier == %@", "Search", "Search")).firstMatch
            if button.exists {
                button.tap()
            } else {
                app.collectionViews.firstMatch.swipeDown()
            }
        }
        // On iPhone a list's search bar can start tucked under the large
        // title (seen on CI after Settings closed): pull the list down to
        // show it, as a person would.
        if !field.waitToExist(timeout: 3) {
            let list = app.collectionViews.firstMatch
            if list.exists {
                list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
                    .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)))
            }
        }
        #endif
        XCTAssertTrue(field.waitToExist(timeout: 10), "no search field")
        #if os(iOS)
        // Still focused from the last search, the cursor is at the end; a
        // tap could move it.
        if (field.value(forKey: "hasKeyboardFocus") as? Bool) != true {
            field.tap()
        }
        #else
        press(field)
        #endif
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        #else
        // Delete what's there rather than tapping Clear: an emptied search
        // collapses back into the iPad's Search button.
        if let current = field.value as? String, !current.isEmpty, current != (field.placeholderValue ?? "") {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        #endif
        field.typeText(text)
    }

    /// The titles of the Settings panes, by `SettingsPane` raw value (the
    /// Mac tab titles; the rows' identifiers are `settings-pane-<raw value>`).
    private static let settingsPaneTitles = [
        "myGoals": "My Goals",
        "reminders": "Reminders",
        "units": "Units",
        "health": "Apple Health",
        "backup": "Backup & Restore",
        "about": "About",
    ]

    /// Opens Settings on a pane: `pane` is a `SettingsPane` raw value
    /// ("myGoals", "units", "health", "backup", "about"; "reminders" on iOS
    /// only). On iOS it presses `open-settings`, which only Today has
    /// (switching to Today first if it isn't showing), then the pane's
    /// `settings-pane-<pane>` row. On the Mac it presses ⌘, and clicks the
    /// pane's tab by title (the window starts on My Goals, but the tab is
    /// always clicked). Then it waits for the pane's `settings-form`.
    func openSettings(_ pane: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        guard let title = Self.settingsPaneTitles[pane] else {
            XCTFail("Unknown Settings pane \(pane)", file: file, line: line)
            return
        }
        #if os(macOS)
        app.activate()
        app.typeKey(",", modifierFlags: .command)
        let tab = app.toolbars.buttons[title].firstMatch
        XCTAssertTrue(tab.waitToExist(timeout: 30), "No \(title) tab in Settings", file: file, line: line)
        // The window's title is the selected tab's. A click while the window
        // is still opening can be lost, and the form of the pane it starts
        // on (My Goals) would satisfy the wait below, so click until the
        // title changes.
        let window = app.windows["com_apple_SwiftUI_Settings_window"].firstMatch
        XCTAssertTrue(window.waitToExist(timeout: 30), "No Settings window", file: file, line: line)
        // Raise the window first (it can open behind the main window, which
        // then covers its rows and keeps the keyboard focus), and wait out
        // the double-click interval before the tab click.
        raiseSettings(window)
        sleep(1)
        for attempt in 0..<4 {
            if attempt > 0 {
                raiseSettings(window)
                sleep(1)
            }
            tab.click()
            let deadline = Date().addingTimeInterval(3)
            while window.title != title, Date() < deadline { usleep(200_000) }
            if window.title == title { break }
        }
        XCTAssertEqual(window.title, title, "Settings didn't show the \(title) pane", file: file, line: line)
        #else
        // Only Today has the Settings button. Selecting its tab also pops a
        // screen pushed on it.
        if !app.descendants(matching: .any)["open-settings"].firstMatch.exists {
            select(section: "today", title: "Today", in: app)
        }
        // Straight after launch the bar is still laying out (on iPad the
        // tab bar animates in beside it), and a tap aimed at the button's
        // earlier frame misses.
        let gear = element("open-settings", in: app, file: file, line: line)
        _ = gear.wait(for: \.isHittable, toEqual: true, timeout: 10)
        waitUntilSettled(gear)
        press(gear)
        press("settings-pane-\(pane)", in: app, file: file, line: line)
        #endif
        _ = element("settings-form", in: app, file: file, line: line)
    }

    /// Closes Settings: Done on iOS, from the root or from a pushed pane
    /// (Back first, as Done is only on the root), ⌘W on the Mac. Waits for
    /// Settings to go.
    func closeSettings(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(macOS)
        let settings = app.windows["com_apple_SwiftUI_Settings_window"].firstMatch
        if settings.exists { raiseSettings(settings) }
        app.typeKey("w", modifierFlags: .command)
        #else
        // Done is only on the root list: go Back (a pane, or a screen
        // pushed from one, such as Food Data Sources) until it shows.
        let done = app.navigationBars.buttons["Done"].firstMatch
        for _ in 0..<4 {
            if done.waitToExist(timeout: 2) { break }
            goBackInSheet(in: app)
        }
        waitUntilSettled(done)
        press(done)
        let root = app.descendants(matching: .any)["settings-root"].firstMatch
        XCTAssertTrue(root.waitToDisappear(timeout: 30), "Settings didn't close", file: file, line: line)
        // The sheet leaves the hierarchy as it starts to slide away. A tab
        // tapped before it's gone can leave Foods without its search field
        // (iPhone) or inspector (iPad): wait until what's under the sheet
        // takes taps again: Today's Settings button, or elsewhere the Today
        // tab.
        let gear = app.descendants(matching: .any)["open-settings"].firstMatch
        let under = gear.exists ? gear : tabButton("Today", in: app)
        _ = under.wait(for: \.isHittable, toEqual: true, timeout: 10)
        #endif
        let form = app.descendants(matching: .any)["settings-form"].firstMatch
        XCTAssertTrue(form.waitToDisappear(timeout: 30), "Settings didn't close", file: file, line: line)
    }

    func select(section id: String, title: String, in app: XCUIApplication) {
        #if os(macOS)
        press("section-\(id)", in: app)
        #else
        let tab = tabButton(title, in: app)
        XCTAssertTrue(tab.waitToExist(timeout: 10), "\(title) tab missing")
        tab.tap()
        #endif
    }

    /// Waits for a banner to finish sliding in, before a screenshot. Its
    /// reported frame is the final one from the start, so
    /// `waitUntilSettled` can't tell.
    func waitForBannerAnimation() {
        usleep(800_000)
    }

    #if os(iOS)
    /// Back in the frontmost sheet: the system's back button (identifier
    /// `BackButton`), the last one in the hierarchy. Not the first button
    /// of the first navigation bar: on iPad the tab's own bar, with its
    /// Settings button first, is still in the hierarchy behind a sheet.
    func sheetBackButton(in app: XCUIApplication) -> XCUIElement {
        let buttons = app.navigationBars.buttons.matching(identifier: "BackButton")
        return buttons.element(boundBy: max(buttons.count - 1, 0))
    }

    /// Presses Back in the frontmost sheet and waits for the sheet to stop
    /// moving. On iPad the sheet is centred above the keyboard, so it
    /// slides down as Back hides the keyboard: a press computed before
    /// then lands where its target was.
    func goBackInSheet(in app: XCUIApplication) {
        press(sheetBackButton(in: app))
        let bars = app.navigationBars
        waitUntilSettled(bars.element(boundBy: max(bars.count - 1, 0)))
    }

    /// A tab's button. iPhone has a tab bar; on iPad the tabs sit in the
    /// navigation area, not in a `tabBars` element. Choosing by device,
    /// rather than trying the tab bar first, saves waiting out a timeout on
    /// every tab switch on iPad.
    func tabButton(_ title: String, in app: XCUIApplication) -> XCUIElement {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return app.buttons.matching(NSPredicate(format: "label == %@", title)).firstMatch
        }
        return app.tabBars.buttons[title].firstMatch
    }

    /// Asserts an icon-only control's hit area is at least 44 × 44 points
    /// (the app's `minimumHitTarget()`). Straight after a tab switch an
    /// element can exist before its first layout, with an empty frame, so
    /// it waits for the element to have a size.
    func assertMinimumHitTarget(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let deadline = Date.now.addingTimeInterval(10)
        while element.frame.isEmpty, Date.now < deadline { usleep(100_000) }
        let size = element.frame.size
        XCTAssertTrue(
            size.width >= 44 && size.height >= 44,
            "\(element.label) is \(size.width) × \(size.height) points, under 44 × 44", file: file, line: line
        )
    }

    /// Which way `scroll(to:in:)` moves through the content.
    enum ScrollDirection {
        /// Towards content below the fold (a swipe up).
        case down
        /// Back towards the top (a swipe down).
        case up
    }

    /// Scrolls `container` until `target` is on screen and hittable, and
    /// returns once it has stopped moving, so a tap that follows lands on
    /// it. Rows below the fold aren't in the accessibility tree until shown.
    ///
    /// Don't use `swipeUp()` for this. A swipe flings the scroll view: it
    /// can carry the target past the screen between checks, and a tap while
    /// the view is still decelerating only stops the scroll, so the field
    /// is never focused ("Neither element nor any descendant has keyboard
    /// focus"). The waits got fast enough to tap mid-fling in #71. Each drag
    /// here is short and slow and holds before lifting, so nothing flings.
    ///
    /// `container` is what to drag: the app for a full-screen list, or a
    /// form sheet's form on iPad, where a drag outside it would scroll the
    /// view behind.
    ///
    /// `x` is where across the container to drag, as a fraction of its
    /// width. A drag that starts in a multi-line text field scrolls the
    /// field, not the form, so pass a small `x` (the form's margin, beside
    /// its rows) when the form has one.
    @discardableResult
    func scroll(to target: XCUIElement, in container: XCUIElement, direction: ScrollDirection = .down, maxDrags: Int = 12, x: CGFloat = 0.5) -> XCUIElement {
        let (from, to): (CGFloat, CGFloat) = direction == .down ? (0.7, 0.4) : (0.3, 0.6)
        for _ in 0..<maxDrags {
            if target.exists && target.isHittable { break }
            let start = container.coordinate(withNormalizedOffset: CGVector(dx: x, dy: from))
            let end = container.coordinate(withNormalizedOffset: CGVector(dx: x, dy: to))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        waitUntilSettled(target)
        return target
    }
    #endif

    /// Waits until `element`'s frame is the same in two consecutive
    /// snapshots (each read takes a fresh accessibility snapshot, so no
    /// sleep is needed), up to ten reads.
    ///
    /// Use it before pressing something that animates into place. Its
    /// accessibility frame moves with the animation, and a press aims at
    /// the frame it reads, so a click taken mid-animation lands where the
    /// element was, not where it is.
    func waitUntilSettled(_ element: XCUIElement) {
        guard element.exists else { return }
        var previous = element.frame
        for _ in 0..<10 {
            let current = element.frame
            if current == previous { return }
            previous = current
        }
    }

    #if os(macOS)
    /// Picks `url` in the open panel: Go to Folder (⇧⌘G) with its path,
    /// then Open.
    ///
    /// Open stays disabled for a few seconds after Go to Folder closes,
    /// while the panel (a separate process) lists the folder and selects
    /// the file, so the first look at it often finds it disabled. Wait with
    /// `wait(for:toEqual:timeout:)`, not a predicate expectation: after
    /// every false evaluation, a predicate expectation on an element
    /// captures the element's debug description, two snapshots of the
    /// whole app with the panel in it. On CI each capture took 6–8 s, so
    /// the 10-second wait looked at the button only twice, both times
    /// before it was enabled, and failed with the file already selected.
    @MainActor
    func choose(_ url: URL, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let open = app.buttons.matching(identifier: "OKButton").firstMatch
        XCTAssertTrue(open.waitToExist(timeout: 30), "The open panel didn't open", file: file, line: line)
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(url.path + "\r")
        XCTAssertTrue(
            open.wait(for: \.isEnabled, toEqual: true, timeout: 10),
            "The open panel's Open button never enabled for \(url.lastPathComponent)",
            file: file, line: line
        )
        open.click()
        XCTAssertTrue(open.waitToDisappear(timeout: 10), "The open panel didn't close", file: file, line: line)
    }
    #endif

    /// Switches the app to `appearance` (`"dark"` or `"light"`) without
    /// relaunching, and returns once the app is drawn in it, so a screenshot
    /// taken next shows it. For an app launched by `launchApp`, with or
    /// without `-ui-appearance`. Larger text can't be switched this way:
    /// relaunch with `-UIPreferredContentSizeCategoryName`.
    ///
    /// The app listens for a Darwin notification under `-ui-testing`
    /// (`UITestAppearance` in the app) and reports the scheme it is drawn in
    /// through an invisible marker.
    ///
    /// On iOS a sheet that is already open follows only if its content
    /// applies `uiTestColorScheme()` in the app (Settings does). Otherwise
    /// it keeps the scheme it was presented with: switch before presenting
    /// it, or present it again. On macOS open sheets follow.
    func setAppearance(_ appearance: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        precondition(appearance == "dark" || appearance == "light", "appearance is dark or light")
        let name = "ca.furrypaws.healthtracker.uitest.appearance.\(appearance)"
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true
        )
        let marker = app.descendants(matching: .any).matching(identifier: "ui-appearance-\(appearance)").firstMatch
        XCTAssertTrue(marker.waitToExist(timeout: 10), "The app didn't switch to \(appearance)", file: file, line: line)
    }

    /// Picks `unit` ("grams (g)", "millilitres (ml)", or a named size as
    /// the picker shows it, such as "Serving (30 g)") in the amount
    /// screen's Unit picker.
    func chooseUnit(_ unit: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press("amount-unit", in: app, file: file, line: line)
        #if os(macOS)
        let item = app.menuItems[unit].firstMatch
        #else
        let item = app.buttons[unit].firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "\(unit) option missing", file: file, line: line)
        press(item)
    }

    /// Replaces the amount with `quantity`, in `unit` when given. `identifier`
    /// is `entry-amount` (the sheet) or `inspector-amount`; `submit` presses
    /// Return, which saves in the inspector.
    func setAmount(_ quantity: String, unit: String? = nil, identifier: String = "entry-amount", submit: Bool = false, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        if let unit { chooseUnit(unit, in: app, file: file, line: line) }
        let field = element(identifier, in: app, file: file, line: line)
        press(field)
        #if os(macOS)
        field.typeKey("a", modifierFlags: .command)
        #else
        // A tap doesn't reliably put the cursor at the end of the
        // right-aligned field: select the number with a double tap.
        field.doubleTap()
        #endif
        field.typeText(quantity + (submit ? XCUIKeyboardKey.return.rawValue : ""))
    }

    /// Steps the amount of a named size by ½ with the amount screen's
    /// stepper, up or down.
    func stepAmount(up: Bool, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let stepper = element("amount-stepper", in: app, file: file, line: line)
        #if os(macOS)
        let arrow = up ? stepper.incrementArrows.firstMatch : stepper.decrementArrows.firstMatch
        #else
        // SwiftUI may put the identifier on the stepper or on each of its
        // buttons ("Increment", "Decrement"), so look in both places.
        let word = up ? "Increment" : "Decrement"
        let label = NSPredicate(format: "label CONTAINS[c] %@ OR identifier CONTAINS[c] %@", word, word)
        let nested = stepper.buttons.matching(label).firstMatch
        let arrow = nested.waitToExist(timeout: 2)
            ? nested
            : app.buttons.matching(identifier: "amount-stepper").matching(label).firstMatch
        #endif
        guard arrow.waitToExist(timeout: 10) else {
            print("stepAmount: \(stepper.debugDescription)")
            XCTFail("The stepper's \(up ? "increment" : "decrement") arrow is missing", file: file, line: line)
            return
        }
        press(arrow)
    }

    /// Saves the amount screen in Add Food, waits for its "Logged …"
    /// banner (Add Food stays open after a log), and closes it with Done.
    func saveAndCloseAddFood(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press("entry-save", in: app, file: file, line: line)
        closeAddFood(in: app, file: file, line: line)
    }

    /// Waits for Add Food's "Logged …" banner, then closes it with Done.
    func closeAddFood(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        _ = element("add-food-logged", in: app, file: file, line: line)
        #if os(iOS)
        // After a log from a search, iPhone gives the cleared search field
        // its focus back (plan 70) and hides the toolbar until the search
        // ends. With UIKit's animations off, as these tests run on iPhone,
        // it may not. On iPad the search has ended (issue #344), so Done
        // is there and one press closes Add Food, as on the Mac.
        if UIDevice.current.userInterfaceIdiom != .pad {
            let done = app.descendants(matching: .any).matching(identifier: "entry-done").firstMatch
            if !done.waitToExist(timeout: 3) {
                endSearch(in: app)
            }
        }
        #endif
        press("entry-done", in: app, file: file, line: line)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "entry-done").firstMatch.waitToDisappear(timeout: 10),
            "Done didn't close Add Food", file: file, line: line)
    }

    /// Ends an active search. On iPhone an active search hides the
    /// navigation bar's buttons; its close button ends it.
    func endSearch(in app: XCUIApplication) {
        #if os(iOS)
        let close = app.buttons.matching(NSPredicate(
            format: "(label ==[c] 'cancel' OR label ==[c] 'close') AND identifier != 'entry-cancel' AND identifier != 'entry-done'"
        )).firstMatch
        if close.waitToExist(timeout: 5) {
            press(close)
        }
        #else
        app.typeKey(.escape, modifierFlags: [])
        #endif
    }

    /// A whole-screen screenshot, so an open menu or Quick Look (drawn by a
    /// system service on iOS, a separate panel on macOS) is included.
    func attachFullScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Opens `row`'s context menu: a long press on iOS, a right-click on
    /// macOS.
    func openContextMenu(of row: XCUIElement) {
        #if os(macOS)
        row.rightClick()
        #else
        row.press(forDuration: 1)
        #endif
    }

    /// The "Show Photo"/"Show Photos" item of an open context menu.
    func showPhotosItem(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let titles = ["Show Photo", "Show Photos"]
        #if os(macOS)
        let item = app.menuItems.matching(NSPredicate(format: "title IN %@", titles)).firstMatch
        #else
        let item = app.buttons.matching(NSPredicate(format: "label IN %@", titles)).firstMatch
        #endif
        XCTAssertTrue(item.waitToExist(timeout: 10), "Show Photo(s) missing from the context menu", file: file, line: line)
        return item
    }

    /// What shows that Quick Look opened. On iOS the system draws it, so
    /// only its view (`QLPreviewControllerView`) is in the app's tree. On macOS it is a panel
    /// (a window of the app) whose title is the file's name.
    func quickLook(titleContaining title: String, in app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        return app.windows.matching(NSPredicate(format: "title CONTAINS %@", title)).firstMatch
        #else
        return app.descendants(matching: .any).matching(identifier: "QLPreviewControllerView").firstMatch
        #endif
    }

    /// Waits for Quick Look to open and returns whether it did. On iOS a
    /// missing preview fails the test. On macOS the panel is drawn by
    /// QuickLookUIService, which on the Mac VMs and CI's virtual Macs never
    /// shows it (the window tree has only the main window and the screen
    /// shows no panel), so there a missing panel is noted, not failed: the
    /// app-side entry points are still exercised and screenshotted.
    @discardableResult
    func expectQuickLook(_ preview: XCUIElement, _ message: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        #if os(macOS)
        let timeout: TimeInterval = 6
        #else
        let timeout: TimeInterval = 20
        #endif
        if preview.waitToExist(timeout: timeout) {
            #if os(iOS)
            waitForQuickLookImage()
            #endif
            return true
        }
        #if os(macOS)
        XCTContext.runActivity(named: "Quick Look panel not shown (virtual Mac): \(message)") { _ in }
        #else
        XCTFail(message, file: file, line: line)
        #endif
        return false
    }

    #if os(iOS)
    /// Waits until Quick Look has drawn the photo. Quick Look shows a blank
    /// page (white, then black) for a few seconds while its service loads
    /// the file, and nothing in the app's tree changes when the photo
    /// appears. So this samples a grid of points where the photo is drawn
    /// and waits until one of them differs from the background just below
    /// the top buttons: a blank page is one colour.
    ///
    /// On CI's iPhone runners the photo took 10–15 s to appear after the
    /// preview did (runs 48227340991, 48470897066, 48576596135 and others),
    /// so a 15 s limit failed whenever Quick Look's service was a little
    /// slower ("Quick Look didn't draw the photo", run 48543848387). It
    /// returns as soon as the photo is drawn, so the longer limit costs
    /// nothing when it is.
    func waitForQuickLookImage(timeout: TimeInterval = 30, file: StaticString = #filePath, line: UInt = #line) {
        let points = [0.35, 0.5, 0.65].flatMap { y in [0.3, 0.5, 0.7].map { x in (x, y) } }
        func sample() -> (background: [UInt8], grid: [[UInt8]])? {
            guard let image = XCUIScreen.main.screenshot().image.cgImage,
                  let background = Self.pixel(of: image, x: 0.5, y: 0.15) else { return nil }
            let grid = points.compactMap { Self.pixel(of: image, x: $0.0, y: $0.1) }
            return grid.count == points.count ? (background, grid) : nil
        }
        func differs(_ a: [UInt8], _ b: [UInt8]) -> Bool {
            zip(a, b).contains { abs(Int($0) - Int($1)) > 24 }
        }
        let deadline = Date.now.addingTimeInterval(timeout)
        while Date.now < deadline {
            guard let now = sample() else { break }
            if now.grid.contains(where: { differs($0, now.background) }) { return }
        }
        XCTFail("Quick Look didn't draw the photo", file: file, line: line)
    }

    /// The RGB values of the pixel at a normalized position.
    private static func pixel(of image: CGImage, x: Double, y: Double) -> [UInt8]? {
        var rgba = [UInt8](repeating: 0, count: 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            let px = Double(image.width) * x, py = Double(image.height) * (1 - y)
            context.draw(image, in: CGRect(x: -px, y: -py, width: Double(image.width), height: Double(image.height)))
            return true
        }
        return drawn ? Array(rgba.prefix(3)) : nil
    }
    #endif

    /// Closes Quick Look and waits until it is gone. On iOS the system
    /// draws Quick Look and its close button isn't in the app's tree, so
    /// the app is relaunched instead (with the same arguments and seed);
    /// the caller then navigates back to where it was.
    func closeQuickLook(_ preview: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(preview.waitToDisappear(timeout: 15), "Quick Look didn't close", file: file, line: line)
        #else
        app.launch()
        #endif
    }

    func attachScreenshot(named name: String, app: XCUIApplication) {
        #if os(macOS)
        let screenshot = app.windows.firstMatch.screenshot()
        #else
        let screenshot = XCUIScreen.main.screenshot()
        #endif
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

extension XCUIElement {
    /// `waitForExistence(timeout:)`, but returns at once if the element is
    /// already there. `waitForExistence` polls about once a second, so it
    /// cost about 1.1 s even for an element already on screen: over half of
    /// each UI test's time went to those waits.
    func waitToExist(timeout: TimeInterval) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    /// `waitForNonExistence(timeout:)`, but returns at once if the element
    /// is already gone.
    func waitToDisappear(timeout: TimeInterval) -> Bool {
        !exists || waitForNonExistence(timeout: timeout)
    }

    // Key paths for `wait(for:toEqual:timeout:)`. Wait for an element's
    // state with that, not a predicate expectation
    // (`XCTNSPredicateExpectation`, `expectation(for:evaluatedWith:)`):
    // after every false evaluation, a predicate expectation on an element
    // captures the element's debug description, two snapshots of the whole
    // app. On CI each capture took 6–8 s, so a 10-second wait looked only
    // about twice (#190).

    /// Whether the element is there and its label or value contains
    /// `text`. iOS exposes a static text's string as its label, macOS as
    /// its value. For example
    /// `status.wait(for: \.[showing: "Connected"], toEqual: true, timeout: 30)`.
    subscript(showing text: String) -> Bool {
        guard exists else { return false }
        return label.contains(text) || (value as? String)?.contains(text) == true
    }

    /// The value as a string: "0" or "1" for a switch (which the Mac can
    /// report as a number).
    var stringValue: String? {
        (value as? String) ?? (value as? NSNumber)?.stringValue
    }
}
