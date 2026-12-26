import XCTest
#if os(iOS)
import UIKit
#endif

/// Restaurant menu import with the stubbed pipeline (`-stub-label-scanner`):
/// any link reads the sample menu of Juniper Lane Grill (14 foods, with one
/// column to guess and one food to check), a `.pdf` link reads it as a PDF, a
/// `specials` link has the burger and one food the menu lacks, a `no-menu`
/// link has no nutrition, and `-open-menu sample` opens the sample
/// PDF at launch the way Finder or Files would. The `…uitest.open-menu`
/// notification then opens a file that isn't really a PDF.
/// `-seed-restaurant-menu YES` saves the menu, so the evidence tests don't
/// import first.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow is
/// shown with the gate test's numbered screenshots.
final class RestaurantMenuTests: XCTestCase {
    private let restaurant = "Juniper Lane Grill"
    private let burger = "Lane Smash Burger"
    private let chowder = "Charred Corn Chowder"
    /// The food only a `specials` link has, by the start of its key.
    private let special = "smoked trout potato cakes"
    private let renamed = "Juniper Lane Bistro"

    private static let stubArguments = ["-stub-label-scanner", "YES", "-ui-appearance", "light", "-ui-animations", "NO"]
    private static let seedArguments = stubArguments + ["-seed-restaurant-menu", "YES"]

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Gate

    /// One launch: the opened PDF's preview (and a column's role changed
    /// there), a link with no menu, a PDF link saved, a page of specials
    /// added to the same restaurant, a restaurant food logged, undone and
    /// logged again, logged once more from My Foods and undone, a PDF opened
    /// while a question is open, the Restaurants list, the menu replaced, and
    /// on the Mac a restaurant deleted in another window.
    @MainActor
    func testImportLogAndManageARestaurantMenu() {
        let app = launchApp(arguments: Self.stubArguments + ["-ui-test-backups", "YES", "-open-menu", "sample"])

        XCTContext.runActivity(named: "A PDF opened from outside shows its preview, where a column's role changes a food") { _ in
            checkOpenedPDF(in: app)
        }
        XCTContext.runActivity(named: "A link with no menu says so, and a PDF link saves the restaurant") { _ in
            saveFromPDFLink(in: app)
        }
        XCTContext.runActivity(named: "A page of specials matches the saved restaurant and is added to its menu") { _ in
            addFromPageLink(in: app)
        }
        XCTContext.runActivity(named: "A restaurant food is confirmed and logged, and one Undo takes back both") { _ in
            logRestaurantFood(in: app)
        }
        XCTContext.runActivity(named: "The same food goes straight to the amount, and its log is undone") { _ in
            logAgainAndUndo(in: app)
        }
        XCTContext.runActivity(named: "A PDF opened while a question is open waits for it to close") { _ in
            openPDFOverQuestion(in: app)
        }
        XCTContext.runActivity(named: "The restaurant has its saved foods and the added one") { _ in
            browseRestaurant(in: app)
        }
        XCTContext.runActivity(named: "A newer menu replaces the foods it doesn't have") { _ in
            replaceMenu(in: app)
        }
        XCTContext.runActivity(named: "The restaurant is renamed, deleted and brought back") { _ in
            renameAndDelete(in: app)
        }
        #if os(macOS)
        XCTContext.runActivity(named: "A restaurant deleted in another window leaves what's open here") { _ in
            deleteInAnotherWindow(in: app)
        }
        #endif
    }

    // MARK: Stages

    @MainActor
    private func checkOpenedPDF(in app: XCUIApplication) {
        // The launch opened the sample PDF: the preview, with nothing tapped.
        _ = element("restaurant-preview-save", in: app)
        XCTAssertEqual(element("restaurant-preview-name", in: app).value as? String, restaurant)
        capture("Restaurant 01 Preview of an opened PDF", in: app)

        // The calories column set to Not Used takes the energy off a food.
        XCTAssertTrue(previewRow("charred corn chowder", in: app)[showing: "310 kcal"], "Chowder has no energy")
        chooseRole("Not Used", ofColumn: "Calories", in: app)
        let changed = previewRow("charred corn chowder", in: app)
        XCTAssertTrue(
            changed.wait(for: \.[showing: "310 kcal"], toEqual: false, timeout: 10), "The energy stayed on the chowder")
        cancelImport(in: app)
    }

    @MainActor
    private func saveFromPDFLink(in app: XCUIApplication) {
        openImport(in: app)
        capture("Restaurant 02 Import", in: app)
        importLink("example.com/about/no-menu", in: app)
        XCTAssertTrue(
            displayedText("restaurant-import-error", in: app).contains("No nutrition table was found"),
            "No failure for a page without a menu")

        clearLink(in: app)
        importLink("example.com/nutrition.pdf", in: app)
        XCTAssertEqual(element("restaurant-preview-name", in: app).value as? String, restaurant)
        press("restaurant-preview-save", in: app)
        closed("restaurant-preview", in: app)
        _ = element("foods-restaurants", in: app)
        capture("Restaurant 03 Saved", in: app)
    }

    @MainActor
    private func addFromPageLink(in app: XCUIApplication) {
        openImport(in: app)
        // Two foods, one of them on the menu: its 14 become 15.
        importLink("example.com/specials", in: app)
        _ = element("restaurant-preview-already-saved", in: app)
        capture("Restaurant 04 Already saved", in: app)
        press("restaurant-preview-add", in: app)
        closed("restaurant-preview", in: app)
        #if os(iOS)
        _ = element("undo-banner", in: app)
        #endif
    }

    @MainActor
    private func logRestaurantFood(in app: XCUIApplication) {
        openAddFood(in: app)
        search("smash", in: app)
        let row = restaurantRow("lane smash burger", in: app)
        capture("Restaurant 05 Search", in: app)
        waitUntilSettled(row)
        press(row)
        _ = element("restaurant-confirm-use", in: app)
        capture("Restaurant 06 Confirm", in: app)
        press("restaurant-confirm-use", in: app)
        _ = element("entry-amount", in: app)
        capture("Restaurant 07 Amount", in: app)
        press("entry-save", in: app)

        // One Undo takes back the log and the copy in My Foods.
        undoLog(in: app)
        search("smash", in: app)
        let undone = restaurantRow("lane smash burger", in: app)
        XCTAssertFalse(exists("entry-food-\(burger)", in: app), "Undo left the burger in My Foods")
        capture("Restaurant 08 First use undone", in: app)

        waitUntilSettled(undone)
        press(undone)
        press("restaurant-confirm-use", in: app)
        press("entry-save", in: app)
        _ = element("add-food-logged", in: app)
        press("entry-done", in: app)
        closed("entry-done", in: app)
        // Two would mean that Undo left the first one in the Log.
        XCTAssertTrue(waitForCount(1, of: "entry-row-\(burger)", in: app), "The burger isn't in the meal once")
        capture("Restaurant 09 Logged", in: app)
    }

    @MainActor
    private func logAgainAndUndo(in app: XCUIApplication) {
        openAddFood(in: app)
        search("smash", in: app)
        // It's in My Foods now, so it isn't offered again as a restaurant
        // food, and there's nothing to confirm.
        press("entry-food-\(burger)", in: app)
        _ = element("entry-amount", in: app)
        XCTAssertFalse(exists("restaurant-confirm-use", in: app), "A copied food was confirmed again")
        XCTAssertFalse(exists("restaurant-foods-header", in: app), "A copied food is still a restaurant food")
        press("entry-save", in: app)
        undoLog(in: app, capturing: "Restaurant 10 Undo")
        press("entry-done", in: app)
        closed("entry-done", in: app)
        XCTAssertTrue(waitForCount(1, of: "entry-row-\(burger)", in: app), "Undo didn't remove the second burger")
    }

    /// The banner's Undo in Add Food.
    @MainActor
    private func undoLog(in app: XCUIApplication, capturing name: String? = nil) {
        // A tap while the banner slides in misses its Undo.
        _ = element("add-food-logged", in: app)
        waitForBannerAnimation()
        if let name { capture(name, in: app) }
        press("add-food-undo", in: app)
        closed("add-food-logged", in: app)
    }

    /// Opens a PDF from outside over Foods' question before it
    /// deletes a logged food. The file isn't really a PDF, which the import
    /// says once it opens.
    @MainActor
    private func openPDFOverQuestion(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        let row = element("food-row-\(burger)", in: app)
        #if os(macOS)
        row.rightClick()
        // The visible item: a plain query finds Edit > Delete first.
        hittable(app.menuItems.matching(NSPredicate(format: "title == %@", "Delete"))).click()
        #else
        row.swipeLeft()
        let delete = app.buttons["Delete"].firstMatch
        if delete.waitToExist(timeout: 3) { press(delete) }
        #endif
        let confirm = element("confirm-delete-food", in: app)
        waitUntilSettled(confirm)

        // The app opens it through the same handler as `onOpenURL`
        // (`OpenedFiles.uiTestMenuNotification`): `app.open(_:)` relaunches.
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName("ca.furrypaws.healthtracker.uitest.open-menu" as CFString), nil, nil, true)
        let link = app.descendants(matching: .any).matching(identifier: "restaurant-import-link").firstMatch
        XCTAssertFalse(link.waitToExist(timeout: 4), "The import opened over the question")
        XCTAssertTrue(confirm.exists, "The opened PDF closed the question")

        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        // The question has no Cancel where it's a popover: tap beside it.
        let inTopHalf = confirm.frame.midY < app.windows.firstMatch.frame.midY
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: inTopHalf ? 0.7 : 0.15)).tap()
        #endif
        XCTAssertTrue(confirm.waitToDisappear(timeout: 10), "The question didn't close")
        XCTAssertTrue(
            displayedText("restaurant-import-error", in: app).contains("isn’t a PDF"), "The import didn't say what's wrong with the file")
        XCTAssertTrue(displayedText("restaurant-import-file-name", in: app).contains("Juniper Lane Drinks.pdf"))
        capture("Restaurant 11 PDF opened after a question", in: app)
        cancelImport(in: app)
        _ = element("food-row-\(burger)", in: app)
    }

    @MainActor
    private func browseRestaurant(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        press("foods-restaurants", in: app)
        _ = element("saved-restaurant-\(restaurant)", in: app)
        #if os(macOS)
        // View > Show Restaurants opens the same list from any section.
        select(section: "log", title: "Log", in: app)
        app.typeKey("r", modifierFlags: [.command, .control])
        #endif
        let saved = element("saved-restaurant-\(restaurant)", in: app)
        XCTAssertTrue(
            saved.wait(for: \.[showing: "15 foods"], toEqual: true, timeout: 10),
            "Add to Menu didn't keep the 14 foods and add one")
        capture("Restaurant 12 Restaurants", in: app)
        open(saved)

        // Add a food from its menu to My Foods.
        let food = prefixed("saved-menu-food-charred corn chowder|", in: app)
        XCTAssertTrue(food.waitToExist(timeout: 10), "The chowder isn't on the menu")
        capture("Restaurant 13 Menu", in: app)
        open(food)
        press("restaurant-confirm-use", in: app)
        XCTAssertEqual(element("food-name", in: app).value as? String, chowder)
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #endif
        closed("food-name", in: app)

        let added = scrolled(to: "saved-menu-food-\(special)|", in: app)
        #if os(iOS)
        // iPhone's tab bar floats over the end of the list.
        let tabBar = app.tabBars.firstMatch
        if tabBar.exists, added.frame.maxY > tabBar.frame.minY {
            let list = app.collectionViews.firstMatch
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(
                forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
                withVelocity: .slow, thenHoldForDuration: 0.2)
            waitUntilSettled(added)
        }
        #else
        waitUntilSettled(added)
        #endif
        capture("Restaurant 14 Added food", in: app)
    }

    /// Import Newer Menu… from the open menu, answered with Replace Menu.
    @MainActor
    private func replaceMenu(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("o", modifierFlags: [.command, .control])
        #else
        press("restaurant-actions", in: app)
        press("restaurant-import-newer", in: app)
        #endif
        importLink("example.com/nutrition", in: app)
        press("restaurant-preview-replace", in: app)
        XCTAssertTrue(
            shows("Its 15 foods are replaced with the 14 in this import.", in: app), "Replace didn't ask with both counts")
        capture("Restaurant 15 Replace", in: app)
        press(app.buttons.matching(NSPredicate(
            format: "identifier == %@ OR label == %@", "restaurant-preview-replace-confirm", "Replace Menu")).firstMatch)
        closed("restaurant-preview", in: app)

        let added = prefixed("saved-menu-food-\(special)|", in: app)
        XCTAssertTrue(added.waitToDisappear(timeout: 10), "Replace kept a food the newer menu doesn't have")
        // The end of the list is still on screen, so the food isn't only
        // scrolled away.
        XCTAssertTrue(
            prefixed("saved-menu-food-oat and pear crumble|", in: app).waitToExist(timeout: 10), "Replace lost the menu's last food")
        #if os(iOS)
        _ = element("undo-banner", in: app)
        waitForBannerAnimation()
        #endif
        capture("Restaurant 16 Replaced", in: app)
        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(added.waitToExist(timeout: 10), "Undo didn't bring the replaced food back")
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(added.waitToDisappear(timeout: 10), "Redo didn't replace the menu again")
        #endif
    }

    @MainActor
    private func renameAndDelete(in app: XCUIApplication) {
        rename(to: renamed, in: app)
        XCTAssertTrue(titled(renamed, in: app), "The restaurant wasn't renamed")
        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(titled(restaurant, in: app), "Undo didn't restore the name")
        let name = restaurant
        #else
        // iPhone's only Undo for a rename is a shake, which XCUITest can't
        // make, so the new name stays.
        let name = renamed
        #endif

        delete(in: app)
        XCTAssertTrue(waitForCount(0, of: "saved-restaurant-\(name)", in: app), "The restaurant wasn't deleted")
        #if os(macOS)
        app.typeKey("z", modifierFlags: .command)
        #else
        _ = element("undo-banner", in: app)
        capture("Restaurant 17 Deleted", in: app)
        press("undo-banner-undo", in: app)
        #endif
        XCTAssertTrue(
            element("saved-restaurant-\(name)", in: app).wait(for: \.[showing: "14 foods"], toEqual: true, timeout: 10),
            "Undo didn't bring the menu back with its foods")

        #if os(macOS)
        // File > Import Restaurant Menu… works from a restaurant's menu, which
        // covers the list that opens the import.
        open(element("saved-restaurant-\(name)", in: app))
        _ = element("restaurant-actions", in: app)
        openImport(in: app)
        press("restaurant-import-cancel", in: app)
        closed("restaurant-import-cancel", in: app)
        #endif
    }

    #if os(macOS)
    /// The restaurant is deleted in a second window, first under this
    /// window's import preview, then under its rename question. Neither
    /// closes, and each says that the restaurant was deleted. This window
    /// goes back to the list once they do.
    @MainActor
    private func deleteInAnotherWindow(in app: XCUIApplication) {
        app.typeKey("r", modifierFlags: [.command, .control])
        open(element("saved-restaurant-\(restaurant)", in: app))
        _ = element("restaurant-actions", in: app)
        app.typeKey("o", modifierFlags: [.command, .control])
        importLink("example.com/single", in: app)
        _ = element("restaurant-preview-add", in: app)

        app.typeKey("n", modifierFlags: [.command, .option])
        // It opens on Today, in front.
        _ = element("today-food", in: app)
        deleteFromList(in: app)
        app.typeKey("`", modifierFlags: .command)
        XCTAssertTrue(
            displayedText("restaurant-preview-blocker", in: app).contains("This restaurant was deleted"),
            "The preview doesn't say the restaurant was deleted")
        capture("Restaurant 18 Deleted in another window", in: app)
        cancelImport(in: app)
        XCTAssertTrue(waitForCount(0, of: "restaurant-actions", in: app), "The deleted restaurant is still open")

        // Undone there, it's back in both lists.
        app.typeKey("`", modifierFlags: .command)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForCount(2, of: "saved-restaurant-\(restaurant)", in: app), "Undo didn't bring the restaurant back")
        app.typeKey("`", modifierFlags: .command)
        open(hittable("saved-restaurant-\(restaurant)", in: app))
        _ = element("restaurant-actions", in: app)
        typeNewName(renamed, in: app)
        app.typeKey("`", modifierFlags: .command)
        deleteFromList(in: app)
        app.typeKey("w", modifierFlags: .command)
        confirmRename(in: app)
        XCTAssertTrue(shows("This Restaurant Was Deleted", in: app), "Rename didn't say the restaurant was deleted")
        capture("Restaurant 19 Rename of a deleted restaurant", in: app)
        press(app.buttons["OK"].firstMatch)
        XCTAssertTrue(waitForCount(0, of: "restaurant-actions", in: app), "The deleted restaurant is still open")
    }

    /// Deletes the restaurant from the front window's Restaurants list.
    @MainActor
    private func deleteFromList(in app: XCUIApplication) {
        app.typeKey("r", modifierFlags: [.command, .control])
        hittable("saved-restaurant-\(restaurant)", in: app).click()
        delete(in: app)
        XCTAssertTrue(waitForCount(0, of: "saved-restaurant-\(restaurant)", in: app), "The restaurant wasn't deleted")
    }

    /// The element with `identifier` in the front window: the window behind
    /// has one too, covered by it.
    @MainActor
    private func hittable(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        hittable(app.descendants(matching: .any).matching(identifier: identifier))
    }

    @MainActor
    private func hittable(_ query: XCUIElementQuery) -> XCUIElement {
        let deadline = Date.now.addingTimeInterval(20)
        repeat {
            if let found = query.allElementsBoundByIndex.first(where: { $0.isHittable }) { return found }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        XCTFail("Not in the front window: \(query)")
        return query.firstMatch
    }
    #endif

    // MARK: Evidence

    /// The import sheet empty, failed and in preview: everything recognised,
    /// then a guessed column, a flagged food and a matching name.
    @MainActor
    func testEvidenceImportScreens() {
        let app = launchApp(arguments: Self.seedArguments)
        select(section: "foods", title: "Foods", in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            openImport(in: app)
            capture("Restaurant Import empty, \(appearance)", in: app)
            importLink("example.com/about/no-menu", in: app)
            _ = element("restaurant-import-error", in: app)
            capture("Restaurant Import failed, \(appearance)", in: app)
            clearLink(in: app)
            importLink("example.com/single", in: app)
            _ = element("restaurant-preview-already-saved", in: app)
            capture("Restaurant Preview all recognised, matching name, \(appearance)", in: app)
            cancelImport(in: app)

            openImport(in: app)
            importLink("example.com/nutrition", in: app)
            _ = element("restaurant-preview-already-saved", in: app)
            capture("Restaurant Preview top, \(appearance)", in: app)
            _ = scrolled(to: "restaurant-preview-guess-0-", in: app)
            capture("Restaurant Preview guessed column, \(appearance)", in: app)
            _ = scrolled(to: "restaurant-preview-check-market greens", in: app)
            capture("Restaurant Preview flagged food, \(appearance)", in: app)
            cancelImport(in: app)
        }
    }

    /// The list, a menu, the first-use check for a new food and for one
    /// whose copy differs, Add Food's and Foods' search, and the add menus.
    @MainActor
    func testEvidenceRestaurantScreens() {
        let app = launchApp(arguments: Self.seedArguments)
        for appearance in ["light", "dark"] {
            // Before anything is presented: iOS doesn't restyle an open
            // sheet.
            setAppearance(appearance, in: app)
            select(section: "foods", title: "Foods", in: app)
            press("foods-restaurants", in: app)
            let saved = element("saved-restaurant-\(restaurant)", in: app)
            capture("Restaurants list, \(appearance)", in: app)
            open(saved)
            let food = prefixed("saved-menu-food-charred corn chowder|", in: app)
            XCTAssertTrue(food.waitToExist(timeout: 10), "The chowder isn't on the menu")
            capture("Restaurant menu, \(appearance)", in: app)
            open(food)
            _ = element("restaurant-confirm-use", in: app)
            capture("Restaurant confirm new food, \(appearance)", in: app)
            cancelConfirmation(in: app)
            // The seeded copy of the burger has older values.
            let older = prefixed("saved-menu-food-lane smash burger|", in: app)
            _ = scrolled(to: older, in: app)
            open(older)
            _ = element("restaurant-confirm-update", in: app)
            capture("Restaurant confirm changed food, \(appearance)", in: app)
            cancelConfirmation(in: app)
            back(to: "foods-restaurants", in: app)

            search("chicken", in: app)
            _ = element("restaurant-foods-header", in: app)
            XCTAssertTrue(element("reference-foods-header", in: app).exists)
            capture("Restaurant Foods search, \(appearance)", in: app)
            endFoodsSearch(in: app)
            openAddMenu(in: app)
            #if os(macOS)
            attach(app.menuBars.menuBarItems["File"].menus.firstMatch.screenshot(), named: "Restaurant File menu, \(appearance)")
            #else
            capture("Restaurant Foods add menu, \(appearance)", in: app)
            #endif
            closeMenu(in: app)

            openAddFood(in: app)
            search("chicken", in: app)
            _ = element("restaurant-foods-header", in: app)
            _ = element("reference-foods-header", in: app)
            capture("Restaurant Add Food search, \(appearance)", in: app)
            closeAddFood(in: app)
        }
    }

    #if os(iOS)
    /// The new screens at the largest text size, which needs its launch
    /// argument.
    @MainActor
    func testEvidenceLargerText() {
        let app = launchApp(arguments: Self.seedArguments + [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        select(section: "foods", title: "Foods", in: app)
        openImport(in: app)
        capture("Larger text Restaurant Import empty", in: app)
        XCTAssertTrue(element("restaurant-import-paste", in: app).isHittable, "No Paste button at the largest text size")
        importLink("example.com/nutrition", in: app)
        _ = element("restaurant-preview-add", in: app)
        capture("Larger text Restaurant Preview top", in: app)
        _ = scrolled(to: "restaurant-preview-guess-0-", in: app)
        capture("Larger text Restaurant Preview guessed column", in: app)
        _ = scrolled(to: "restaurant-preview-check-market greens", in: app)
        capture("Larger text Restaurant Preview flagged food", in: app)
        cancelImport(in: app)

        press("foods-restaurants", in: app)
        let saved = element("saved-restaurant-\(restaurant)", in: app)
        capture("Larger text Restaurants list", in: app)
        open(saved)
        let older = prefixed("saved-menu-food-lane smash burger|", in: app)
        _ = scrolled(to: older, in: app)
        capture("Larger text Restaurant menu", in: app)
        open(older)
        _ = element("restaurant-confirm", in: app)
        capture("Larger text Restaurant confirm changed food", in: app)
        // The buttons are under the two sets of values.
        _ = scrolled(to: "restaurant-confirm-update", in: app)
        capture("Larger text Restaurant confirm changed food buttons", in: app)
        cancelConfirmation(in: app)
        back(to: "foods-restaurants", in: app)

        openAddFood(in: app)
        // No food in My Foods matches, so the restaurant's row comes first.
        search("buttermilk", in: app)
        _ = element("restaurant-foods-header", in: app)
        capture("Larger text Restaurant Add Food search", in: app)
    }
    #endif

    // MARK: Helpers

    /// A screenshot. On the Mac a sheet reaches below its window, so a
    /// sheet is captured by itself.
    @MainActor
    private func capture(_ name: String, in app: XCUIApplication) {
        #if os(macOS)
        let sheet = app.sheets.firstMatch
        if sheet.exists {
            attach(sheet.screenshot(), named: name)
            return
        }
        #endif
        attachScreenshot(named: name, app: app)
    }

    #if os(macOS)
    @MainActor
    private func attach(_ screenshot: XCUIScreenshot, named name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    #endif

    /// ⌥⌘O on the Mac; Foods' + menu on iOS.
    @MainActor
    private func openImport(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("o", modifierFlags: [.command, .option])
        #else
        pressFoodsAddItem("import-restaurant-menu", in: app)
        #endif
        _ = element("restaurant-import-link", in: app)
    }

    /// Foods' + menu on iOS; the File menu, which has the same command,
    /// on the Mac.
    @MainActor
    private func openAddMenu(in app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["File"].click()
        XCTAssertTrue(app.menuBars.menuItems["Import Restaurant Menu…"].waitToExist(timeout: 10), "File > Import Restaurant Menu… missing")
        #else
        press("foods-add-menu", in: app)
        XCTAssertTrue(app.buttons["Import Restaurant Menu…"].firstMatch.waitToExist(timeout: 10), "The + menu didn't open")
        #endif
    }

    @MainActor
    private func closeMenu(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        // A tap away from the menu closes it.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.7)).tap()
        XCTAssertTrue(app.buttons["Import Restaurant Menu…"].firstMatch.waitToDisappear(timeout: 10), "The menu stayed open")
        #endif
    }

    /// Types a link and imports it.
    @MainActor
    private func importLink(_ link: String, in app: XCUIApplication) {
        #if os(macOS)
        type(link, into: "restaurant-import-link", in: app)
        press("restaurant-import-link-go", in: app)
        #else
        // Return imports (`onSubmit`) and closes the keyboard.
        type(link + "\n", into: "restaurant-import-link", in: app)
        #endif
    }

    @MainActor
    private func clearLink(in app: XCUIApplication) {
        let field = element("restaurant-import-link", in: app)
        #if os(macOS)
        press(field)
        app.typeKey("a", modifierFlags: .command)
        app.typeKey(.delete, modifierFlags: [])
        #else
        // At its trailing end, so the cursor is after the text.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let current = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        #endif
    }

    /// Cancel, discarding what was entered or read.
    @MainActor
    private func cancelImport(in app: XCUIApplication) {
        press("restaurant-import-cancel", in: app)
        let discard = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "discard-changes", "Discard Changes")).firstMatch
        XCTAssertTrue(discard.waitToExist(timeout: 10), "Cancel didn't ask before discarding")
        press(discard)
        closed("restaurant-import-cancel", in: app)
    }

    @MainActor
    private func cancelConfirmation(in app: XCUIApplication) {
        press("restaurant-confirm-cancel", in: app)
        closed("restaurant-confirm-cancel", in: app)
    }

    /// Waits for a sheet or banner to go: a tap while it slides away is lost.
    @MainActor
    private func closed(_ identifier: String, in app: XCUIApplication) {
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: identifier).firstMatch.waitToDisappear(timeout: 30),
            "\(identifier) is still shown")
    }

    /// The first element whose identifier starts with `prefix`. Menu items'
    /// identifiers end in their key, which holds the serving as printed.
    @MainActor
    private func prefixed(_ prefix: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix)).firstMatch
    }

    /// Scrolls the preview, the confirmation or a menu down to `identifier`.
    @MainActor
    @discardableResult
    private func scrolled(to identifier: String, in app: XCUIApplication) -> XCUIElement {
        let target = prefixed(identifier, in: app)
        return scrolled(to: target, in: app)
    }

    @MainActor
    @discardableResult
    private func scrolled(to target: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        #if os(iOS)
        let forms = ["restaurant-confirm", "restaurant-preview"].map { app.descendants(matching: .any).matching(identifier: $0).firstMatch }
        // Drag in the margin, clear of the rows' pickers.
        scroll(to: target, in: forms.first(where: \.exists) ?? app.collectionViews.firstMatch, maxDrags: 30, x: 0.02)
        XCTAssertTrue(target.waitToExist(timeout: 10), "not found after scrolling")
        #else
        XCTAssertTrue(target.waitToExist(timeout: 10), "not found")
        // `reveal` leaves a row that is wholly below the sheet, so scroll
        // the sheet's form to it, or the list that holds it (scrolling the
        // window itself moves nothing).
        let sheet = app.sheets.firstMatch
        let container = sheet.exists
            ? sheet.scrollViews.firstMatch
            : app.scrollViews.containing(.any, identifier: target.identifier).firstMatch
        for _ in 0..<30 {
            let visible = container.frame
            if target.frame.minY >= visible.minY && target.frame.maxY <= visible.maxY { break }
            container.scroll(byDeltaX: 0, deltaY: target.frame.midY > visible.midY ? -120 : 120)
        }
        #endif
        return target
    }

    /// A food's row in the preview, by the start of its key.
    @MainActor
    private func previewRow(_ name: String, in app: XCUIApplication) -> XCUIElement {
        scrolled(to: "restaurant-preview-food-\(name)|", in: app)
    }

    @MainActor
    private func restaurantRow(_ name: String, in app: XCUIApplication) -> XCUIElement {
        let row = prefixed("entry-restaurant-\(restaurant)-\(name)|", in: app)
        XCTAssertTrue(row.waitToExist(timeout: 10), "\(name) isn't under Restaurant Foods")
        return row
    }

    /// Chooses what a column of the preview holds.
    @MainActor
    private func chooseRole(_ role: String, ofColumn title: String, in app: XCUIApplication) {
        let picker = app.descendants(matching: .any)
            // VoiceOver reads the header, then what it was read as.
            .matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND (label == %@ OR label BEGINSWITH %@)",
                "restaurant-preview-column-0-", title, "\(title), ")).firstMatch
        #if os(iOS)
        // The columns are above the foods, which the check before scrolled to.
        let preview = app.descendants(matching: .any).matching(identifier: "restaurant-preview").firstMatch
        scroll(to: picker, in: preview, direction: .up, maxDrags: 30, x: 0.02)
        #endif
        XCTAssertTrue(picker.waitToExist(timeout: 10), "No \(title) column")
        waitUntilSettled(picker)
        press(picker)
        #if os(macOS)
        let choice = app.menuItems[role].firstMatch
        #else
        let choice = app.buttons[role].firstMatch
        #endif
        XCTAssertTrue(choice.waitToExist(timeout: 10), "\(role) isn't offered")
        press(choice)
    }

    @MainActor
    private func openAddFood(in app: XCUIApplication) {
        select(section: "log", title: "Log", in: app)
        chooseFromLogAddMenu("log-add-food", in: app)
        _ = element("entry-cancel", in: app)
    }

    @MainActor
    private func closeAddFood(in app: XCUIApplication) {
        #if os(iOS)
        // An active search hides the navigation bar's buttons.
        endSearch(in: app)
        #endif
        press("entry-cancel", in: app)
        closed("entry-cancel", in: app)
    }

    /// Opens a list row: a tap on iOS, a double-click on the Mac.
    @MainActor
    private func open(_ row: XCUIElement) {
        waitUntilSettled(row)
        #if os(macOS)
        row.doubleClick()
        #else
        row.tap()
        #endif
    }

    /// Back from a restaurant's menu, then from the list, to Foods.
    @MainActor
    private func back(to identifier: String, in app: XCUIApplication) {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        for _ in 0..<2 {
            if target.waitToExist(timeout: 2) { break }
            #if os(macOS)
            press(app.toolbars.buttons["Back"].firstMatch)
            #else
            press(app.navigationBars.buttons.matching(identifier: "BackButton").firstMatch)
            #endif
        }
        XCTAssertTrue(target.waitToExist(timeout: 10), "Didn't get back to \(identifier)")
    }

    @MainActor
    private func rename(to name: String, in app: XCUIApplication) {
        typeNewName(name, in: app)
        confirmRename(in: app)
    }

    /// Asks to rename the open restaurant, and types its new name.
    @MainActor
    private func typeNewName(_ name: String, in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("e", modifierFlags: [.command, .control])
        #else
        press("restaurant-actions", in: app)
        press("restaurant-rename", in: app)
        #endif
        // An alert's field doesn't keep its identifier. On the Mac the
        // alert is a sheet.
        #if os(macOS)
        let field = app.sheets.textFields.firstMatch
        #else
        let field = app.alerts.textFields.firstMatch
        #endif
        XCTAssertTrue(field.waitToExist(timeout: 10), "Rename didn't ask for a name")
        press(field)
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeText(name)
        #else
        let current = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + name)
        #endif
    }

    @MainActor
    private func confirmRename(in app: XCUIApplication) {
        press(app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "restaurant-rename-confirm", "Rename")).firstMatch)
    }

    @MainActor
    private func delete(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.delete, modifierFlags: [.command, .control])
        #else
        press("restaurant-actions", in: app)
        press("restaurant-delete", in: app)
        #endif
        let confirm = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "restaurant-delete-confirm", "Delete Restaurant")).firstMatch
        XCTAssertTrue(confirm.waitToExist(timeout: 10), "Delete didn't ask first")
        XCTAssertTrue(shows("and its 14 foods?", in: app), "The replaced menu doesn't have the newer one's 14 foods")
        press(confirm)
    }

    /// Ends Foods' search. On iPad an open search hides the toolbar's other
    /// buttons and has no close button: clearing it closes it.
    @MainActor
    private func endFoodsSearch(in app: XCUIApplication) {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            press(app.searchFields.firstMatch.buttons["Clear text"].firstMatch)
            XCTAssertTrue(app.searchFields.firstMatch.waitToDisappear(timeout: 10), "Clearing the search didn't close it")
            return
        }
        #endif
        endSearch(in: app)
    }

    /// Whether a text containing `text` appears.
    @MainActor
    private func shows(_ text: String, in app: XCUIApplication) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text))
            .firstMatch.waitToExist(timeout: 10)
    }

    /// Whether the open screen's title is `title`.
    @MainActor
    private func titled(_ title: String, in app: XCUIApplication) -> Bool {
        #if os(macOS)
        app.windows.matching(NSPredicate(format: "title == %@", title)).firstMatch.waitToExist(timeout: 10)
        #else
        app.navigationBars[title].firstMatch.waitToExist(timeout: 10)
        #endif
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    @MainActor
    private func waitForCount(_ count: Int, of identifier: String, in app: XCUIApplication) -> Bool {
        let query = app.descendants(matching: .any).matching(identifier: identifier)
        let deadline = Date.now.addingTimeInterval(10)
        while Date.now < deadline {
            if query.count == count { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        }
        return query.count == count
    }
}
