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

    /// One launch, in stages: the file panel's slots (Mac), the stubbed scan
    /// that saves a flagged food, Cancelling a scan with a photo in, and the
    /// camera from Log > Add Food (iOS). Each stage leaves the scan sheets
    /// closed. The stages that save or queue a scan come after the ones whose
    /// screenshots would show it.
    @MainActor
    func testStubbedScanPrefillsAFlaggedFoodThatSaves() throws {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])

        #if os(macOS)
        try XCTContext.runActivity(named: "testChoosingFilesFillsEachSlot") { _ in
            try chooseFilesFillEachSlot(in: app)
        }
        #endif
        XCTContext.runActivity(named: "testStubbedScanPrefillsAFlaggedFoodThatSaves") { _ in
            stubbedScanPrefillsAFlaggedFoodThatSaves(in: app)
        }
        XCTContext.runActivity(named: "testCancellingAScanWithAPhotoLeavesTheNextOneUnaffected") { _ in
            cancellingAScanWithAPhotoLeavesTheNextOneUnaffected(in: app)
            #if os(iOS)
            // The stage ends with the review form open, which covers the
            // tab bar. Close it so the next stage can reach Log.
            press(app.navigationBars.buttons["Cancel"].firstMatch)
            waitUntilGone("food-name", in: app)
            #endif
        }
        #if os(iOS)
        XCTContext.runActivity(named: "testCameraCapturesBothPhotosWithoutClosingSheets") { _ in
            cameraCapturesBothPhotosWithoutClosingSheets(in: app)
        }
        #endif
    }

    @MainActor
    private func stubbedScanPrefillsAFlaggedFoodThatSaves(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        attachScreenshot(named: "Foods with Scan Food", app: app)

        // On narrow toolbars Scan Food can be in the More menu.
        openScanFoodPhotos(in: app)
        _ = element("capture-use-sample", in: app)
        attachScreenshot(named: "Scan Food photo step", app: app)
        press("capture-use-sample", in: app)

        // Foods reads the label in the background: the sheet closes and the
        // scan waits in To Review until it's opened.
        openQueuedScan(in: app)

        // The stub's reading pre-fills the form, and its uncertain brand is
        // flagged at the top.
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
        _ = element("flag-brand", in: app)
        #if os(macOS)
        assertOpensAtTop(showing: name, in: app)
        #endif
        attachScreenshot(named: "Scanned food with a flagged field", app: app)

        // The review opens on a count of the fields to check, one row each
        // (the brand and the energy the stub's fat misread contradicts),
        // and choosing a row brings its field on screen.
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "values-to-check-"))
        _ = element("values-to-check-brand", in: app)
        _ = element("values-to-check-energy", in: app)
        let count = rows.count
        XCTAssertGreaterThanOrEqual(count, 2)
        XCTAssertEqual(
            displayedText("values-to-check", in: app),
            count == 1 ? "1 value to check" : "\(count) values to check"
        )
        press("values-to-check-energy", in: app)
        XCTAssertTrue(
            element("flag-energy", in: app).wait(for: \.isHittable, toEqual: true, timeout: 10),
            "Energy's flag isn't on screen after choosing its row"
        )
        #if os(iOS)
        // On iPhone the photos are a row in the form, not only a sheet.
        if UIDevice.current.userInterfaceIdiom == .phone {
            _ = element("scan-photos-row", in: app)
        }
        #endif
        attachScreenshot(named: "Scanned food after choosing a value to check", app: app)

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
    private func cancellingAScanWithAPhotoLeavesTheNextOneUnaffected(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)

        openScanFoodPhotos(in: app)
        #if os(iOS)
        // The front photo moves the sheet on to step 2, where it shows as a row.
        let takePhoto = "capture-camera", photo = "capture-front-row"
        #else
        let takePhoto = "capture-front-take-photo", photo = "capture-front-photo"
        #endif
        press(takePhoto, in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element(photo, in: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)

        openScanFoodPhotos(in: app)
        _ = element(takePhoto, in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: photo).firstMatch.exists, "The cancelled scan's photo came back")
        press("capture-use-sample", in: app)
        openQueuedScan(in: app)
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

        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        openQueuedScan(in: app)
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

    // MARK: Read Label from Foods queues the scan (plan 57)

    private static let juice = "Pineapple Passion Mango Cocktail"

    /// Opens the finished scan's row in To Review. The row is called
    /// "Scanned Label" while it reads and takes the food's name once read,
    /// so waiting for the name waits for the reading.
    @MainActor
    private func openQueuedScan(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let row = element("pending-scan-\(Self.juice)", in: app, file: file, line: line)
        #if os(macOS)
        row.doubleClick()
        #else
        row.tap()
        #endif
    }

    // MARK: Values checked against the label's text (plan 89)

    /// The stubbed scanner with sample OCR text, which lacks the name's
    /// "Passion", states 0 g of fat where the reading has 5 g, and adds the
    /// potassium the reading lacks.
    private static let labelTextArguments = ["-stub-label-scanner", "YES", "-stub-label-ocr-text", "YES"]

    /// The review lists what the text contradicts or added, each field says
    /// why, and fat shows the text's value. The text's fat also settles the
    /// energy check the stub's misread otherwise fails.
    @MainActor
    func testStubbedScanFlagsWhatTheLabelTextContradicts() {
        let app = launchApp(arguments: Self.labelTextArguments)
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        openQueuedScan(in: app)

        let keys = ["name", "brand", "totalFat", "potassium"]
        for key in keys {
            _ = element("values-to-check-\(key)", in: app)
        }
        // With all four listed, the count says there is nothing else.
        XCTAssertEqual(displayedText("values-to-check", in: app), "4 values to check")

        // In the form's order, so iOS only ever scrolls down.
        for key in keys {
            showFlag(key, in: app)
            if key == "totalFat" {
                XCTAssertEqual(element("food-totalFat", in: app).value as? String, "0", "Fat doesn't show the label text's value")
            }
        }
    }

    /// The same review's flags, in light and dark, and on iOS again with
    /// larger text.
    @MainActor
    func testEvidenceLabelTextFlagsLightAndDark() {
        let app = launchApp(arguments: Self.labelTextArguments + ["-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        openQueuedScan(in: app)
        attachFlagScreenshots("light", in: app)

        // An open sheet on iOS keeps its colour scheme, so close the review
        // (the scan stays in To Review) and open it again in dark.
        #if os(macOS)
        press(app.sheets.buttons["Cancel"].firstMatch)
        #else
        press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
        #endif
        waitUntilGone("food-name", in: app)
        setAppearance("dark", in: app)
        openQueuedScan(in: app)
        attachFlagScreenshots("dark", in: app)

        #if os(iOS)
        app.terminate()
        let large = launchApp(arguments: Self.labelTextArguments + [
            "-ui-appearance", "light", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        select(section: "foods", title: "Foods", in: large)
        openScanFoodPhotos(in: large)
        press("capture-use-sample", in: large)
        openQueuedScan(in: large)
        attachFlagScreenshots("larger text", in: large)
        #endif
    }

    /// The open review from its top, then at the fat and potassium flags.
    @MainActor
    private func attachFlagScreenshots(_ variant: String, in app: XCUIApplication) {
        _ = element("values-to-check-potassium", in: app)
        attachScreenshot(named: "Label text flags 1 Values to check, \(variant)", app: app)
        showFlag("brand", in: app)
        attachScreenshot(named: "Label text flags 2 Name and brand, \(variant)", app: app)
        showFlag("totalFat", in: app)
        attachScreenshot(named: "Label text flags 3 Fat, \(variant)", app: app)
        showFlag("potassium", in: app)
        attachScreenshot(named: "Label text flags 4 Potassium, \(variant)", app: app)
    }

    /// Brings `key`'s flag on screen: on macOS by choosing its row in the
    /// values to check, on iOS by scrolling down to it (rows below the fold
    /// aren't in the hierarchy, and the list of values scrolls away).
    @MainActor
    private func showFlag(_ key: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let flag = app.descendants(matching: .any).matching(identifier: "flag-\(key)").firstMatch
        #if os(macOS)
        press("values-to-check-\(key)", in: app, file: file, line: line)
        #else
        scroll(to: flag, in: app)
        // A flag is hittable while most of it is still below the screen's
        // edge (larger text), so drag until all of it shows.
        let bottom = app.windows.firstMatch.frame.maxY * 0.95
        for _ in 0..<6 {
            if flag.frame.maxY <= bottom { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)), withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTAssertLessThanOrEqual(flag.frame.maxY, bottom, "\(key)'s flag is below the screen", file: file, line: line)
        #endif
        XCTAssertTrue(flag.wait(for: \.isHittable, toEqual: true, timeout: 10), "\(key)'s flag isn't on screen", file: file, line: line)
    }

    /// One launch with the quick-logging seed, in stages: a search that hides
    /// To Review is cleared when Scan Food queues a scan (Mac only), then the
    /// Favourites filter is turned off by it. The first stage's screenshots
    /// come before any scan is queued.
    @MainActor
    func testQueuedScanTurnsOffAFavouritesFilterThatHidesToReview() {
        let app = launchApp(arguments: ["-seed-quick-logging", "YES", "-stub-label-scanner", "YES"])
        select(section: "foods", title: "Foods", in: app)
        #if os(macOS)
        XCTContext.runActivity(named: "testQueuedScanClearsASearchThatHidesToReview") { _ in
            queuedScanClearsASearchThatHidesToReview(in: app)
        }
        #endif
        XCTContext.runActivity(named: "testQueuedScanTurnsOffAFavouritesFilterThatHidesToReview") { _ in
            // Favourites only hides To Review, so Scan Label turns it off to
            // show the queued scan.
            filterFoods(favourites: true, in: app)
            openScanFoodPhotos(in: app)
            press("capture-use-sample", in: app)
            _ = element("pending-scans-header", in: app)
            _ = element("pending-scan-\(Self.juice)", in: app)
        }
    }

    #if os(macOS)
    /// A search that hides To Review is cleared when Scan Food queues a
    /// scan, so the new row is on screen and can be opened. Mac only: on
    /// iPhone an active search replaces the whole toolbar, so Scan Label
    /// can't be pressed while searching.
    @MainActor
    private func queuedScanClearsASearchThatHidesToReview(in app: XCUIApplication) {
        search("peanut", in: app)
        _ = element("food-row-Natural peanut butter", in: app)
        attachScreenshot(named: "Scan queue 01 Searching Foods", app: app)

        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)

        let row = element("pending-scan-\(Self.juice)", in: app)
        XCTAssertTrue(row.isHittable, "The queued scan's row isn't on screen")
        let field = app.searchFields.firstMatch
        if field.exists {
            let text = field.value as? String ?? ""
            XCTAssertTrue(text.isEmpty || text == field.placeholderValue, "The search wasn't cleared: \(text)")
        }
        attachScreenshot(named: "Scan queue 02 Search cleared, scan in To Review", app: app)
    }
    #endif

    /// Apple Intelligence off: Scan Label from Foods says the photos will
    /// wait, Read Label still queues, and the row waits to be filled in by
    /// hand. It is the first row added above the list's one food, which must
    /// not cover it (issue #388).
    @MainActor
    func testAppleIntelligenceOffQueuesTheScanToFillInByHand() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-stub-apple-intelligence-off", "YES", "-seed-own-peanut-butter", "YES"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        _ = element("capture-intelligence-notice", in: app)
        queueFromACameraPhoto(in: app)

        let scan = element("pending-scan-Scanned Label", in: app)
        waitForStatus("Fill in from the photos", of: scan)
        let food = element("food-row-Peanut Butter", in: app)
        waitUntilSettled(food)
        XCTAssertFalse(scan.frame.intersects(food.frame), "The food's row \(food.frame) covers the scan's \(scan.frame)")
        attachScreenshot(named: "Scan queue 03 Scan above a food", app: app)
    }

    /// Waits for a To Review row's status: it reads "Reading the label…"
    /// until the runner has finished.
    @MainActor
    private func waitForStatus(_ status: String, of row: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let shows = NSPredicate(format: "label CONTAINS %@", status)
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: shows, object: row)], timeout: 30)
        XCTAssertEqual(result, .completed, "unexpected status: \(row.label)", file: file, line: line)
    }

    /// Takes the front photo with the stub camera and presses Read Label
    /// (on iOS, from the panel step the front photo moves on to, which is
    /// left empty).
    @MainActor
    private func queueFromACameraPhoto(in app: XCUIApplication) {
        #if os(iOS)
        press("capture-camera", in: app)
        #else
        press("capture-front-take-photo", in: app)
        #endif
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        press("capture-read", in: app)
        waitUntilGone("capture-read", in: app)
    }

    #if os(macOS)
    /// Undo right after Read Label, while the scan is still reading, removes
    /// the scan, and the reading finishing afterwards doesn't bring it back.
    /// (iOS has no undo command to drive.)
    @MainActor
    func testUndoRightAfterReadLabelRemovesTheScan() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-stub-label-read-delay", "20"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        _ = element("pending-scan-Scanned Label", in: app)

        app.typeKey("z", modifierFlags: .command)
        waitUntilGone("pending-scans-header", in: app)
        // The long delay keeps the undo inside the reading, even when CI
        // is slow to show the row. Wait until the reading has finished.
        sleep(22)
        XCTAssertFalse(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "pending-scan-")).firstMatch.exists, "The scan came back after undo")
    }
    #endif

    /// The queued scan in To Review while it reads and when it's ready, in
    /// light and dark, then the review and Save. The suite has no screen
    /// recording, so each step of Scan Label, Read Label, the sheet closing,
    /// ready, Review Scan and Save is a screenshot.
    @MainActor
    func testEvidenceBackgroundReadingLightAndDark() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-stub-label-read-delay", "8", "-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        _ = element("capture-use-sample", in: app)
        attachScreenshot(named: "Background 01 Scan Label from Foods", app: app)
        press("capture-use-sample", in: app)

        let reading = element("pending-scan-Scanned Label", in: app)
        XCTAssertTrue(reading.label.contains("Reading the label"), "unexpected status: \(reading.label)")
        attachScreenshot(named: "Background 02 Reading in To Review, light", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "Background 03 Reading in To Review, dark", app: app)

        let ready = element("pending-scan-\(Self.juice)", in: app)
        attachScreenshot(named: "Background 04 Ready to review, dark", app: app)
        setAppearance("light", in: app)
        attachScreenshot(named: "Background 05 Ready to review, light", app: app)

        #if os(macOS)
        ready.doubleClick()
        #else
        ready.tap()
        #endif
        _ = element("food-name", in: app)
        attachScreenshot(named: "Background 06 Review Scan, light", app: app)
        setAppearance("dark", in: app)
        attachScreenshot(named: "Background 06 Review Scan, dark", app: app)
        press("food-save", in: app)
        _ = element("food-row-\(Self.juice)", in: app)
        waitUntilGone("pending-scans-header", in: app)
        attachScreenshot(named: "Background 07 Saved, To Review empty", app: app)
    }

    /// Waiting for the user with Apple Intelligence off: the Scan Label
    /// notice and the To Review row, in light and dark.
    @MainActor
    func testEvidenceAppleIntelligenceOffWaitingLightAndDark() {
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-stub-apple-intelligence-off", "YES", "-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        _ = element("capture-intelligence-notice", in: app)
        attachScreenshot(named: "Waiting 01 Scan Label with Apple Intelligence off, light", app: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)
        setAppearance("dark", in: app)
        openScanFoodPhotos(in: app)
        _ = element("capture-intelligence-notice", in: app)
        attachScreenshot(named: "Waiting 02 Scan Label with Apple Intelligence off, dark", app: app)
        queueFromACameraPhoto(in: app)

        waitForStatus("Fill in from the photos", of: element("pending-scan-Scanned Label", in: app))
        attachScreenshot(named: "Waiting 03 Waiting in To Review, dark", app: app)
        setAppearance("light", in: app)
        attachScreenshot(named: "Waiting 04 Waiting in To Review, light", app: app)
    }

    #if os(iOS)
    /// Both photos through the camera, from Log > Add Food (issue #56). The
    /// stub camera goes through the same full-screen cover as the real one.
    /// After each shot the scan sheet, and Add Food under it, must still be
    /// open, and the review must reach the food form and then the amount.
    /// It starts from an unknown barcode, whose rows make the photo step its
    /// tallest.
    @MainActor
    private func cameraCapturesBothPhotosWithoutClosingSheets(in app: XCUIApplication) {
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("barcode-use-unknown", in: app)

        // Step 1: the front.
        assertPhotoStepAsks("Step 1 of 2: Front", in: app)
        attachScreenshot(named: "Photo step 1 after an unknown barcode", app: app)
        press("capture-camera", in: app)
        _ = element("camera-use-photo", in: app)
        attachScreenshot(named: "Stub camera", app: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        // The front photo moves the sheet on to step 2 by itself, with the
        // photo as a row above the panel's buttons.
        _ = element("capture-front-row", in: app)
        _ = element("capture-front-retake", in: app)
        assertPhotoStepAsks("Step 2 of 2: Nutrition Panel", in: app)
        attachScreenshot(named: "Front photo taken, step 2", app: app)

        // Retake clears the front photo and goes back to step 1.
        press("capture-front-retake", in: app)
        waitUntilGone("capture-front-row", in: app)
        press("capture-camera", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-front-row", in: app)

        // Step 2: the nutrition panel. Its camera must open and close
        // without taking the scan sheet or Add Food with it.
        press("capture-camera", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-read", in: app)
        attachScreenshot(named: "Panel photo taken", app: app)
        // Under the photo, which the barcode's rows push down: the form
        // loads its rows lazily.
        let retake = app.descendants(matching: .any).matching(identifier: "capture-retake").firstMatch
        scroll(to: retake, in: element("scan-food-form", in: app), maxDrags: 4)
        XCTAssertTrue(retake.waitToExist(timeout: 10), "No Retake under the panel photo")

        // The review pre-fills the form; saving goes on to the amount in
        // Add Food, which is still open.
        press("capture-read", in: app)
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
        // Closing would lose the reading and photos, so Cancel asks
        // (plan 72). Keep Editing, or a tap outside its popover, stays.
        press(app.navigationBars["New Food"].buttons["Cancel"].firstMatch)
        let discard = element("discard-changes", in: app)
        let keep = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "keep-editing", "Keep Editing")).firstMatch
        if keep.exists && keep.isHittable {
            press(keep)
        } else {
            closeDialogWithoutAnswering(in: app)
        }
        XCTAssertTrue(discard.waitToDisappear(timeout: 10), "The discard question didn't close")
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail", "Keep Editing lost the review")
        press("food-save", in: app)
        _ = element("entry-amount", in: app)
        attachScreenshot(named: "Amount after scanning with the camera", app: app)
    }

    /// The photo step says which photo it wants and shows both ways to add
    /// it without scrolling, with no camera over it (#416). This guards the
    /// layout: the stub never opened the camera by itself.
    @MainActor
    private func assertPhotoStepAsks(_ heading: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let text = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", heading)).firstMatch
        XCTAssertTrue(text.waitToExist(timeout: 10), "\(heading) isn't shown", file: file, line: line)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "camera-use-photo").firstMatch.exists, "The camera opened by itself", file: file, line: line)
        XCTAssertTrue(text.isHittable, "\(heading) is out of view", file: file, line: line)
        for button in ["capture-camera", "capture-library"] {
            XCTAssertTrue(element(button, in: app, file: file, line: line).isHittable, "\(button) is out of view", file: file, line: line)
        }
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
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-ui-appearance", "light"])
        XCTContext.runActivity(named: "testFileMenuHasOnlyScanFood") { _ in
            checkFileMenu(appearance: "light", in: app)
            // Close the sheet the shortcut opened.
            app.typeKey(.escape, modifierFlags: [])
            XCTAssertTrue(app.sheets.firstMatch.waitToDisappear(timeout: 30), "Sheet didn't close")
        }
        XCTContext.runActivity(named: "testEachSlotTakesItsOwnPhotoLight") { _ in
            takeBothPhotosWithTheCamera(appearance: "light", in: app)
        }
    }

    @MainActor
    func testEvidenceEachSlotTakesItsOwnPhotoDark() {
        takeBothPhotosWithTheCamera(appearance: "dark", in: launchApp(arguments: ["-stub-label-scanner", "YES", "-ui-appearance", "dark"]))
    }

    @MainActor
    private func takeBothPhotosWithTheCamera(appearance: String, in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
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
        openQueuedScan(in: app)
        let name = element("food-name", in: app)
        XCTAssertEqual(name.value as? String, "Pineapple Passion Mango Cocktail")
        attachScreenshot(named: "5 Review pre-filled from both photos, \(appearance)", app: app)
    }

    /// File > Scan Food… and Skip reach the photo step (issue #80: the
    /// file panel sometimes never opened), and each slot's Choose File…
    /// fills that slot. A file that isn't a readable photo shows the slot's
    /// message and leaves it empty.
    @MainActor
    private func chooseFilesFillEachSlot(in app: XCUIApplication) throws {
        let folder = try writeFixtures()
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["Scan Food…"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "File > Scan Food… missing")
        item.click()
        press("scan-skip", in: app)
        press("capture-front-choose-file", in: app)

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

        // Close the scan sheet for the next stage.
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)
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
            openScanFoodPhotos(in: app)
            press("capture-front-take-photo", in: app)
            _ = element("camera-\(state)", in: app)
            attachScreenshot(named: "7 Camera \(state == "none" ? "with no camera" : "access denied"), \(appearance)", app: app)
            press("camera-cancel", in: app)
            waitUntilGone("camera-cancel", in: app)
            app.terminate()
        }
    }

    /// File > Scan Food… (⇧⌘O) is the only scan command: the old New Food
    /// from Photos… and New Food from Barcode Photo… are gone. Light is a
    /// stage of `testEachSlotTakesItsOwnPhotoLight`, dark the evidence.
    @MainActor
    func testEvidenceFileMenuHasOnlyScanFoodDark() {
        checkFileMenu(appearance: "dark", in: launchApp(arguments: ["-stub-label-scanner", "YES", "-ui-appearance", "dark"]))
    }

    @MainActor
    private func checkFileMenu(appearance: String, in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        app.menuBars.menuBarItems["File"].click()
        let item = app.menuBars.menuItems["Scan Food…"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "File > Scan Food… missing")
        XCTAssertTrue(item.isEnabled, "File > Scan Food… is disabled")
        for old in ["New Food from Photos…", "New Food from Barcode Photo…", "Scan Barcode…"] {
            XCTAssertFalse(app.menuBars.menuItems[old].exists, "File > \(old) is still there")
        }
        attachFullScreenshot(named: "Scan Food File menu, \(appearance)")
        app.typeKey(.escape, modifierFlags: [])

        // The shortcut opens the sheet on its barcode step.
        app.typeKey("o", modifierFlags: [.command, .shift])
        // No file panel opens over it.
        _ = element("scan-skip", in: app)
        XCTAssertTrue(element("barcode-choose", in: app).isHittable, "something covers the barcode step's buttons")
        attachScreenshot(named: "Scan Food opened with the shortcut, \(appearance)", app: app)
    }

    /// A photo chosen at the barcode step is used only for its barcode, so
    /// it never fills a slot: with no barcode in it, the sheet says so, goes
    /// on to the photo step and offers Enter Barcode…; with one
    /// (`-stub-photo-barcode`), it finds the product.
    @MainActor
    func testAPhotoAtTheBarcodeStepWithAndWithoutABarcode() throws {
        let folder = try writeFixtures()
        let app = launchApp(arguments: ["-stub-label-scanner", "YES", "-barcode-region", "CA", "-stub-image-import-delay", "5"])
        app.menuBars.menuBarItems["File"].click()
        app.menuBars.menuItems["Scan Food…"].click()
        press("barcode-choose", in: app)
        choose(folder.appendingPathComponent("front.png"), in: app)
        _ = element("barcode-not-found", in: app)
        _ = element("barcode-enter", in: app)
        _ = element("capture-front-choose-file", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "capture-front-photo").firstMatch.exists, "the barcode's photo became the front photo")
        attachScreenshot(named: "Photo without a barcode goes to the photo step", app: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)
        try XCTContext.runActivity(named: "Pasted photos wait for an open form") { _ in
            try pastedPhotosWaitForAnOpenForm(folder.appendingPathComponent("front.png"), in: app)
        }

        app.terminate()
        let withBarcode = launchApp(arguments: ["-stub-label-scanner", "YES", "-barcode-region", "CA", "-stub-photo-barcode", "068100084665"])
        withBarcode.menuBars.menuBarItems["File"].click()
        withBarcode.menuBars.menuItems["Scan Food…"].click()
        press("barcode-choose", in: withBarcode)
        choose(folder.appendingPathComponent("front.png"), in: withBarcode)
        let found = element("barcode-found-name", in: withBarcode)
        XCTAssertTrue("\(found.label) \(found.value ?? "")".contains("Peanut Butter"), "the photo's barcode didn't find the peanut butter")
        _ = element("barcode-front-choose-file", in: withBarcode)
        XCTAssertFalse(withBarcode.descendants(matching: .any).matching(identifier: "barcode-front-photo").firstMatch.exists, "the barcode's photo became the front photo")
    }

    /// A photo pasted into Foods loads in the background. A form opened
    /// before it arrives stays, with its text, and Scan Food opens with the
    /// photo once the form has closed.
    @MainActor
    private func pastedPhotosWaitForAnOpenForm(_ photo: URL, in app: XCUIApplication) throws {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        XCTAssertTrue(pasteboard.setData(try Data(contentsOf: photo), forType: .png))
        // Paste needs the keyboard focus in the list, which is empty here.
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).click()
        app.typeKey("v", modifierFlags: .command)
        app.typeKey("n", modifierFlags: [.command, .control])
        type("Typed before the photo", into: "food-name", in: app)
        // Past the delay the photo arrives after.
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "capture-cancel").firstMatch.waitForExistence(timeout: 8),
            "the photo replaced the open form"
        )
        XCTAssertEqual(element("food-name", in: app).stringValue, "Typed before the photo")
        attachScreenshot(named: "Pasted photo waits for the open form", app: app)
        app.sheets.firstMatch.buttons["Cancel"].firstMatch.click()
        press("discard-changes", in: app)
        _ = element("barcode-not-found", in: app)
        attachScreenshot(named: "Scan Food after the form closed", app: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)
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

    /// Closes a confirmation dialog without answering it: Escape on macOS;
    /// on iOS, where a dialog shows as a popover with no Cancel button, a
    /// tap on the half of the screen the popover isn't in (clear of the
    /// status bar, which ignores taps).
    @MainActor
    private func closeDialogWithoutAnswering(in app: XCUIApplication) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        let popover = app.popovers.firstMatch
        XCTAssertTrue(popover.waitToExist(timeout: 5), "No popover to close")
        let inTopHalf = popover.frame.midY < app.windows.firstMatch.frame.midY
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: inTopHalf ? 0.7 : 0.15)).tap()
        #endif
    }
}

