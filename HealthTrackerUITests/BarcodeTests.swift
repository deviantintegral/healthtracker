import XCTest

/// The barcode fast path with the stubbed scanner (`-stub-label-scanner`):
/// no camera or Apple Intelligence, which CI doesn't have. Use Sample
/// Barcode stands in for Kraft's peanut butter, which the bundled Canadian
/// barcode file has, and Use Unknown Barcode for a code it doesn't. The
/// background label reader is the same stub as Scan Label's, so every
/// scan reads Dole's juice.
///
/// The region is pinned with `-barcode-region` (Canada unless a test says
/// otherwise), because a simulator's region follows the host's and the
/// region decides which bundled file is searched first.
///
/// `-seed-pending-scans YES` (see `UITestSeed+Barcodes`) starts with a
/// correction for the peanut butter, a new food's draft, and a scan
/// another device never finished.
///
/// No video: XCTest has no screen recording API for `xcodebuild test`.
final class BarcodeTests: XCTestCase {
    private let peanutButter = "Peanut Butter"
    private let juice = "Pineapple Passion Mango Cocktail"

    override func setUp() {
        continueAfterFailure = false
    }

    /// A bundled product is saved at once, and its label check waits in To
    /// Review. Scanning it again, from Add Food, goes straight to the
    /// amount.
    @MainActor
    func testBundledBarcodeSavesTheFoodAndQueuesTheCheck() {
        let app = launchApp(arguments: stub)
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        _ = element("barcode-use-sample", in: app)
        attachScreenshot(named: "Barcode 01 Scan Food", app: app)

        press("barcode-use-sample", in: app)
        let found = element("barcode-found-name", in: app)
        XCTAssertTrue("\(found.label) \(found.value ?? "")".contains(peanutButter), "the sheet didn't find the peanut butter")
        // Nutrition per serving (600 kcal per 100 g, 1 tbsp is 15 g), read-only.
        assertProductFoundNutrition(in: app)
        #if os(iOS)
        // Below the nutrition, and the form's rows load lazily.
        let samplePhotos = app.descendants(matching: .any).matching(identifier: "barcode-use-sample-photos").firstMatch
        scroll(to: samplePhotos, in: element("scan-food-form", in: app))
        #endif
        press("barcode-use-sample-photos", in: app)
        // The optional front photo, from its own slot.
        #if os(macOS)
        press("barcode-front-take-photo", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("barcode-front-photo", in: app)
        #else
        let camera = app.descendants(matching: .any).matching(identifier: "barcode-camera-front").firstMatch
        scroll(to: camera, in: element("scan-food-form", in: app))
        press(camera)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        // Below the photo, where a lazy form may not have loaded it yet.
        let remove = app.descendants(matching: .any).matching(identifier: "barcode-remove-front").firstMatch
        scroll(to: remove, in: element("scan-food-form", in: app), maxDrags: 4)
        XCTAssertTrue(remove.waitToExist(timeout: 10), "no front photo on Product Found")
        #endif
        attachScreenshot(named: "Barcode 02 Product found", app: app)
        press("barcode-check-label", in: app)

        // Saved straight away, with the front photo; the check runs in the
        // background.
        _ = element("food-row-\(peanutButter)", in: app)
        _ = element("food-thumbnail-\(peanutButter)", in: app)
        _ = element("pending-scans-header", in: app)
        _ = element("pending-scan-Label check: \(peanutButter)", in: app)
        attachScreenshot(named: "Barcode 03 Foods with To Review", app: app)

        // The second scan finds the user's food.
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("barcode-use-sample", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(peanutButter)", in: app)
    }

    /// The found step's Name and Brand are fields pre-filled with the
    /// re-cased database text: Save is off while Name is blank, and the
    /// food is saved with the edited name.
    @MainActor
    func testProductFoundSavesTheEditedName() {
        let app = launchApp(arguments: stub)
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        let name = element("barcode-found-name", in: app)
        XCTAssertEqual(name.stringValue, peanutButter, "the name isn't pre-filled with the re-cased name")
        XCTAssertEqual(element("barcode-found-brand", in: app).stringValue, "ONLY PEANUTS Kraft", "mixed-case brands keep their casing")

        replaceFoundText("", in: "barcode-found-name", app: app)
        let save = element("barcode-save", in: app)
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: false, timeout: 10), "Save is on with a blank name")
        replaceFoundText("Smooth Peanut Butter", in: "barcode-found-name", app: app)
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 10), "Save is off with a name")
        press("barcode-save", in: app)
        _ = element("food-row-Smooth Peanut Butter", in: app)
    }

    /// Product Found lists the user's own food that probably is the product,
    /// with Use Existing. It gives that food the barcode, and makes no new
    /// food, so the next scan of the barcode finds it. On the Mac one Undo
    /// takes the barcode off again.
    @MainActor
    func testUseExistingGivesTheFoodTheBarcode() {
        let app = launchApp(arguments: stub + ["-seed-own-peanut-butter", "YES"])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        _ = element("barcode-found-name", in: app)
        _ = element("barcode-matches-section", in: app)
        let use = "barcode-use-existing-\(peanutButter)"
        _ = element(use, in: app)
        attachScreenshot(named: "Barcode 15 Product Found with a match", app: app)
        press(use, in: app)

        // The sheet closes with no second peanut butter.
        waitUntilGone("barcode-found-name", in: app)
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "food-row-\(peanutButter)").count, 1, "Use Existing added a food")

        // The food has the barcode: scanning it again finds the food at once.
        #if os(macOS)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        // The whole sheet closes (Product Found would keep its Cancel).
        waitUntilGone("capture-cancel", in: app)
        // One undo takes the barcode off again, and the match is back.
        app.typeKey("z", modifierFlags: .command)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        _ = element("barcode-found-name", in: app)
        _ = element(use, in: app)
        #else
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("barcode-use-sample", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        #endif
    }

    /// Edit Food on a hand-entered food has Add Barcode…, which reads a
    /// barcode into the form (removable until Save). Save keeps it, so
    /// scanning the barcode then finds the food. On the Mac one Undo takes
    /// it off again.
    @MainActor
    func testAddBarcodeToAHandEnteredFood() {
        let app = launchApp(arguments: stub + ["-seed-own-peanut-butter", "YES"])
        select(section: "foods", title: "Foods", in: app)
        openForEditing(peanutButter, in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "food-barcode").firstMatch.exists, "the food already has a barcode")
        let add = addBarcodeButton(in: app)
        XCTAssertTrue(add.waitToExist(timeout: 15), "no Add Barcode… row")
        attachScreenshot(named: "Barcode 16a Edit Food, Add Barcode", app: app)
        press(add)
        press("barcode-use-sample", in: app)

        // The sheet closes, and the Barcode row replaces the Add Barcode… row.
        waitUntilGone("barcode-use-sample", in: app)
        waitUntilGone("food-add-barcode", in: app)
        let row = barcodeRow(in: app)
        XCTAssertFalse(digits(of: row).isEmpty, "the Barcode row shows no code")
        _ = element("food-barcode-remove", in: app)
        // The bundled data has this barcode too, but the values were typed:
        // the form credits the source without saying they came from it.
        _ = element("food-barcode-source", in: app)
        let footer = "If you saved it from the product data, check its values against the label."
        let footerText = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", footer, footer)).firstMatch
        XCTAssertTrue(footerText.waitToExist(timeout: 10), "the Barcode section doesn't leave open where the values came from")
        #if os(iOS)
        // All of it shows, not only its first line (issue #417). The label
        // holds the full text either way, so check the height: one line is
        // about 30 pt with its padding, two are about 46.
        waitUntilSettled(footerText)
        XCTAssertGreaterThan(footerText.frame.height, 40, "the Barcode section's footer is cut to one line")
        #endif
        attachScreenshot(named: "Barcode 16 Edit Food with an added barcode", app: app)
        press("food-save", in: app)
        waitUntilGone("food-save", in: app)

        // The food has the barcode: scanning it finds the food.
        #if os(macOS)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        // The whole sheet closes (Product Found would keep its Cancel).
        waitUntilGone("capture-cancel", in: app)
        // One undo takes the barcode off with the rest of the edit.
        app.typeKey("z", modifierFlags: .command)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        _ = element("barcode-found-name", in: app)
        #else
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("barcode-use-sample", in: app)
        _ = element("entry-amount", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "barcode-found-name").firstMatch.exists, "the barcode wasn't found on the food")
        saveAndCloseAddFood(in: app)
        #endif
    }

    /// A barcode another food has is refused in Add Barcode…, with that
    /// food's name, and nothing is added to the form.
    @MainActor
    func testAddBarcodeRefusesOneAnotherFoodHas() {
        let app = launchApp(arguments: stub + ["-seed-own-peanut-butter", "YES"])
        select(section: "foods", title: "Foods", in: app)
        // A second food with the sample barcode, from the product database.
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        replaceFoundText("Smooth Peanut Butter", in: "barcode-found-name", app: app)
        let save = element("barcode-save", in: app)
        XCTAssertTrue(save.wait(for: \.isEnabled, toEqual: true, timeout: 10), "Save is off with a name")
        press("barcode-save", in: app)
        _ = element("food-row-Smooth Peanut Butter", in: app)

        openForEditing(peanutButter, in: app)
        press(addBarcodeButton(in: app))
        press("barcode-use-sample", in: app)
        waitUntilGone("barcode-use-sample", in: app)
        let taken = element("food-barcode-taken", in: app)
        XCTAssertTrue(
            "\(taken.label) \(taken.value ?? "")".contains("Smooth Peanut Butter already has this barcode."),
            "the refusal doesn't name the other food: \(taken.label)"
        )
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "food-barcode").firstMatch.exists, "the refused barcode was added")
        _ = element("food-add-barcode", in: app)
        attachScreenshot(named: "Barcode 16b Edit Food, barcode refused", app: app)
    }

    /// One launch, in stages: Skip and an unknown barcode going to the
    /// photos, an unknown barcode that waits in To Review until it's saved,
    /// scanning a food you already have, and the barcode files' credits.
    /// The first and second stages also correct a barcode, on the photo step
    /// and in the review.
    /// Skip saves nothing, so it runs before the stage that saves the
    /// unknown barcode (after which that barcode finds its food). The
    /// stage whose screenshot shows the Foods list runs on an empty store,
    /// and each stage closes its sheets.
    @MainActor
    func testUnknownBarcodeWaitsInToReviewUntilSaved() {
        let app = launchApp(arguments: stub)
        XCTContext.runActivity(named: "testSkipAndAnUnknownBarcodeBothGoToThePhotos") { _ in
            skipAndAnUnknownBarcodeBothGoToThePhotos(in: app)
        }
        XCTContext.runActivity(named: "testUnknownBarcodeWaitsInToReviewUntilSaved") { _ in
            unknownBarcodeWaitsInToReviewUntilSaved(in: app)
        }
        XCTContext.runActivity(named: "testScanningYourOwnFoodOpensIt") { _ in
            scanningYourOwnFoodOpensIt(in: app)
        }
        XCTContext.runActivity(named: "testFoodDataSourcesCreditsBarcodeSources") { _ in
            foodDataSourcesCreditsBarcodeSources(in: app)
        }
    }

    /// An unknown barcode: both photos, Read Later, and the draft waits in
    /// To Review until it's saved with its barcode.
    @MainActor
    private func unknownBarcodeWaitsInToReviewUntilSaved(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-unknown", in: app)
        _ = element("barcode-unknown-code", in: app)
        attachScreenshot(named: "Barcode 04 Unknown barcode", app: app)
        // Use Sample Photos fills both photos and queues the scan.
        press("capture-use-sample", in: app)

        // The stub reads the juice in the background.
        let row = element("pending-scan-\(juice)", in: app)
        attachScreenshot(named: "Barcode 05 Draft in To Review", app: app)
        open(row)
        XCTAssertEqual(element("food-name", in: app).value as? String, juice)
        #if os(macOS)
        // iOS forms load lower rows lazily.
        _ = element("food-barcode", in: app)
        #endif
        attachScreenshot(named: "Barcode 06 Draft review", app: app)
        // Correcting the barcode in the review: the row shows the new one.
        let edit = app.descendants(matching: .any).matching(identifier: "food-barcode-edit").firstMatch
        #if os(iOS)
        scroll(to: edit, in: app, maxDrags: 10)
        #endif
        XCTAssertTrue(edit.waitToExist(timeout: 15), "no Edit Barcode… in the review")
        press(edit)
        enterBarcode("4006381333931", in: app)
        XCTAssertTrue(barcodeRow(in: app).wait(for: \.[showing: "4006381333931"], toEqual: true, timeout: 10), "the review kept the misread barcode")
        press("food-save", in: app)

        _ = element("food-row-\(juice)", in: app)
        waitUntilGone("pending-scans-header", in: app)

        // The saved food has the corrected barcode, not the misread one.
        openForEditing(juice, in: app)
        XCTAssertTrue(barcodeRow(in: app).wait(for: \.[showing: "4006381333931"], toEqual: true, timeout: 10), "the food was saved with the misread barcode")
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        #else
        press(app.buttons["Cancel"].firstMatch)
        #endif
        waitUntilGone("food-save", in: app)
    }

    /// One launch with the seeded To Review list, in stages: the correction
    /// (Apply, and undo on the Mac), then Quick Look on the pending scans'
    /// photos. Quick Look comes last: closing it relaunches the app on iOS.
    @MainActor
    func testCorrectionAppliesAndUndoes() {
        let app = launchApp(arguments: stub + ["-seed-pending-scans", "YES"])
        XCTContext.runActivity(named: "testCorrectionAppliesAndUndoes") { _ in
            correctionAppliesAndUndoes(in: app)
        }
        XCTContext.runActivity(named: "testPendingScanOpensItsPhotosInQuickLook") { _ in
            pendingScanOpensItsPhotosInQuickLook(in: app)
        }
    }

    /// The seeded To Review list: the correction's values side by side,
    /// Apply in one step, and undo (⌘Z on the Mac, the banner on iOS).
    @MainActor
    private func correctionAppliesAndUndoes(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        let header = element("pending-scans-header", in: app)
        _ = element("pending-scan-Scanned Label", in: app)
        // The seeded almond butter check agrees with its food, so the
        // runner cleared it at launch: only the peanut butter check and
        // the new food need the user (the scan another device is still
        // reading doesn't), and the Foods tab or sidebar row says so.
        waitUntilGone("pending-scan-Label check: Almond Butter", in: app)
        XCTAssertTrue(header.wait(for: \.[showing: "(3)"], toEqual: true, timeout: 10), "To Review lists \(header.label), not the three scans left after clearing")
        assertFoodsBadge(2, in: app)
        attachScreenshot(named: "Barcode 07 To Review states", app: app)

        #if os(macOS)
        // Food > Review Scan… (⇧⌘R) opens the oldest finished scan: the
        // correction.
        app.menuBars.menuBarItems["Food"].click()
        let item = app.menuBars.menuItems["Review Scan…"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Food > Review Scan… missing")
        XCTAssertTrue(item.isEnabled, "Food > Review Scan… is disabled with scans waiting")
        item.click()
        #else
        open(element("pending-scan-Label check: \(peanutButter)", in: app))
        #endif
        // The seeded energy row (600 → 781 kcal) is a large change: flagged,
        // and read to VoiceOver as one sentence with the flag.
        let energy = element("correction-energy", in: app)
        XCTAssertTrue(energy.label.contains("Check the photo"), "the large energy change isn't flagged: \(energy.label)")
        XCTAssertTrue(energy.label.contains("saved 600") && energy.label.contains("scanned 781"), "the energy row doesn’t read as a sentence: \(energy.label)")
        _ = element("correction-close", in: app)
        attachScreenshot(named: "Barcode 08 Correction", app: app)

        // The label didn't read saturated fat (among others): it's listed as
        // kept, with the saved value, not as removed.
        let kept = app.descendants(matching: .any).matching(identifier: "correction-kept-saturatedFat").firstMatch
        #if os(iOS)
        scroll(to: kept, in: element("correction-form", in: app), maxDrags: 8)
        #endif
        XCTAssertTrue(kept.waitToExist(timeout: 15), "no kept row for a nutrient the scan didn’t read")
        XCTAssertFalse("\(kept.label) \(kept.value ?? "")".contains("—"), "a kept nutrient shows no value")
        attachScreenshot(named: "Barcode 14 Correction, kept values", app: app)

        // The label's serving is new to the food, and shows its weight.
        let serving = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "correction-serving-")).firstMatch
        #if os(iOS)
        scroll(to: serving, in: element("correction-form", in: app), maxDrags: 8)
        #endif
        XCTAssertTrue(serving.waitToExist(timeout: 15), "no new serving size")
        XCTAssertTrue("\(serving.label) \(serving.value ?? "")".contains("(32 g)"), "the new serving shows no weight: \(serving.label)")

        // Both outcomes are buttons at the bottom of the form (pinned below
        // it on the Mac). On iOS they're below the kept values, where a lazy
        // form hasn't loaded them yet.
        let apply = app.descendants(matching: .any).matching(identifier: "correction-apply").firstMatch
        #if os(iOS)
        // To the last row, so both buttons are loaded.
        let keep = app.descendants(matching: .any).matching(identifier: "correction-dismiss").firstMatch
        scroll(to: keep, in: element("correction-form", in: app), maxDrags: 8)
        #endif
        XCTAssertTrue(apply.waitToExist(timeout: 15), "no Apply Scanned Label button")
        XCTAssertTrue(apply.isEnabled, "Apply Scanned Label is disabled for a comparable scan")
        #if os(macOS)
        // Pinned below the form, in sight without scrolling.
        XCTAssertTrue(apply.isHittable, "Apply Scanned Label is out of sight on the Mac")
        #endif
        _ = element("correction-dismiss", in: app)
        press("correction-apply", in: app)
        waitUntilGone("pending-scan-Label check: \(peanutButter)", in: app)
        _ = element("food-row-\(peanutButter)", in: app)

        #if os(macOS)
        // One undo brings the correction back, and the old values with it.
        app.typeKey("z", modifierFlags: .command)
        #else
        XCTAssertTrue(element("undo-banner", in: app).wait(for: \.[showing: "Updated \(peanutButter)"], toEqual: true, timeout: 10), "No Updated banner")
        waitForBannerAnimation()
        attachScreenshot(named: "Barcode 17 Label applied, with Undo", app: app)
        press("undo-banner-undo", in: app)
        #endif
        _ = element("pending-scan-Label check: \(peanutButter)", in: app)
    }

    /// A pending scan's photos open in Quick Look from To Review's context
    /// menu (and, on the Mac, with Space), and from the photos pane of its
    /// review, over the form.
    @MainActor
    private func pendingScanOpensItsPhotosInQuickLook(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        let row = element("pending-scan-\(juice)", in: app)

        openContextMenu(of: row)
        press(showPhotosItem(in: app))
        let front = quickLook(titleContaining: "Front", in: app)
        expectQuickLook(front, "Quick Look didn't open on the pending scan's front photo")
        attachFullScreenshot(named: "Photos 6 Pending scan in Quick Look")
        closeQuickLook(front, in: app)
        #if os(iOS)
        // closeQuickLook relaunched the app.
        select(section: "foods", title: "Foods", in: app)
        #endif

        #if os(macOS)
        // Space previews the selected row, as in Finder.
        row.click()
        app.typeKey(.space, modifierFlags: [])
        let spaced = quickLook(titleContaining: "Front", in: app)
        expectQuickLook(spaced, "Space didn't open Quick Look")
        closeQuickLook(spaced, in: app)
        #endif

        // The review's photos pane: tapping the panel opens it on the panel.
        open(row)
        _ = element("food-name", in: app)
        pressToolbarButton("scan-photos", label: "Show Photos", in: app)
        #if os(macOS)
        // The photos sit beside the form without narrowing it.
        let photosPane = element("scan-photos-view", in: app)
        let sheet = app.sheets.firstMatch
        XCTAssertTrue(photosPane.wait(for: \.frame.width, toEqual: 320, timeout: 10), "the photos are \(photosPane.frame.width) wide")
        XCTAssertGreaterThanOrEqual(photosPane.frame.minX - sheet.frame.minX, 460, "the photos narrowed the form")
        attachScreenshot(named: "Photos 7a Review with the photos beside the form", app: app)
        #endif
        press("scan-photo-panel", in: app)
        let panel = quickLook(titleContaining: "Nutrition Panel", in: app)
        expectQuickLook(panel, "Tapping the panel photo didn't open Quick Look on it")
        attachFullScreenshot(named: "Photos 7 Review photo in Quick Look over the form")
    }

    /// To Review, the correction and a found product in dark mode, with
    /// larger text on iOS.
    @MainActor
    func testEvidenceDarkAppearanceScreenshots() {
        #if os(macOS)
        let dark = ["-ui-appearance", "dark"]
        #else
        let dark = ["-ui-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"]
        #endif
        let app = launchApp(arguments: stub + ["-seed-pending-scans", "YES"] + dark)
        select(section: "foods", title: "Foods", in: app)
        _ = element("pending-scan-Label check: \(peanutButter)", in: app)
        attachScreenshot(named: "Barcode 12 To Review, dark", app: app)
        open(element("pending-scan-Label check: \(peanutButter)", in: app))
        _ = element("correction-energy", in: app)
        attachScreenshot(named: "Barcode 13 Correction, dark", app: app)
        press("correction-close", in: app)
        // The photo preview in dark mode, last, so it needn't be closed.
        openContextMenu(of: element("pending-scan-\(juice)", in: app))
        press(showPhotosItem(in: app))
        expectQuickLook(quickLook(titleContaining: "Front", in: app), "Quick Look didn't open")
        attachFullScreenshot(named: "Photos 8 Quick Look, dark")
    }

    /// The barcode files' credits in Food Data Sources: Open Food Facts and
    /// FoodData Central Branded Foods.
    @MainActor
    private func foodDataSourcesCreditsBarcodeSources(in app: XCUIApplication) {
        #if os(macOS)
        app.menuBars.menuBarItems["Help"].click()
        let item = app.menuBars.menuItems["Food Data Sources"]
        XCTAssertTrue(item.waitToExist(timeout: 10), "Help > Food Data Sources missing")
        item.click()
        let window = app.windows["Food Data Sources"].firstMatch
        XCTAssertTrue(window.waitToExist(timeout: 10), "no Food Data Sources window")
        let credit = app.descendants(matching: .any).matching(identifier: "food-data-source-openFoodFacts").firstMatch
        XCTAssertTrue(credit.waitToExist(timeout: 15), "no Open Food Facts credit")
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = "Barcode 09 Food Data Sources (\(Self.platformName))"
        attachment.lifetime = .keepAlways
        add(attachment)

        // The US file's credit is the last section: scroll the window to it.
        let usCredit = app.descendants(matching: .any).matching(identifier: "food-data-source-fdcBranded").firstMatch
        XCTAssertTrue(usCredit.waitToExist(timeout: 15), "no FoodData Central Branded Foods credit")
        let scrollView = window.scrollViews.firstMatch
        for _ in 0..<30 {
            if window.frame.contains(usCredit.frame) { break }
            scrollView.scroll(byDeltaX: 0, deltaY: -200)
        }
        waitUntilSettled(usCredit)
        let usAttachment = XCTAttachment(screenshot: window.screenshot())
        usAttachment.name = "Barcode 16 FDC Branded Foods credit (\(Self.platformName))"
        usAttachment.lifetime = .keepAlways
        add(usAttachment)
        #else
        openSettings("about", in: app)
        let form = element("settings-form", in: app)
        let link = app.descendants(matching: .any)["settings-food-data-sources"].firstMatch
        scroll(to: link, in: form, maxDrags: 10)
        press("settings-food-data-sources", in: app)
        _ = element("food-data-source-cnf", in: app)
        let credit = app.descendants(matching: .any).matching(identifier: "food-data-source-openFoodFacts").firstMatch
        scroll(to: credit, in: app, maxDrags: 20)
        XCTAssertTrue(credit.waitToExist(timeout: 10), "no Open Food Facts credit")
        attachScreenshot(named: "Barcode 09 Food Data Sources", app: app)
        let usCredit = app.descendants(matching: .any).matching(identifier: "food-data-source-fdcBranded").firstMatch
        scroll(to: usCredit, in: app, maxDrags: 20)
        XCTAssertTrue(usCredit.waitToExist(timeout: 10), "no FoodData Central Branded Foods credit")
        attachScreenshot(named: "Barcode 16 FDC Branded Foods credit", app: app)
        #endif
    }

    /// A US device: Fruity Cheerios, which both bundled files have, comes
    /// from FoodData Central Branded Foods, and the saved food's Listed In
    /// row says so. The screenshots are the US hit flow, in order.
    @MainActor
    func testUSBarcodeComesFromFoodDataCentral() {
        let app = launchApp(arguments: stub(region: "US") + [cheeriosArgument, cheeriosCode])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        _ = element("barcode-use-sample", in: app)
        press("barcode-use-sample", in: app)
        let found = element("barcode-found-name", in: app)
        XCTAssertTrue("\(found.label) \(found.value ?? "")".contains(usCheerios), "the sheet didn't find FDC's Fruity Cheerios")
        let source = element("barcode-found-source", in: app)
        XCTAssertTrue("\(source.label) \(source.value ?? "")".contains("FoodData Central Branded Foods"), "found source reads \(source.label)")
        attachScreenshot(named: "Barcode 14 US product found", app: app)
        press("barcode-save", in: app)

        _ = element("food-row-\(usCheerios)", in: app)
        attachScreenshot(named: "Barcode 15 US food saved", app: app)
        openForEditing(usCheerios, in: app)
        #if os(macOS)
        let sourceRow = element("food-barcode-source", in: app)
        reveal(sourceRow)
        #else
        let sourceRow = app.descendants(matching: .any).matching(identifier: "food-barcode-source").firstMatch
        _ = sourceRow.waitToExist(timeout: 2)
        scroll(to: sourceRow, in: app, maxDrags: 10)
        #endif
        XCTAssertTrue(sourceRow.waitToExist(timeout: 10), "no Listed In row")
        let text = "\(sourceRow.label) \(sourceRow.value ?? "")"
        XCTAssertTrue(text.contains("FoodData Central Branded Foods"), "Listed In row reads “\(text)”")
        attachScreenshot(named: "Barcode 17 US food Listed In row", app: app)
    }

    #if os(iOS)
    /// Camera access turned off: the scanner says so and offers Settings,
    /// and a photo of the barcode still works.
    @MainActor
    func testCameraDeniedOffersSettings() { showCameraDenied(appearance: "light") }

    @MainActor
    func testEvidenceCameraDeniedDark() { showCameraDenied(appearance: "dark") }

    @MainActor
    private func showCameraDenied(appearance: String) {
        let app = launchApp(arguments: stub + ["-stub-camera-denied", "YES", "-ui-appearance", appearance])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        _ = element("barcode-camera-denied", in: app)
        _ = element("barcode-open-settings", in: app)
        _ = element("barcode-library", in: app)
        attachScreenshot(named: "Barcode 10 Camera access off, \(appearance)", app: app)
    }

    /// Apple Intelligence off: the barcode still works, the sheet says the
    /// photos will wait, and the scan waits to be filled in by hand.
    @MainActor
    func testAppleIntelligenceOffKeepsThePhotos() {
        let app = launchApp(arguments: stub + ["-stub-apple-intelligence-off", "YES"])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-unknown", in: app)
        let notice = element("capture-intelligence-notice", in: app)
        let text = "\(notice.label) \(notice.value ?? "")"
        XCTAssertTrue(text.contains("can’t be read now. The photos will wait in To Review."), "unexpected notice: \(text)")
        XCTAssertFalse(text.contains("wasn’t read"), "the notice speaks as if a label was read: \(text)")
        attachScreenshot(named: "Barcode 11 Apple Intelligence off", app: app)
        press("capture-use-sample", in: app)

        let row = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "pending-scan-Barcode")).firstMatch
        XCTAssertTrue(row.waitToExist(timeout: 30), "the scan isn't in To Review")
        XCTAssertTrue(row.label.contains("Fill in from the photos"), "unexpected status: \(row.label)")
    }
    #endif

    #if os(macOS)
    /// Scan with Camera… reads the barcode from the Mac camera's live frames
    /// (the stub reports the sample barcode a moment after it appears). The
    /// found product then takes its panel photo from the camera too.
    @MainActor
    func testMacCameraScansAProductLight() { scanProductWithTheMacCamera(appearance: "light") }

    @MainActor
    func testEvidenceMacCameraScansAProductDark() { scanProductWithTheMacCamera(appearance: "dark") }

    @MainActor
    private func scanProductWithTheMacCamera(appearance: String) {
        let app = launchApp(arguments: stub + ["-ui-appearance", appearance])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        _ = element("barcode-scan-camera", in: app)
        _ = element("barcode-choose", in: app)
        _ = element("barcode-choose-photos", in: app)
        attachScreenshot(named: "Barcode Mac 01 Barcode step, \(appearance)", app: app)

        press("barcode-scan-camera", in: app)
        let found = element("barcode-found-name", in: app)
        XCTAssertTrue("\(found.label) \(found.value ?? "")".contains(peanutButter), "the camera didn't find the peanut butter")
        attachScreenshot(named: "Barcode Mac 03 Found, empty panel, \(appearance)", app: app)

        press("barcode-panel-take-photo", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("barcode-panel-photo", in: app)
        attachScreenshot(named: "Barcode Mac 04 Found with panel, \(appearance)", app: app)

        press("barcode-check-label", in: app)
        _ = element("food-row-\(peanutButter)", in: app)
        _ = element("pending-scan-Label check: \(peanutButter)", in: app)
    }

    /// An unknown barcode goes on to empty slots: the camera's view of the
    /// barcode isn't kept as the front photo.
    @MainActor
    func testMacCameraScansAnUnknownBarcode() {
        let app = launchApp(arguments: stub + [cheeriosArgument, "006200000017"])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-scan-camera", in: app)
        _ = element("barcode-unknown-code", in: app)
        _ = element("capture-front-choose-file", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "capture-front-photo").firstMatch.exists, "the barcode's photo became the front photo")

        press("capture-panel-take-photo", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-panel-photo", in: app)
        attachScreenshot(named: "Barcode Mac 05 Unknown barcode with photos", app: app)

        press("capture-read", in: app)
        _ = element("pending-scan-\(juice)", in: app)
    }

    /// Add Food's scan button opens the same sheet, and a found food goes
    /// straight to the entry form.
    @MainActor
    func testMacCameraScansFromAddFood() {
        let app = launchApp(arguments: stub)
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("barcode-scan-camera", in: app)
        _ = element("barcode-found-name", in: app)
        press("barcode-save", in: app)
        _ = element("entry-amount", in: app)
    }

    /// The scanning state while no barcode has been read, Cancel, and the
    /// sheet without a camera.
    @MainActor
    func testMacCameraScanningStateAndNoCamera() {
        showScanningStateAndCancel(appearance: "light")
        showNoCamera(appearance: "light")
    }

    /// The sheet without a camera, in dark mode.
    @MainActor
    func testEvidenceMacNoCameraDark() { showNoCamera(appearance: "dark") }

    @MainActor
    private func showNoCamera(appearance: String) {
        let app = launchApp(arguments: stub + ["-stub-camera-state", "absent", "-ui-appearance", appearance])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        _ = element("barcode-choose", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "barcode-scan-camera").firstMatch.exists, "Scan with Camera… shown without a camera")
        attachScreenshot(named: "Barcode Mac 06 Barcode step without a camera, \(appearance)", app: app)
    }

    /// The scanning state in dark mode.
    @MainActor
    func testEvidenceMacCameraScanningStateDark() {
        showScanningStateAndCancel(appearance: "dark")
    }

    @MainActor
    private func showScanningStateAndCancel(appearance: String) {
        let app = launchApp(arguments: stub + ["-ui-appearance", appearance, "-stub-camera-barcode", "none"])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-scan-camera", in: app)
        _ = element("camera-barcode-scanning", in: app)
        attachScreenshot(named: "Barcode Mac 02 Scanning, \(appearance)", app: app)
        press("camera-cancel", in: app)
        waitUntilGone("camera-barcode-scanning", in: app)
        _ = element("barcode-scan-camera", in: app)
        app.terminate()
    }
    #endif

    // MARK: Scan Food (plan 58)

    /// Foods: a barcode that is already one of the user's foods opens that
    /// food, with nothing more to scan and nothing queued.
    @MainActor
    private func scanningYourOwnFoodOpensIt(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        press("barcode-save", in: app)
        _ = element("food-row-\(peanutButter)", in: app)

        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        // The sheet closes at once, on the food it found.
        waitUntilGone("barcode-use-sample", in: app)
        // Its details show: in the inspector, or pushed on iPhone.
        XCTAssertEqual(displayedText("inspector-title", in: app), peanutButter)
        closeFoodDetail(in: app)
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "food-row-\(peanutButter)").count, 1, "the scan added the food again")
    }

    /// An unknown barcode goes on to the photos, carrying the barcode, and
    /// correcting it there finds the product; Skip goes there with none;
    /// Cancel leaves nothing queued.
    @MainActor
    private func skipAndAnUnknownBarcodeBothGoToThePhotos(in app: XCUIApplication) {
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-unknown", in: app)
        _ = element("barcode-unknown-code", in: app)
        _ = element("capture-use-sample", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "scan-skip").firstMatch.exists, "Skip is shown on the photo step")
        // A wrong digit is refused with the reason; the right code finds the
        // product.
        press("barcode-edit", in: app)
        replaceFoundText("068100084666", in: "barcode-entry-field", app: app)
        press("barcode-entry-use", in: app)
        _ = element("barcode-entry-message", in: app)
        attachScreenshot(named: "Barcode 18 Edit Barcode with a wrong digit", app: app)
        enterBarcode("068100084665", in: app)
        XCTAssertEqual(element("barcode-found-name", in: app).stringValue, peanutButter, "the corrected barcode wasn't looked up")
        _ = element("barcode-edit", in: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "pending-scans-header").firstMatch.exists, "Cancel queued a scan")

        openScanFoodPhotos(in: app)
        _ = element("capture-use-sample", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "barcode-unknown-code").firstMatch.exists, "Skip kept a barcode")
        // Close the photo step: the next stage starts from the list.
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)
    }

    /// Add Food reads right away: Skip, photos, the review, then the
    /// amount. Nothing waits in To Review, and there is no Read Later.
    @MainActor
    func testAddFoodReadsNowAfterSkip() {
        let app = launchApp(arguments: stub)
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("scan-skip", in: app)
        press("capture-use-sample", in: app)
        XCTAssertEqual(element("food-name", in: app).value as? String, juice)
        attachScreenshot(named: "Scan Food Add Food review", app: app)
        press("food-save", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(juice)", in: app)

        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-\(juice)", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "pending-scans-header").firstMatch.exists, "Add Food queued a scan")
    }

    /// A skipped scan whose photo has a barcode keeps it: the review shows
    /// it, and the saved food has it. (`-stub-photo-barcode` makes the stub
    /// find it in every photo.)
    @MainActor
    func testASkippedScansPhotoBarcodeIsSavedOnTheFood() {
        let app = launchApp(arguments: stub + ["-stub-photo-barcode", "006200000017"])
        select(section: "foods", title: "Foods", in: app)
        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        open(element("pending-scan-\(juice)", in: app))
        XCTAssertEqual(element("food-name", in: app).value as? String, juice)
        XCTAssertTrue(digits(of: barcodeRow(in: app)).contains("6200000017"), "the review doesn't show the photo's barcode")
        attachScreenshot(named: "Scan Food photo barcode in the review", app: app)
        press("food-save", in: app)

        openForEditing(juice, in: app)
        XCTAssertTrue(digits(of: barcodeRow(in: app)).contains("6200000017"), "the saved food lost the barcode")
    }

    /// A skipped scan whose photo's barcode belongs to a food you have lists
    /// that food first as a Possible Duplicate, says why, and Save as New
    /// leaves the barcode on the existing food.
    @MainActor
    func testAPhotoBarcodeAnExistingFoodHasListsItFirst() {
        let app = launchApp(arguments: stub + ["-stub-photo-barcode", "068100084665"])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        press("barcode-use-sample", in: app)
        press("barcode-save", in: app)
        _ = element("food-row-\(peanutButter)", in: app)

        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        open(element("pending-scan-\(juice)", in: app))
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "duplicate-row-")).firstMatch
        XCTAssertTrue(first.waitToExist(timeout: 15), "no Possible Duplicate")
        XCTAssertEqual(first.identifier, "duplicate-row-\(peanutButter)", "the food with the barcode isn't first")
        XCTAssertTrue("\(first.label) \(first.value ?? "")".contains("Same barcode"), "no reason: \(first.label)")
        attachScreenshot(named: "Scan Food Possible Duplicate by barcode", app: app)

        press("food-save", in: app)
        _ = element("food-row-\(juice)", in: app)
        #if os(macOS)
        // The new food has no barcode: it stays on the peanut butter.
        element("food-row-\(juice)", in: app).doubleClick()
        _ = element("food-name", in: app)
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "food-barcode").firstMatch.exists, "the new food took the barcode")
        #endif
    }

    /// The barcode step, the found product, the photo step after No Barcode, the
    /// queued scan and Add Food's review, in light (a gate) and dark.
    @MainActor
    func testScanFoodStepsLight() { scanFoodSteps(appearance: "light") }

    @MainActor
    func testEvidenceScanFoodStepsDark() { scanFoodSteps(appearance: "dark") }

    @MainActor
    private func scanFoodSteps(appearance: String) {
        let app = launchApp(arguments: stub + ["-ui-appearance", appearance])
        select(section: "foods", title: "Foods", in: app)
        pressToolbarButton("scan-food", label: "Scan Food", in: app)
        _ = element("scan-skip", in: app)
        attachScreenshot(named: "Scan Food 1 Barcode step with No Barcode, \(appearance)", app: app)
        press("barcode-use-sample", in: app)
        _ = element("barcode-found-name", in: app)
        attachScreenshot(named: "Scan Food 2 Product Found, \(appearance)", app: app)
        press("capture-cancel", in: app)
        waitUntilGone("capture-cancel", in: app)

        openScanFoodPhotos(in: app)
        _ = element("capture-use-sample", in: app)
        attachScreenshot(named: "Scan Food 3 Photo step after No Barcode, \(appearance)", app: app)
        #if os(iOS)
        // The front photo moves on to step 2, where it shows as a row.
        press("capture-camera", in: app)
        press("camera-use-photo", in: app)
        waitUntilGone("camera-use-photo", in: app)
        _ = element("capture-front-row", in: app)
        attachScreenshot(named: "Scan Food 3b Photo step 2 with the front photo, \(appearance)", app: app)
        #endif
        press("capture-use-sample", in: app)
        let row = element("pending-scan-\(juice)", in: app)
        _ = element("pending-scans-header", in: app)
        attachScreenshot(named: "Scan Food 4 Queued in To Review, \(appearance)", app: app)
        open(row)
        _ = element("food-name", in: app)
        press("food-save", in: app)

        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-scan-food", in: app)
        press("scan-skip", in: app)
        press("capture-use-sample", in: app)
        _ = element("food-name", in: app)
        attachScreenshot(named: "Scan Food 5 Add Food reads now, review, \(appearance)", app: app)
    }

    // MARK: Helpers

    /// The found step's nutrition rows for the sample peanut butter: 600
    /// kcal, 46.7 g fat, 20 g carbohydrate and 26.7 g protein per 100 g, so
    /// 90 kcal, 7 g, 3 g and 4 g for its 1 tbsp (15 g) serving.
    @MainActor
    private func assertProductFoundNutrition(in app: XCUIApplication) {
        for (identifier, expected) in [
            ("barcode-found-energy", "90"), ("barcode-found-fat", "7"),
            ("barcode-found-carbohydrate", "3"), ("barcode-found-protein", "4"),
        ] {
            let row = foundRow(identifier, in: app)
            let text = "\(row.label) \(row.value ?? "")"
            XCTAssertTrue(text.contains(expected), "\(identifier) reads \(text), not \(expected)")
            XCTAssertFalse(text.contains("—"), "\(identifier) shows no value")
        }
        let serving = foundRow("barcode-found-serving", in: app)
        XCTAssertTrue("\(serving.label) \(serving.value ?? "")".contains("1 tbsp"), "no Serving row for the label serving")
    }

    /// A row of the found step, scrolled to on iOS: the form loads its rows
    /// lazily, and on iPad the sheet ends above the nutrition's last rows.
    @MainActor
    private func foundRow(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        #if os(iOS)
        let row = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        if !row.waitToExist(timeout: 2) {
            scroll(to: row, in: element("scan-food-form", in: app))
        }
        #endif
        return element(identifier, in: app)
    }

    /// Replaces the open barcode sheet's digits and uses them.
    @MainActor
    private func enterBarcode(_ code: String, in app: XCUIApplication) {
        replaceFoundText(code, in: "barcode-entry-field", app: app)
        press("barcode-entry-use", in: app)
        waitUntilGone("barcode-entry-field", in: app)
    }

    /// Replaces a text field's contents on the found step or in the barcode
    /// sheet.
    @MainActor
    private func replaceFoundText(_ text: String, in identifier: String, app: XCUIApplication) {
        let field = element(identifier, in: app)
        press(field)
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeKey(.delete, modifierFlags: [])
        if !text.isEmpty { field.typeText(text) }
        #else
        // The field is trailing-aligned: tap its end, so the cursor sits
        // after the text the deletes remove.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let current = field.stringValue ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
        #endif
        // An empty field reports its placeholder as its value.
        if !text.isEmpty {
            XCTAssertTrue(field.wait(for: \.stringValue, toEqual: text, timeout: 10), "couldn’t replace \(identifier)")
        }
    }

    /// The stubbed scanner, in Canada unless `region` says otherwise (a
    /// simulator's region follows the host's).
    private func stub(region: String) -> [String] { ["-stub-label-scanner", "YES", "-barcode-region", region] }
    private var stub: [String] { stub(region: "CA") }

    /// Fruity Cheerios: FoodData Central Branded Foods names it "Fruity
    /// Cheerios Cereal", Open Food Facts "Fruity cheerios".
    private let cheeriosArgument = "-sample-barcode"
    private let cheeriosCode = "016000163621"
    private let usCheerios = "Fruity Cheerios Cereal"

    /// Opens a list row: a tap on iOS, a double-click on macOS.
    @MainActor
    private func open(_ row: XCUIElement) {
        #if os(macOS)
        row.doubleClick()
        #else
        row.tap()
        #endif
    }

    /// Edit… from a Foods row's context menu.
    @MainActor
    private func openForEditing(_ name: String, in app: XCUIApplication) {
        let row = element("food-row-\(name)", in: app)
        #if os(macOS)
        row.rightClick()
        let item = app.menuItems.matching(NSPredicate(format: "title == %@", "Edit…")).firstMatch
        #else
        row.press(forDuration: 1)
        let item = app.buttons["Edit…"].firstMatch
        #endif
        XCTAssertTrue(item.waitForExistence(timeout: 10), "Edit… missing for \(name)")
        press(item)
        _ = element("food-name", in: app)
    }

    /// Edit Food's Add Barcode… row, scrolled to on iOS, where the form
    /// loads lower rows lazily.
    @MainActor
    private func addBarcodeButton(in app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any).matching(identifier: "food-add-barcode").firstMatch
        #if os(iOS)
        _ = row.waitToExist(timeout: 2)
        scroll(to: row, in: app.collectionViews.matching(identifier: "food-form").firstMatch)
        #endif
        return row
    }

    /// The food form's Barcode row, scrolled to on iOS, where the form loads
    /// lower rows lazily.
    @MainActor
    private func barcodeRow(in app: XCUIApplication) -> XCUIElement {
        let row = app.descendants(matching: .any).matching(identifier: "food-barcode").firstMatch
        #if os(iOS)
        _ = row.waitToExist(timeout: 2)
        scroll(to: row, in: app, maxDrags: 10)
        #endif
        XCTAssertTrue(row.waitToExist(timeout: 15), "no Barcode row")
        return row
    }

    @MainActor
    private func digits(of element: XCUIElement) -> String {
        "\(element.label) \(element.value ?? "")".filter(\.isNumber)
    }

    @MainActor
    private func assertFoodsBadge(_ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(macOS)
        // The badge is static text in the sidebar row. Its row's identifier
        // is unchanged, so look for the text inside it.
        let row = element("section-foods", in: app, file: file, line: line)
        let text = row.descendants(matching: .staticText).matching(NSPredicate(format: "label == %@ OR value == %@", "\(count)", "\(count)")).firstMatch
        XCTAssertTrue(row.wait(for: \.[showing: "\(count)"], toEqual: true, timeout: 10) || text.waitToExist(timeout: 5), "the Foods row has no badge of \(count)", file: file, line: line)
        #else
        if UIDevice.current.userInterfaceIdiom == .pad {
            // iPad's tab bar draws the badge, but its buttons don't expose
            // it to accessibility (iPadOS 27). The tab's content has it as
            // its value.
            let content = app.otherElements.matching(NSPredicate(format: "value == %@", "\(count)"))
                .containing(.navigationBar, identifier: "Foods").firstMatch
            XCTAssertTrue(content.waitToExist(timeout: 10), "the Foods tab has no badge of \(count)", file: file, line: line)
            return
        }
        // The tab bar button's value carries the badge, for example "2 items".
        let tab = tabButton("Foods", in: app)
        XCTAssertTrue(tab.wait(for: \.[showing: "\(count)"], toEqual: true, timeout: 10), "the Foods tab has no badge of \(count): \(tab.label) \(String(describing: tab.value))", file: file, line: line)
        #endif
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(found.waitToDisappear(timeout: 30), "\(identifier) still shown", file: file, line: line)
    }
}
