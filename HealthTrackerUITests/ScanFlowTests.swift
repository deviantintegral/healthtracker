import XCTest
#if os(macOS)
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#endif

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
        attachScreenshot(named: "Foods with Scan Label", app: app)

        // Scan Barcode sits beside it, so on narrow toolbars it can be in
        // the More menu.
        pressToolbarButton("scan-label", label: "Scan Label", in: app)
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

    /// Scan Label starts reading a photo as soon as it's added (plan 56).
    /// Cancelling the sheet with a photo in stops that work, and the next
    /// Scan Label starts empty and still reads a label.
    @MainActor
    func testCancellingAScanWithAPhotoLeavesTheNextOneUnaffected() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])
        select(section: "foods", title: "Foods", in: app)

        pressToolbarButton("scan-label", label: "Scan Label", in: app)
        #if os(iOS)
        let takePhoto = "capture-camera", photo = "capture-retake"
        #else
        let takePhoto = "capture-front-take-photo", photo = "capture-front-photo"
        #endif
        press(takePhoto, in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element(photo, in: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)

        pressToolbarButton("scan-label", label: "Scan Label", in: app)
        _ = element(takePhoto, in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: photo).firstMatch.exists, "The cancelled scan's photo came back")
        press("capture-use-sample", in: app)
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
    }

    /// A saved scan keeps its front and nutrition panel photos, and Show
    /// Photos in the food's context menu opens them in Quick Look. On the
    /// Mac, File > Quick Look Photo is disabled with nothing selected and
    /// opens the same preview with a selection. The numbered screenshots
    /// read as a sequence. (A pinch or ⌘+ zoom isn't driven: Quick Look is
    /// drawn by a system service, and a zoom through it isn't reliable.)
    @MainActor
    func testSavedScanOpensItsPhotosInQuickLook() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])
        let juice = "Pineapple Passion Mango Cocktail"
        select(section: "foods", title: "Foods", in: app)

        #if os(macOS)
        // Nothing is selected, so there is nothing to preview.
        app.menuBars.menuBarItems["File"].click()
        let command = app.menuBars.menuItems["Quick Look Photo"]
        XCTAssertTrue(command.waitToExist(timeout: 10), "File > Quick Look Photo missing")
        XCTAssertFalse(command.isEnabled, "Quick Look Photo is enabled with no selection")
        app.typeKey(.escape, modifierFlags: [])
        #endif

        pressToolbarButton("scan-label", label: "Scan Label", in: app)
        press("capture-use-sample", in: app)
        _ = element("food-name", in: app)
        press("food-save", in: app)
        let row = element("food-row-\(juice)", in: app)
        attachFullScreenshot(named: "Photos 1 Scanned food saved")

        openContextMenu(of: row)
        let item = showPhotosItem(in: app)
        XCTAssertEqual(item.title.isEmpty ? item.label : item.title, "Show Photos", "a food with two photos offers Show Photos")
        attachFullScreenshot(named: "Photos 2 Context menu with Show Photos")
        press(item)

        let front = quickLook(titleContaining: "Front", in: app)
        expectQuickLook(front, "Quick Look didn't open on the front photo")
        attachFullScreenshot(named: "Photos 3 Quick Look on the front photo")

        #if os(macOS)
        closeQuickLook(front, in: app)
        // File > Quick Look Photo with the food selected.
        row.click()
        app.menuBars.menuBarItems["File"].click()
        XCTAssertTrue(command.waitToExist(timeout: 10), "File > Quick Look Photo missing")
        XCTAssertTrue(command.isEnabled, "Quick Look Photo is disabled with a food selected")
        attachFullScreenshot(named: "Photos 4 File menu with Quick Look Photo")
        command.click()
        let panel = quickLook(titleContaining: "Front", in: app)
        expectQuickLook(panel, "File > Quick Look Photo didn't open Quick Look")
        attachFullScreenshot(named: "Photos 5 Quick Look from the File menu")
        closeQuickLook(panel, in: app)
        #endif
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
        press("empty-meal-add-Lunch", in: app)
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
        XCTAssertTrue(name.isHittable, "The name field isn't hittable", file: file, line: line)
        let visible = form.frame.minY <= name.frame.minY && name.frame.maxY <= form.frame.maxY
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

    /// Each slot's Take Photo… fills that slot with the stub camera, which
    /// goes through the same sheet as the Mac camera (issue #81), and the
    /// two photos read into the pre-filled review. In light and dark mode.
    @MainActor
    func testEachSlotTakesItsOwnPhotoLight() {
        takeBothPhotosWithTheCamera(appearance: "light")
    }

    @MainActor
    func testEvidenceEachSlotTakesItsOwnPhotoDark() {
        takeBothPhotosWithTheCamera(appearance: "dark")
    }

    @MainActor
    private func takeBothPhotosWithTheCamera(appearance: String) {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-ui-appearance", appearance])
        select(section: "foods", title: "Foods", in: app)
        press("scan-label", in: app)
        _ = element("capture-front-take-photo", in: app)
        attachScreenshot(named: "1 Scan Label, no photos, \(appearance)", app: app)

        press("capture-front-take-photo", in: app)
        _ = element("camera-use-photo", in: app)
        attachScreenshot(named: "2 Camera for the front, \(appearance)", app: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-front-photo", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "capture-panel-photo").firstMatch.exists, "The front's photo went into the panel")
        attachScreenshot(named: "3 Front photo taken, \(appearance)", app: app)

        press("capture-panel-take-photo", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-panel-photo", in: app)
        attachScreenshot(named: "4 Both photos taken, \(appearance)", app: app)

        press("capture-read", in: app)
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
        attachScreenshot(named: "5 Review pre-filled from both photos, \(appearance)", app: app)
    }

    /// File > New Food from Photos… opens the file panel for the front
    /// (issue #80: it sometimes never opened), and each slot's Choose File…
    /// fills that slot. A file that isn't a readable photo shows the slot's
    /// message and leaves it empty.
    @MainActor
    func testChoosingFilesFillsEachSlot() throws {
        let folder = try writeFixtures()
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["New Food from Photos…"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "File > New Food from Photos… missing")
        item.click()

        choose(folder.appendingPathComponent("front.png"), in: app)
        _ = element("capture-front-photo", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "capture-panel-photo").firstMatch.exists, "The front's file went into the panel")

        press("capture-panel-choose-file", in: app)
        choose(folder.appendingPathComponent("not-a-photo.png"), in: app)
        _ = element("capture-panel-message", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "capture-panel-photo").firstMatch.exists, "An unreadable file filled the panel")
        attachScreenshot(named: "6 Unreadable file in the panel slot", app: app)

        press("capture-panel-choose-file", in: app)
        choose(folder.appendingPathComponent("panel.png"), in: app)
        _ = element("capture-panel-photo", in: app)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "capture-panel-message").firstMatch.waitToDisappear(timeout: 10), "The message stayed after a readable file")
    }

    /// The camera's no-camera and permission-denied states, shown by the
    /// stub camera with `-stub-camera-state`. A gate test: nothing else
    /// checks the scan camera's states.
    @MainActor
    func testCameraUnavailableStates() {
        showCameraUnavailableStates(appearance: "light")
    }

    /// The same states in dark mode, for screenshots. Launched dark rather
    /// than switched: on iOS the scan sheet is already open when the camera
    /// opens, and an open sheet keeps its colour scheme.
    @MainActor
    func testEvidenceCameraUnavailableStatesDark() {
        showCameraUnavailableStates(appearance: "dark")
    }

    @MainActor
    private func showCameraUnavailableStates(appearance: String) {
        for state in ["none", "denied"] {
            let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-stub-camera-state", state, "-ui-appearance", appearance])
            select(section: "foods", title: "Foods", in: app)
            press("scan-label", in: app)
            press("capture-front-take-photo", in: app)
            _ = element("camera-\(state)", in: app)
            attachScreenshot(named: "7 Camera \(state == "none" ? "with no camera" : "access denied"), \(appearance)", app: app)
            press("camera-cancel", in: app)
            waitUntilGone("camera-cancel", in: app)
            app.terminate()
        }
    }

    /// Two readable photos and a file named like one that isn't.
    private func writeFixtures() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("scan-fixtures-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, red) in [("front.png", 0.95), ("panel.png", 0.2)] {
            let context = try XCTUnwrap(CGContext(data: nil, width: 120, height: 160, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(red: red, green: 0.6, blue: 0.2, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 120, height: 160))
            let image = try XCTUnwrap(context.makeImage())
            let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(folder.appendingPathComponent(name) as CFURL, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, nil)
            XCTAssertTrue(CGImageDestinationFinalize(destination))
        }
        try Data("Not a photo".utf8).write(to: folder.appendingPathComponent("not-a-photo.png"))
        return folder
    }
    #endif

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(found.waitToDisappear(timeout: 30), "\(identifier) still shown", file: file, line: line)
    }
}
