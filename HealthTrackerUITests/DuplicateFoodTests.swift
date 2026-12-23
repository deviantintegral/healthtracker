import XCTest

/// Duplicate foods: the scan review's Possible Duplicate section (Use
/// Existing, Update Existing, Save as New) and Merge Foods with undo.
///
/// Launched with `-seed-duplicate-foods YES` (see `UITestSeed` in the app)
/// and the stubbed scanner, which reads Dole's Pineapple Passion Mango
/// Cocktail. The seeded library has the same juice typed in by hand, per
/// 100 ml and with the brand in its name, and two entries of the same Greek
/// yogurt, each logged once today. The flows take light screenshots;
/// `testDarkAppearanceScreenshots` takes the same screens in dark mode (with
/// larger text on iOS).
///
/// No video: XCTest has no screen recording API for `xcodebuild test`.
final class DuplicateFoodTests: XCTestCase {
    private let juice = "Dole Pineapple Passion Mango Cocktail"
    private let scannedJuice = "Pineapple Passion Mango Cocktail"
    private let plainYogurt = "Plain Greek Yogurt"
    private let zeroYogurt = "Greek yogurt, plain 0%"
    /// The seed's goal (2,000 kcal) minus today's 333 kcal.
    private let remainingToday = "1,667 kcal"

    override func setUp() {
        continueAfterFailure = false
    }

    /// One launch, in stages. Use Existing from Add Food comes first: it logs
    /// an entry and changes no food. The scan review stage then saves a new
    /// food, which no earlier screenshot shows.
    @MainActor
    func testScanReviewOffersTheExistingFood() {
        let app = launchSeeded()
        XCTContext.runActivity(named: "testUseExistingFromAddFoodGoesToTheAmount") { _ in
            useExistingFromAddFoodGoesToTheAmount(in: app)
        }
        XCTContext.runActivity(named: "testScanReviewOffersTheExistingFood") { _ in
            scanReviewOffersTheExistingFood(in: app)
        }
    }

    @MainActor
    private func scanReviewOffersTheExistingFood(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-\(juice)", in: app)

        // The scan matches the hand-typed juice.
        scanSample(app)
        _ = element("duplicate-row-\(juice)", in: app)
        attachScreenshot(named: "Possible duplicate in the scan review", app: app)

        // Use Existing discards the scan: no new food.
        press("duplicate-use-\(juice)", in: app)
        waitUntilGone("duplicate-section", in: app)
        _ = element("food-row-\(juice)", in: app)
        XCTAssertFalse(exists("food-row-\(scannedJuice)", in: app), "Use Existing saved a new food")

        // Update Existing replaces the label and photo, after confirming.
        scanSample(app)
        press("duplicate-update-\(juice)", in: app)
        let confirm = updateConfirmation(in: app)
        attachScreenshot(named: "Update Existing confirmation", app: app)
        press(confirm)
        waitUntilGone("duplicate-section", in: app)
        _ = element("food-thumbnail-\(juice)", in: app)
        XCTAssertFalse(exists("food-row-\(scannedJuice)", in: app), "Update Existing saved a new food")
        attachScreenshot(named: "Foods after Update Existing", app: app)
        #if os(macOS)
        // One undo step restores the hand-typed label, without the photo.
        app.typeKey("z", modifierFlags: .command)
        waitUntilGone("food-thumbnail-\(juice)", in: app)
        #endif

        // Save as New still saves the scan as its own food.
        scanSample(app)
        #if os(macOS)
        XCTContext.runActivity(named: "typingKeepsTheFocusAsTheMatchComesAndGoes") { _ in
            typingKeepsTheFocusAsTheMatchComesAndGoes(in: app)
        }
        #endif
        press("food-save", in: app)
        _ = element("food-row-\(scannedJuice)", in: app)
        _ = element("food-row-\(juice)", in: app)
    }

    #if os(macOS)
    /// Possible Duplicate coming or going doesn't take the keyboard focus
    /// from the field being typed in, at the top or lower down (issue #365).
    /// Ends with the scan's own name, so the review can still be saved.
    @MainActor
    private func typingKeepsTheFocusAsTheMatchComesAndGoes(in app: XCUIApplication) {
        let section = app.descendants(matching: .any).matching(identifier: "duplicate-section").firstMatch

        /// Replaces the field's text with `start`, waits for the match to go
        /// or come back, then types `rest` without clicking the field again.
        func type(_ start: String, then rest: String, into identifier: String, matchShown: Bool) {
            let field = element(identifier, in: app)
            press(field)
            app.typeKey("a", modifierFlags: .command)
            app.typeText(start)
            let changed = matchShown ? section.waitToExist(timeout: 15) : section.waitToDisappear(timeout: 15)
            XCTAssertTrue(changed, "Possible Duplicate didn't \(matchShown ? "appear" : "go away") after typing \(start)")
            app.typeText(rest)
            XCTAssertTrue(
                field.wait(for: \.stringValue, toEqual: start + rest, timeout: 10),
                "\(identifier) lost the keyboard focus: \(field.stringValue ?? "no value")")
        }

        type("Pizza", then: " Pie", into: "food-name", matchShown: false)
        type("Pineapple Passion Mango", then: " Cocktail", into: "food-name", matchShown: true)
        // Nutrition counts towards a match too.
        type("9", then: "00", into: "food-energy", matchShown: false)
    }
    #endif

    /// A barcode removed in the review stays off the food: Use Existing
    /// doesn't give the existing food the photo's barcode.
    @MainActor
    func testUseExistingAfterRemovingTheBarcodeLeavesItOff() {
        let app = launchSeeded(["-stub-photo-barcode", "006200000017"])
        select(section: "foods", title: "Foods", in: app)
        scanSample(app)
        #if os(iOS)
        // The form loads lower rows lazily.
        let remove = app.descendants(matching: .any).matching(identifier: "food-barcode-remove").firstMatch
        _ = remove.waitToExist(timeout: 2)
        scroll(to: remove, in: app, maxDrags: 10)
        #endif
        press("food-barcode-remove", in: app)
        waitUntilGone("food-barcode", in: app)
        #if os(iOS)
        // Possible Duplicate is at the top; on iPad the lazy form drops it
        // once the barcode row is scrolled into view.
        let useExisting = app.descendants(matching: .any).matching(identifier: "duplicate-use-\(juice)").firstMatch
        // Drag inside the form: a drag from the sheet's navigation bar moves
        // the sheet instead, and a sheet with unsaved changes (plan 72)
        // resists it.
        scroll(to: useExisting, in: app.collectionViews.matching(identifier: "food-form").firstMatch, direction: .up, maxDrags: 10)
        #endif
        press("duplicate-use-\(juice)", in: app)
        waitUntilGone("duplicate-section", in: app)
        #if os(macOS)
        element("food-row-\(juice)", in: app).doubleClick()
        _ = element("food-name", in: app)
        XCTAssertFalse(exists("food-barcode", in: app), "Use Existing gave the food a removed barcode")
        #endif
    }

    /// From Add Food, Use Existing goes straight to the amount, and the
    /// entry is logged against the existing food.
    @MainActor
    private func useExistingFromAddFoodGoesToTheAmount(in app: XCUIApplication) {
        select(section: "log", title: "Log", in: app)
        press("add-entry", in: app)
        press("entry-scan-food", in: app)
        press("scan-skip", in: app)
        press("capture-use-sample", in: app)
        press("duplicate-use-\(juice)", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(juice)", in: app)
    }

    @MainActor
    func testMergeTwoYogurtsKeepsTheLogAndUndoes() {
        // UIKit's animations off (iOS): Edit soon after Foods appears
        // stalled for 60 s on CI's iPhones with them on (#288).
        let app = launchSeeded(["-ui-animations", "NO"])
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), remainingToday)

        select(section: "foods", title: "Foods", in: app)
        selectYogurts(app)
        #if os(macOS)
        // The context menu, Edit > Merge Foods… and ⇧⌘M all open the sheet.
        element("food-row-\(zeroYogurt)", in: app).rightClick()
        let contextItem = app.menuItems["Merge Foods…"].firstMatch
        XCTAssertTrue(contextItem.waitToExist(timeout: 10), "Context menu Merge Foods… missing")
        contextItem.click()
        _ = element("merge-summary", in: app)
        closeSheet(app)

        openMergeFromEditMenu(app, screenshot: "Edit menu with Merge Foods")
        _ = element("merge-summary", in: app)
        closeSheet(app)

        app.typeKey("m", modifierFlags: [.command, .shift])
        #else
        attachScreenshot(named: "Foods in Edit mode", app: app)
        press("merge-foods-bar", in: app)
        #endif

        press("merge-keep-\(plainYogurt)", in: app)
        _ = element("merge-summary", in: app)
        attachScreenshot(named: "Merge Foods sheet", app: app)
        press("merge-confirm", in: app)

        waitUntilGone("food-row-\(zeroYogurt)", in: app)
        _ = element("food-row-\(plainYogurt)", in: app)
        attachScreenshot(named: "Foods after merge", app: app)

        // History is unchanged: both entries keep their names and calories.
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-\(plainYogurt)", in: app)
        _ = element("entry-row-\(zeroYogurt)", in: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(displayedText("today-remaining", in: app), remainingToday)

        #if os(macOS)
        // One undo step brings the merged food back.
        select(section: "foods", title: "Foods", in: app)
        app.typeKey("z", modifierFlags: .command)
        _ = element("food-row-\(zeroYogurt)", in: app)
        _ = element("food-row-\(plainYogurt)", in: app)
        #endif
    }

    /// The new screens in dark mode, and with larger text on iOS.
    @MainActor
    func testEvidenceDarkAppearanceScreenshots() {
        #if os(macOS)
        let app = launchSeeded(["-ui-appearance", "dark"])
        #else
        let app = launchSeeded(["-ui-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"])
        #endif
        select(section: "foods", title: "Foods", in: app)
        scanSample(app)
        _ = element("duplicate-row-\(juice)", in: app)
        attachScreenshot(named: "Possible duplicate in the scan review, dark", app: app)
        press("duplicate-update-\(juice)", in: app)
        _ = updateConfirmation(in: app)
        attachScreenshot(named: "Update Existing confirmation, dark", app: app)
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        press(app.alerts.buttons["Cancel"].firstMatch)
        #endif
        closeSheet(app)

        selectYogurts(app)
        #if os(macOS)
        openMergeFromEditMenu(app, screenshot: "Edit menu with Merge Foods, dark")
        #else
        attachScreenshot(named: "Foods in Edit mode, dark", app: app)
        press("merge-foods-bar", in: app)
        #endif
        _ = element("merge-summary", in: app)
        attachScreenshot(named: "Merge Foods sheet, dark", app: app)
    }

    // MARK: Helpers

    @MainActor
    private func launchSeeded(_ arguments: [String] = []) -> XCUIApplication {
        launchApp(arguments: ["-stub-label-scanner", "YES", "-seed-duplicate-foods", "YES"] + arguments)
    }

    /// Opens Scan Food from Foods, skips the barcode and queues the sample photos, then opens
    /// the read scan from To Review; the review shows the Possible
    /// Duplicate section.
    @MainActor
    private func scanSample(_ app: XCUIApplication) {
        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        let row = element("pending-scan-\(scannedJuice)", in: app)
        #if os(macOS)
        row.doubleClick()
        #else
        row.tap()
        #endif
        _ = element("duplicate-section", in: app)
    }

    /// Selects both yogurts: ⌘-click on the Mac, Edit mode on iOS.
    @MainActor
    private func selectYogurts(_ app: XCUIApplication) {
        let plain = element("food-row-\(plainYogurt)", in: app)
        let zero = element("food-row-\(zeroYogurt)", in: app)
        #if os(macOS)
        plain.click()
        XCUIElement.perform(withKeyModifiers: .command) { zero.click() }
        #else
        press("foods-edit", in: app)
        selectInEditMode(plain, in: app)
        selectInEditMode(zero, in: app)
        #endif
    }

    #if os(iOS)
    /// Taps a Foods row in Edit mode and waits until it is selected.
    ///
    /// It taps the row's upper quarter, not its centre. In Edit mode the
    /// floating bottom bar (Merge Foods…) covers the bottom of the list, and
    /// on an iPhone 18 Pro with larger text and a scan in To Review the last
    /// row, Plain Greek Yogurt, ends just under it: a tap at the row's centre
    /// landed on the bar, nothing was selected, and Merge Foods… stayed
    /// disabled (run 48543848387, "merge-summary not found" in both tries).
    /// CI's iPhone is chosen at run time, and the taller iPhone 18 Pro Max
    /// leaves room for the row, so the test passed there. On an iPhone 17
    /// with larger text even the upper quarter is under the bar's edge, so
    /// a row that reaches the bar is scrolled clear of it first.
    @MainActor
    private func selectInEditMode(_ row: XCUIElement, in app: XCUIApplication) {
        waitUntilSettled(row)
        let bar = app.descendants(matching: .any).matching(identifier: "merge-foods-bar").firstMatch
        if bar.waitToExist(timeout: 5), row.frame.maxY > bar.frame.minY {
            let list = app.collectionViews.firstMatch
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
                .press(forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            waitUntilSettled(row)
        }
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
        XCTAssertTrue(row.wait(for: \.isSelected, toEqual: true, timeout: 10), "\(row.identifier) wasn't selected")
    }
    #endif

    #if os(macOS)
    @MainActor
    private func openMergeFromEditMenu(_ app: XCUIApplication, screenshot name: String) {
        app.menuBars.menuBarItems["Edit"].click()
        let item = app.menuBars.menuItems["Merge Foods…"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Edit > Merge Foods… missing")
        XCTAssertTrue(item.isEnabled, "Edit > Merge Foods… is disabled with two foods selected")
        // The open menu is outside the window, so capture the screen.
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "\(name) (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)
        item.click()
    }
    #endif

    @MainActor
    private func closeSheet(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "Sheet didn't close")
        #else
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #endif
    }

    /// The alert's Update button: by identifier, or by its title where the
    /// platform doesn't pass alert button identifiers on.
    @MainActor
    private func updateConfirmation(in app: XCUIApplication) -> XCUIElement {
        let byIdentifier = app.descendants(matching: .any).matching(identifier: "duplicate-update-confirm").firstMatch
        if byIdentifier.waitToExist(timeout: 15) { return byIdentifier }
        let byTitle = app.buttons["Update"].firstMatch
        XCTAssertTrue(byTitle.waitToExist(timeout: 15), "Update Existing confirmation missing")
        return byTitle
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(found.waitToDisappear(timeout: 30), "\(identifier) still shown", file: file, line: line)
    }
}
