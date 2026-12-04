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
        attachScreenshot(named: "Scanned food with a flagged field", app: app)

        press("food-save", in: app)
        _ = element("food-row-Pineapple Passion Mango Cocktail", in: app)
        // Saving keeps a thumbnail of the front photo.
        _ = element("food-thumbnail-Pineapple Passion Mango Cocktail", in: app)
        attachScreenshot(named: "Foods after scan", app: app)
    }

    #if os(macOS)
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
