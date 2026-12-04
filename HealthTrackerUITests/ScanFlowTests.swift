import XCTest

/// Label scanning with the stubbed scanner (`-stub-label-scanner`): no
/// camera, OCR or Apple Intelligence, which CI doesn't have. Checks the
/// entry points, the pre-filled form with a flagged field, and saving with
/// a thumbnail.
///
/// No video: XCTest has no screen recording API for `xcodebuild test`, so
/// the PR shows screenshots only.
final class ScanFlowTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testStubbedScanPrefillsAFlaggedFoodThatSaves() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])

        select(section: "foods", title: "Foods", in: app)
        _ = element("scan-label", in: app)
        attachScreenshot(named: "Foods with Scan Label", app: app)

        press("scan-label", in: app)
        _ = element("capture-use-sample", in: app)
        attachScreenshot(named: "Scan Label sheet", app: app)
        press("capture-use-sample", in: app)

        // The stub's reading pre-fills the form, and its uncertain brand is
        // flagged at the top.
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
        _ = element("flag-brand", in: app)
        #if os(macOS)
        assertOpensAtTop(showing: name, in: app)
        #endif
        attachScreenshot(named: "Scanned food with a flagged field", app: app)

        press("food-save", in: app)
        _ = element("food-row-Pineapple Passion Mango Cocktail", in: app)
        // Saving keeps a thumbnail of the front photo.
        _ = element("food-thumbnail-Pineapple Passion Mango Cocktail", in: app)
        attachScreenshot(named: "Foods after scan", app: app)
    }

    #if os(iOS)
    /// Both photos through the camera, from Log > Add Food (issue #56). The
    /// stub camera goes through the same full-screen cover as the real one.
    /// After each shot the scan sheet, and Add Food under it, must still be
    /// open, and the review must reach the food form and then the amount.
    @MainActor
    func testCameraCapturesBothPhotosWithoutClosingSheets() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])

        select(section: "log", title: "Log", in: app)
        press("add-meal", in: app)
        press("meal-save", in: app)
        press("add-entry", in: app)
        press("entry-scan-label", in: app)

        // Step 1: the front.
        press("capture-camera", in: app)
        _ = element("camera-use-photo", in: app)
        attachScreenshot(named: "Stub camera", app: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-retake", in: app)
        attachScreenshot(named: "Front photo taken", app: app)
        press("capture-next", in: app)

        // Step 2: the nutrition panel. Its camera must open and close
        // without taking the scan sheet or Add Food with it.
        press("capture-camera", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-retake", in: app)
        _ = element("capture-read", in: app)
        attachScreenshot(named: "Panel photo taken", app: app)

        // The review pre-fills the form; saving goes on to the amount in
        // Add Food, which is still open.
        press("capture-read", in: app)
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
        press("food-save", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Amount after scanning with the camera", app: app)
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(found.waitForNonExistence(timeout: 30), "\(identifier) still shown", file: file, line: line)
    }
    #endif

    #if os(macOS)
    /// The pre-filled form must open at the top, with the name row inside
    /// the form and below the sheet's title bar, not scrolled or laid out
    /// under it. Checked before anything scrolls the form.
    @MainActor
    private func assertOpensAtTop(showing name: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let sheet = app.sheets.firstMatch
        let form = sheet.scrollViews.firstMatch
        XCTAssertTrue(form.exists, "No form in the sheet", file: file, line: line)
        let visible = form.frame.minY <= name.frame.minY && name.frame.maxY <= form.frame.maxY
        if !visible || !name.isHittable {
            print(sheet.debugDescription)
        }
        XCTAssertTrue(name.isHittable, "The name field isn't hittable", file: file, line: line)
        XCTAssertTrue(
            visible,
            "The name field (\(name.frame)) isn't inside the form (\(form.frame)) in the sheet (\(sheet.frame))",
            file: file,
            line: line
        )
        // The title bar shows the title; the name row must start below it.
        let title = sheet.staticTexts.matching(NSPredicate(format: "value == %@ OR label == %@", "New Food", "New Food")).firstMatch
        if title.exists {
            XCTAssertGreaterThanOrEqual(name.frame.minY, title.frame.maxY, "The name field is under the title", file: file, line: line)
        }
        // The whole sheet, Save included, fits in the window.
        let window = app.windows.firstMatch
        XCTAssertLessThanOrEqual(sheet.frame.maxY, window.frame.maxY, "The sheet runs past the window (\(sheet.frame), \(window.frame))", file: file, line: line)
    }

    /// File > New Food from Photos… opens the same sheet. The flow above
    /// uses the toolbar button.
    @MainActor
    func testFileMenuOpensScanLabel() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["New Food from Photos…"]
        XCTAssertTrue(item.waitForExistence(timeout: 10), "File > New Food from Photos… missing")
        item.click()
        _ = element("capture-use-sample", in: app)
    }
    #endif
}
