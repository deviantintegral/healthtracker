import XCTest
#if os(macOS)
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#endif

/// Recipes with seeded foods (`-seed-recipes`): lentils, crushed tomatoes,
/// spaghetti and olive oil, a tomato lentil soup logged for yesterday's
/// dinner, and a taco seasoning whose cumin was deleted. Builds a recipe,
/// nests it in a second one, checks the loop rule, logs the outer recipe,
/// then edits an ingredient: the recipes change and Today doesn't. On macOS
/// it uses File > New Recipe, ⇧⌘N and undo. The soup has a dish photo and
/// 4 stars; another flow adds, rates, clears and removes a photo.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from these screenshots in order.
final class RecipeTests: XCTestCase {
    private let sauce = "Lentil sauce"
    private let pasta = "Lentil spaghetti"
    #if os(macOS)
    /// The Mac editor's photo slot (`PhotoSlotSection`): its image, and the
    /// Choose File… button it shows only while empty.
    private let photoID = "recipe-photo-photo"
    private let emptyPhotoID = "recipe-photo-choose-file"
    #else
    private let photoID = "recipe-photo"
    private let emptyPhotoID = "recipe-photo-empty"
    #endif

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(appearance: String, seed: String = "-seed-recipes") -> XCUIApplication {
        launchApp(arguments: [seed, "YES", "-ui-appearance", appearance])
    }

    @MainActor
    func testBuildNestedRecipesLogAndRecalculate() {
        // UIKit's animations off (iOS): saving Edit Food on Foods, then
        // switching tabs, stalled for 60 s on CI's iPhones with them on
        // (#288).
        let app = launchApp(arguments: ["-seed-recipes", "YES", "-ui-appearance", "light", "-ui-animations", "NO"])
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(displayedText("food-row-Tomato lentil soup", in: app).contains("Recipe · 3 servings · 150 kcal per serving"))
        attachScreenshot(named: "Recipes 01 Foods with recipes", app: app)

        // A recipe that kept a deleted ingredient.
        openForEditing("Taco seasoning", app: app)
        _ = scrolled(to: "recipe-ingredient-Ground cumin", in: app)
        attachScreenshot(named: "Recipes 02 Recipe with a deleted ingredient", app: app)
        cancelSheet(app)

        // 1. Lentil sauce: 1 cup of lentils and ½ cup of tomatoes, added in
        // one visit to the picker. It starts at 1 serving, so it can be
        // saved as soon as it has a name and an ingredient. Clearing the
        // servings says what's missing; at 2 servings it's (230 + 50) ÷ 2 =
        // 140 kcal per serving.
        openNewRecipe(app, viaShortcut: true)
        attachScreenshot(named: "Recipes 03 New recipe", app: app)
        let nameField = element("recipe-name", in: app)
        XCTAssertTrue(nameField.isHittable, "New Recipe doesn't open on its name")
        XCTAssertLessThan(nameField.frame.minY, element("recipe-servings", in: app).frame.minY, "the name isn't first")
        XCTAssertEqual(element("recipe-servings", in: app).stringValue, "1")
        XCTAssertFalse(exists("recipe-needs-name", in: app), "New Recipe opens on a warning")
        XCTAssertFalse(element("recipe-save", in: app).isEnabled)
        addIngredients(["Lentils, cooked", "Crushed tomatoes"], app: app, screenshot: "Recipes 04 Ingredient picker")
        _ = scrolled(to: "recipe-needs-name", in: app, above: true)
        XCTAssertFalse(element("recipe-save", in: app).isEnabled, "Save is enabled without a name")
        typeName(sauce, app: app)
        XCTAssertTrue(element("recipe-save", in: app).wait(for: \.isEnabled, toEqual: true, timeout: 10), "Save is disabled with a name, 1 serving and ingredients")
        XCTAssertFalse(exists("recipe-needs-name", in: app), "the name is still asked for")
        clearText(in: "recipe-servings", app: app, save: "recipe-save")
        XCTAssertTrue(displayedText("recipe-needs-servings", in: app).contains("how many servings"))
        XCTAssertFalse(element("recipe-save", in: app).isEnabled, "Save is enabled without servings")
        attachScreenshot(named: "Recipes 04b Servings missing", app: app)
        #if os(macOS)
        // The footer that came in didn't take the field's focus.
        app.typeText("2")
        #else
        type("2", into: "recipe-servings", in: app)
        #endif
        XCTAssertEqual(energyPerServing(app), "140 kcal")
        assertOrder(["recipe-servings", "recipe-ingredient-Crushed tomatoes", "recipe-energy-per-serving", emptyPhotoID, "recipe-method", "recipe-source"], app: app)
        _ = scrolled(to: "recipe-energy-per-serving", in: app, above: true)
        attachScreenshot(named: "Recipes 05 Lentil sauce", app: app)
        press("recipe-save", in: app)
        XCTAssertTrue(displayedText("food-row-\(sauce)", in: app).contains("140 kcal per serving"))

        // 2. Lentil spaghetti: a cup of spaghetti and a serving of the sauce,
        // 1 serving: 220 + 140 = 360 kcal.
        openNewRecipe(app, viaShortcut: false)
        typeName(pasta, app: app)
        addIngredients(["Spaghetti, cooked", sauce], app: app)
        XCTAssertEqual(energyPerServing(app), "360 kcal")
        attachScreenshot(named: "Recipes 06 Nested recipe", app: app)
        press("recipe-save", in: app)
        XCTAssertTrue(displayedText("food-row-\(pasta)", in: app).contains("360 kcal per serving"))

        // 3. The sauce can't take the spaghetti (which contains it) or
        // itself. Adding olive oil makes it (230 + 50 + 120) ÷ 2 = 200, and
        // the spaghetti 220 + 200 = 420.
        openForEditing(sauce, app: app)
        press(scrolled(to: "recipe-add-ingredient", in: app))
        _ = element("ingredient-food-Olive oil", in: app)
        XCTAssertFalse(app.descendants(matching: .any)["ingredient-food-\(pasta)"].exists, "the picker offers a recipe that contains this one")
        XCTAssertFalse(app.descendants(matching: .any)["ingredient-food-\(sauce)"].exists, "the picker offers the recipe itself")
        attachScreenshot(named: "Recipes 07 Picker without loops", app: app)
        press("ingredient-food-Olive oil", in: app)
        press("entry-save", in: app)
        press("ingredient-picker-done", in: app)
        XCTAssertEqual(energyPerServing(app), "200 kcal")
        press("recipe-save", in: app)
        XCTAssertTrue(waitForText("420 kcal per serving", in: "food-row-\(pasta)", app: app), "the nested recipe wasn't recalculated")

        // 4. Log a serving of the spaghetti into today's empty Lunch, which
        // saves the meal with it: Today's food is 420 kcal.
        select(section: "log", title: "Log", in: app)
        press("empty-meal-add-Lunch", in: app)
        press("entry-food-\(pasta)", in: app)
        _ = element("entry-amount", in: app)
        saveAndCloseAddFood(in: app)
        _ = element("entry-row-\(pasta)", in: app)
        attachScreenshot(named: "Recipes 08 Log with a recipe portion", app: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(shownValue("today-food", app: app), "\u{2212}420 kcal")

        // 5. The tomatoes turn out to be 70 kcal per ½ cup. Both recipes
        // change: the sauce to 210, the spaghetti to 430. Today doesn't.
        select(section: "foods", title: "Foods", in: app)
        openForEditing("Crushed tomatoes", app: app)
        replaceText(with: "70", in: "food-energy", app: app)
        press("food-save", in: app)
        XCTAssertTrue(waitForText("430 kcal per serving", in: "food-row-\(pasta)", app: app), "editing an ingredient didn't reach the nested recipe")
        XCTAssertTrue(displayedText("food-row-\(sauce)", in: app).contains("210 kcal per serving"))
        attachScreenshot(named: "Recipes 09 Recipes after an ingredient edit", app: app)
        select(section: "today", title: "Today", in: app)
        XCTAssertEqual(shownValue("today-food", app: app), "\u{2212}420 kcal")

        #if os(macOS)
        // One undo reverts the edit and its whole recalculation chain.
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-\(pasta)", in: app)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("420 kcal per serving", in: "food-row-\(pasta)", app: app), "undo didn't revert the recalculation")
        XCTAssertTrue(displayedText("food-row-\(sauce)", in: app).contains("200 kcal per serving"))
        #endif
    }

    /// A recipe's photo and rating: add a photo (the stub camera on iPhone
    /// and iPad, a file on the Mac), rate it, save, and see both in Foods.
    /// Undo takes the save back on the Mac. Then clear the rating and remove
    /// the photo.
    @MainActor
    func testRecipePhotoAndRating() throws {
        #if os(macOS)
        let photoFile = try writePhotoFixture()
        #endif
        let app = launchApp(arguments: ["-seed-recipes", "YES", "-stub-label-scanner", "YES", "-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)
        // The seeded soup has a photo and 4 stars.
        XCTAssertTrue(displayedText("food-row-Tomato lentil soup", in: app).contains("Rated 4 of 5"))
        let soupPhoto = element("food-thumbnail-Tomato lentil soup", in: app)
        XCTAssertEqual(soupPhoto.label, "Recipe photo")

        let seasoning = "Taco seasoning"
        openForEditing(seasoning, app: app)
        _ = shown(emptyPhotoID, in: app)
        assertRating(app, "Not rated")
        attachScreenshot(named: "Recipes 15 Recipe without a photo", app: app)

        #if os(macOS)
        press("recipe-photo-choose-file", in: app)
        choose(photoFile, in: app)
        #else
        press("recipe-photo-camera", in: app)
        press("camera-use-photo", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "camera-use-photo").firstMatch.waitToDisappear(timeout: 30),
            "the camera didn't close"
        )
        #endif
        _ = element(photoID, in: app)

        // Tapping a star rates; tapping it again clears the rating.
        tapStar(4, app: app)
        assertRating(app, "4 of 5 stars")
        tapStar(4, app: app)
        assertRating(app, "Not rated")
        tapStar(3, app: app)
        assertRating(app, "3 of 5 stars")
        attachScreenshot(named: "Recipes 16 Recipe with photo and rating", app: app)

        press("recipe-save", in: app)
        XCTAssertTrue(waitForText("Rated 3 of 5", in: "food-row-\(seasoning)", app: app), "the row doesn't show the rating")
        _ = element("food-thumbnail-\(seasoning)", in: app)
        attachScreenshot(named: "Recipes 17 Foods with a rated recipe", app: app)

        #if os(macOS)
        // One undo takes back the photo and the rating together.
        app.typeKey("z", modifierFlags: .command)
        let thumbnail = app.descendants(matching: .any).matching(identifier: "food-thumbnail-\(seasoning)").firstMatch
        XCTAssertTrue(thumbnail.waitToDisappear(timeout: 10), "undo didn't remove the photo")
        XCTAssertFalse(displayedText("food-row-\(seasoning)", in: app).contains("Rated"), "undo didn't clear the rating")
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertTrue(waitForText("Rated 3 of 5", in: "food-row-\(seasoning)", app: app), "redo didn't restore the rating")
        _ = element("food-thumbnail-\(seasoning)", in: app)
        #endif

        // Clear the rating and remove the photo.
        openForEditing(seasoning, app: app)
        assertRating(app, "3 of 5 stars")
        tapStar(3, app: app)
        press("recipe-photo-remove", in: app)
        _ = element(emptyPhotoID, in: app)
        press("recipe-save", in: app)
        let gone = app.descendants(matching: .any).matching(identifier: "food-thumbnail-\(seasoning)").firstMatch
        XCTAssertTrue(gone.waitToDisappear(timeout: 10), "the photo wasn't removed")
        XCTAssertFalse(displayedText("food-row-\(seasoning)", in: app).contains("Rated"), "the rating wasn't cleared")
    }

    #if os(iOS)
    /// The photo, the stars and the Foods row at a larger Dynamic Type size,
    /// for the PR's evidence.
    @MainActor
    func testEvidencePhotoAndRatingWithLargerText() {
        let app = launchApp(arguments: ["-seed-recipes", "YES", "-ui-appearance", "light", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"])
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(displayedText("food-row-Tomato lentil soup", in: app).contains("Rated 4 of 5"))
        attachScreenshot(named: "Recipes 18 Foods with a rated recipe, larger text", app: app)
        openForEditing("Tomato lentil soup", app: app)
        _ = shown("recipe-rating", in: app)
        assertRating(app, "4 of 5 stars")
        attachScreenshot(named: "Recipes 19 Recipe with photo and rating, larger text", app: app)
    }
    #endif

    /// Overnight oats (`-seed-stale-recipe`) keeps 80 g of oats whose new
    /// label has no weight, so Foods names the oats until the amount is
    /// fixed in the recipe editor. Removing the chia seeds' serving weight
    /// in Edit Food flags the recipe again without a relaunch; on macOS
    /// undo clears it. A separate seed keeps the other recipe tests' Foods
    /// list short enough to fit an iPhone screen.
    @MainActor
    func testStaleIngredientIsFlaggedUntilFixed() {
        let oats = "food-row-Overnight oats"
        let app = launch(appearance: "light", seed: "-seed-stale-recipe")
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(waitForText("Check amount: Rolled oats", in: oats, app: app), "the stale ingredient isn't flagged")
        attachScreenshot(named: "Recipes 10 Foods with a stale ingredient", app: app)

        // The editor marks the same ingredient. Its amount form starts from
        // the one unit the new label offers: 1 packet.
        openForEditing("Overnight oats", app: app)
        XCTAssertTrue(displayedText("recipe-ingredient-Rolled oats", in: app).contains("can’t be converted"))
        attachScreenshot(named: "Recipes 11 Stale ingredient in the editor", app: app)
        press("recipe-ingredient-Rolled oats", in: app)
        _ = element("entry-amount", in: app)
        press("entry-save", in: app)
        XCTAssertTrue(waitForText("1 packet", in: "recipe-ingredient-Rolled oats", app: app), "the amount didn't change")
        attachScreenshot(named: "Recipes 12 Stale ingredient fixed in the editor", app: app)
        press("recipe-save", in: app)
        XCTAssertTrue(waitForText("Check amount", in: oats, app: app, absent: true), "fixing the amount didn't clear the flag")
        attachScreenshot(named: "Recipes 13 Foods after the fix", app: app)

        // The chia seeds' serving loses its weight, so the recipe's 24 g
        // of chia no longer converts.
        openForEditing("Chia seeds", app: app)
        clearText(in: "food-serving-grams", app: app)
        press("food-save", in: app)
        XCTAssertTrue(waitForText("Check amount: Chia seeds", in: oats, app: app), "a label edit didn't flag the recipe")
        attachScreenshot(named: "Recipes 14 Flagged after a label edit", app: app)

        #if os(macOS)
        // Undo restores the weight, and the flag goes.
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(waitForText("Check amount", in: oats, app: app, absent: true), "undo didn't clear the flag")
        #endif
    }

    /// The flagged recipe in dark mode, for the PR's evidence.
    @MainActor
    func testEvidenceStaleIngredientDarkModeScreenshots() {
        let app = launch(appearance: "dark", seed: "-seed-stale-recipe")
        select(section: "foods", title: "Foods", in: app)
        XCTAssertTrue(waitForText("Check amount: Rolled oats", in: "food-row-Overnight oats", app: app))
        attachScreenshot(named: "Dark Foods with a stale ingredient", app: app)
        openForEditing("Overnight oats", app: app)
        _ = element("recipe-ingredient-Rolled oats", in: app)
        attachScreenshot(named: "Dark stale ingredient in the editor", app: app)
    }

    /// The recipe screens in dark mode, for the PR's evidence.
    @MainActor
    func testEvidenceDarkModeScreenshots() {
        let app = launch(appearance: "dark")
        select(section: "foods", title: "Foods", in: app)
        _ = element("food-row-Tomato lentil soup", in: app)
        attachScreenshot(named: "Dark Foods with recipes", app: app)

        openForEditing("Tomato lentil soup", app: app)
        _ = scrolled(to: "recipe-energy-per-serving", in: app)
        attachScreenshot(named: "Dark recipe editor", app: app)
        _ = shown(photoID, in: app)
        attachScreenshot(named: "Dark recipe with photo and rating", app: app)
        cancelSheet(app)

        openForEditing("Taco seasoning", app: app)
        _ = scrolled(to: "recipe-ingredient-Ground cumin", in: app)
        attachScreenshot(named: "Dark recipe with a deleted ingredient", app: app)
        _ = shown(emptyPhotoID, in: app)
        attachScreenshot(named: "Dark recipe without a photo", app: app)
        cancelSheet(app)

                select(section: "log", title: "Log", in: app)
        previousDay(app)
        _ = element("entry-row-Tomato lentil soup", in: app)
        attachScreenshot(named: "Dark Log with a recipe portion", app: app)
    }

    /// Building a recipe, light and dark, for the PR's evidence: New Recipe,
    /// what's still missing, and the picker with brands (the duplicate
    /// foods' seed) and the foods added so far.
    @MainActor
    func testEvidenceBuildARecipe() {
        let app = launchApp(arguments: ["-seed-recipes", "YES", "-seed-duplicate-foods", "YES", "-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)
        for appearance in ["light", "dark"] {
            setAppearance(appearance, in: app)
            captureBuildingARecipe(app, name: "Build a recipe, \(appearance)")
        }
    }

    #if os(iOS)
    /// The same at an accessibility text size.
    @MainActor
    func testEvidenceBuildARecipeWithAccessibilityText() {
        let app = launchApp(arguments: [
            "-seed-recipes", "YES", "-seed-duplicate-foods", "YES", "-ui-appearance", "light",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ])
        select(section: "foods", title: "Foods", in: app)
        captureBuildingARecipe(app, name: "Build a recipe, accessibility text")
    }
    #endif

    // MARK: Helpers

    /// Screenshots of a new recipe, the picker as foods are added, a search
    /// that finds nothing, the reasons Save is disabled, and the finished
    /// recipe, which is then discarded.
    @MainActor
    private func captureBuildingARecipe(_ app: XCUIApplication, name: String) {
        openNewRecipe(app, viaShortcut: false)
        attachScreenshot(named: "\(name) 1 New recipe", app: app)
        press(scrolled(to: "recipe-add-ingredient", in: app))
        for food in ["Cheerios", "Crushed tomatoes"] {
            let row = element("ingredient-food-\(food)", in: app)
            #if os(iOS)
            scroll(to: row, in: app)
            #endif
            press(row)
            press("entry-save", in: app)
            XCTAssertTrue(waitForText("Added", in: "ingredient-food-\(food)", app: app), "\(food) isn't marked as added")
        }
        attachScreenshot(named: "\(name) 2 Picker after two foods", app: app)
        // The Foods list behind the sheet has a search field too.
        let search = app.searchFields.matching(NSPredicate(format: "placeholderValue == %@", "Search Foods")).firstMatch
        XCTAssertTrue(search.waitToExist(timeout: 10), "the picker has no search field")
        press(search)
        search.typeText("zzz")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "No Results", "No Results")).firstMatch.waitToExist(timeout: 10))
        attachScreenshot(named: "\(name) 3 Picker with no results", app: app)
        endSearch(in: app)
        press("ingredient-picker-done", in: app)
        clearText(in: "recipe-servings", app: app, save: "recipe-save")
        _ = element("recipe-needs-servings", in: app)
        attachScreenshot(named: "\(name) 4 Name and servings missing", app: app)
        type("4", into: "recipe-servings", in: app)
        typeName("Crunchy tomato bowl", app: app)
        _ = scrolled(to: "recipe-energy-per-serving", in: app)
        attachScreenshot(named: "\(name) 5 Ready to save", app: app)
        cancelSheet(app, discarding: true)
    }

    /// Checks that each element of the editor's form is below the one
    /// before it.
    @MainActor
    private func assertOrder(_ identifiers: [String], app: XCUIApplication) {
        var above = scrolled(to: identifiers[0], in: app, above: true)
        for identifier in identifiers.dropFirst() {
            let next = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
            if next.exists {
                XCTAssertLessThan(above.frame.minY, next.frame.minY, "\(identifier) is too high in the form")
            }
            // iOS loads rows as they come into view, so one not loaded yet
            // is below only if scrolling down finds it, as this does.
            above = scrolled(to: identifier, in: app)
        }
    }

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    /// The element, scrolled into view on every platform: for a screenshot,
    /// or a press at a position in it. `scrolled` leaves the scrolling to
    /// `press` on macOS.
    @MainActor
    private func shown(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        let target = scrolled(to: identifier, in: app)
        #if os(macOS)
        // `reveal` leaves alone a row that is wholly outside the sheet.
        let sheet = app.sheets.firstMatch
        for _ in 0..<10 {
            if sheet.frame.intersects(target.frame) { break }
            sheet.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: target.frame.minY > sheet.frame.maxY ? -200 : 200)
        }
        reveal(target)
        #endif
        return target
    }

    /// Taps the editor's star for `stars`. The rating is one accessibility
    /// element (adjustable for VoiceOver), so its stars are tapped by
    /// position: five equal stars across its frame.
    @MainActor
    private func tapStar(_ stars: Int, app: XCUIApplication) {
        let rating = shown("recipe-rating", in: app)
        waitUntilSettled(rating)
        let star = rating.coordinate(withNormalizedOffset: CGVector(dx: (Double(stars) - 0.5) / 5, dy: 0.5))
        #if os(macOS)
        star.click()
        #else
        star.tap()
        #endif
    }

    /// What VoiceOver reads for the editor's rating. Checked on iPhone and
    /// iPad only: macOS doesn't give XCUITest the value of a SwiftUI
    /// element that isn't a control, so the Mac checks the saved rating in
    /// Foods instead.
    @MainActor
    private func assertRating(_ app: XCUIApplication, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        _ = scrolled(to: "recipe-rating", in: app)
        XCTAssertEqual(displayedText("recipe-rating", in: app), expected, file: file, line: line)
        #endif
    }

    #if os(macOS)
    /// A PNG to choose as the recipe's photo.
    private func writePhotoFixture() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("recipe-photo-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("dish.png")
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 320, height: 240, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 0.62, green: 0.42, blue: 0.26, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        context.setFillColor(red: 0.85, green: 0.35, blue: 0.15, alpha: 1)
        context.fillEllipse(in: CGRect(x: 70, y: 30, width: 180, height: 180))
        let image = try XCTUnwrap(context.makeImage())
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }
    #endif

    /// ⇧⌘N or File > New Recipe on macOS; the Foods toolbar on iOS.
    @MainActor
    private func openNewRecipe(_ app: XCUIApplication, viaShortcut: Bool) {
        #if os(macOS)
        if viaShortcut {
            app.typeKey("n", modifierFlags: [.command, .shift])
        } else {
            app.menuBars.menuBarItems["File"].click()
            let item = app.menuBars.menuItems["New Recipe"]
            XCTAssertTrue(item.waitForExistence(timeout: 10), "File > New Recipe missing")
            item.click()
        }
        #else
        pressToolbarButton("add-recipe", label: "New Recipe", in: app)
        #endif
        _ = element("recipe-name", in: app)
    }

    /// Adds one of each food's first serving size, in one visit to the
    /// picker, which comes back marked after each amount.
    @MainActor
    private func addIngredients(_ names: [String], app: XCUIApplication, screenshot: String? = nil) {
        press(scrolled(to: "recipe-add-ingredient", in: app))
        for name in names {
            press("ingredient-food-\(name)", in: app)
            _ = element("entry-amount", in: app)
            press("entry-save", in: app)
            XCTAssertTrue(waitForText("Added", in: "ingredient-food-\(name)", app: app), "the picker doesn't show \(name) as added")
        }
        if let screenshot {
            attachScreenshot(named: screenshot, app: app)
        }
        press("ingredient-picker-done", in: app)
        for name in names {
            _ = scrolled(to: "recipe-ingredient-\(name)", in: app)
        }
    }

    /// Edit… from a Foods row's context menu.
    @MainActor
    private func openForEditing(_ name: String, app: XCUIApplication) {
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
    }

    /// Types the recipe's name. On iOS it ends with Return, which closes
    /// the keyboard: on iPad the keyboard pushes the sheet up, and a tap
    /// meant for the form can land outside the sheet and dismiss it.
    @MainActor
    private func typeName(_ name: String, app: XCUIApplication) {
        let field = scrolled(to: "recipe-name", in: app, above: true).identifier
        #if os(macOS)
        type(name, into: field, in: app)
        #else
        type(name + "\n", into: field, in: app)
        #endif
    }

    /// The editor's energy per serving, scrolled into view.
    @MainActor
    private func energyPerServing(_ app: XCUIApplication) -> String {
        _ = scrolled(to: "recipe-energy-per-serving", in: app)
        return shownValue("recipe-energy-per-serving", app: app)
    }

    /// A `LabeledContent` value's text. iOS reads the row's label with it
    /// ("Energy, 140 kcal"), so keep what follows the last ", " (numbers
    /// group with a comma but no space, as in "1,850 kcal").
    @MainActor
    private func shownValue(_ identifier: String, app: XCUIApplication) -> String {
        let text = displayedText(identifier, in: app)
        guard let range = text.range(of: ", ", options: .backwards) else { return text }
        return String(text[range.upperBound...])
    }

    /// The element, after scrolling the sheet's form on iOS until it's
    /// below the sheet's navigation bar and can be tapped. A form loads its
    /// rows lazily, and an iPad sheet is short, so rows aren't there until
    /// scrolled to, and rows scrolled well past are unloaded again. A row
    /// that isn't loaded can't say where it is, so pass `above` for one an
    /// earlier scroll may have left above the sheet (the details, above
    /// the ingredients). `save` is the sheet's Save button. macOS scrolls
    /// in `press` (`reveal`).
    @MainActor
    private func scrolled(
        to identifier: String,
        in app: XCUIApplication,
        save saveIdentifier: String = "recipe-save",
        above: Bool = false
    ) -> XCUIElement {
        #if os(iOS)
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        // Drag from inside the form, below the sheet's Save button, which
        // stays in the navigation bar. Rows scroll under that bar, where
        // they're still hittable to XCUITest but a tap reaches the bar, so
        // the row must be below it.
        let save = element(saveIdentifier, in: app)
        let barBottom = save.frame.maxY + 16
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let lower = origin.withOffset(CGVector(dx: save.frame.minX - 150, dy: save.frame.maxY + 360))
        let upper = origin.withOffset(CGVector(dx: save.frame.minX - 150, dy: save.frame.maxY + 80))
        for _ in 0..<8 {
            if target.exists && target.isHittable && target.frame.minY >= barBottom { break }
            let up = target.exists ? target.frame.minY < barBottom : above
            // Slow, held drags don't fling, so each moves the form by the
            // drag's length and leaves it still.
            if up {
                upper.press(forDuration: 0.05, thenDragTo: lower, withVelocity: .slow, thenHoldForDuration: 0.2)
            } else {
                lower.press(forDuration: 0.05, thenDragTo: upper, withVelocity: .slow, thenHoldForDuration: 0.2)
            }
        }
        waitUntilSettled(target)
        #endif
        return element(identifier, in: app)
    }

    /// Cancel. `discarding`: the editor holds unsaved work (an import, or
    /// an edit), so Cancel asks first and the test discards it.
    @MainActor
    private func cancelSheet(_ app: XCUIApplication, discarding: Bool = false) {
        #if os(macOS)
        app.typeKey(.escape, modifierFlags: [])
        if discarding { discardChanges(app) }
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 30), "the sheet didn't close")
        #else
        let cancel = app.navigationBars.buttons["Cancel"].firstMatch
        press(cancel)
        if discarding { discardChanges(app) }
        // Wait out the sheet's dismissal: a tap while it slides away (on a
        // tab, say) is lost.
        XCTAssertTrue(cancel.waitToDisappear(timeout: 10), "the sheet didn't close")
        #endif
    }

    /// Answers Cancel's "Discard …?" question (plan 72) with Discard
    /// Changes.
    @MainActor
    private func discardChanges(_ app: XCUIApplication) {
        let discard = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "discard-changes", "Discard Changes")).firstMatch
        XCTAssertTrue(discard.waitToExist(timeout: 10), "Cancel didn't ask before discarding")
        press(discard)
    }

    @MainActor
    private func previousDay(_ app: XCUIApplication) {
        #if os(macOS)
        app.typeKey("[", modifierFlags: .command)
        #else
        press(app.buttons["Previous Day"].firstMatch)
        #endif
    }

    /// Replaces a number field's contents in the food form.
    @MainActor
    private func replaceText(with text: String, in identifier: String, app: XCUIApplication) {
        let field = scrolled(to: identifier, in: app, save: "food-save")
        press(field)
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeText(text)
        #else
        // A tap doesn't reliably put the cursor at the end, so select the
        // number with a double tap and type over it, until it reads right.
        // typeText can return before the field shows the last keystrokes,
        // so wait for the text before typing again: retyping after a stale
        // read appended the number ("707070").
        for _ in 0..<3 {
            if field.stringValue == text { break }
            field.doubleTap()
            field.typeText(text)
            _ = field.wait(for: \.stringValue, toEqual: text, timeout: 5)
        }
        XCTAssertEqual(field.stringValue, text, "couldn't replace \(identifier)")
        #endif
    }

    /// Clears a number field in the food form, or the form whose Save is
    /// `save`.
    @MainActor
    private func clearText(in identifier: String, app: XCUIApplication, save: String = "food-save") {
        let field = scrolled(to: identifier, in: app, save: save, above: save == "recipe-save")
        #if os(iOS)
        // At an accessibility text size the element is the label above the
        // number, and only the number takes the focus.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.8)).tap()
        #else
        press(field)
        #endif
        let original = field.value as? String
        #if os(macOS)
        app.typeKey("a", modifierFlags: .command)
        field.typeKey(.delete, modifierFlags: [])
        #else
        // Select the number with a double tap and delete it, until it's gone.
        // Wait for the delete to show before trying again, as above.
        for _ in 0..<3 {
            if field.stringValue != original { break }
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.8)).doubleTap()
            field.typeText(XCUIKeyboardKey.delete.rawValue)
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", original ?? ""), object: field)
            _ = XCTWaiter().wait(for: [changed], timeout: 5)
        }
        #endif
        XCTAssertNotEqual(field.value as? String, original, "couldn't clear \(identifier)")
    }

    /// Waits until the element's text contains `text`, or with `absent`,
    /// until it doesn't.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, timeout: TimeInterval = 10, absent: Bool = false) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if displayedText(identifier, in: app).contains(text) != absent { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }
}
