import XCTest

/// The food form typed in by hand (plan 73): moving between fields from the
/// keyboard, More Nutrients, the Energy caution, and New Food's "You already
/// have…".
///
/// Launched with `-seed-duplicate-foods YES` (see `UITestSeed` in the app),
/// whose library has Plain Greek Yogurt by Oikos: 130 kcal and 23 g of
/// protein per 175 g.
final class FoodFormTests: XCTestCase {
    private let yogurt = "Plain Greek Yogurt"
    private let kefir = "Mango Kefir"
    /// Several lines. The Mac's wraps, as Return saves there.
    #if os(macOS)
    private let note = "Bought at the market on Saturday. Keep in the fridge once opened, and use within five days of opening it. Good with honey."
    #else
    private let note = "Bought at the market on Saturday.\nKeep in the fridge once opened.\nUse within five days."
    #endif

    override func setUp() {
        continueAfterFailure = false
    }

    /// One launch, in stages: each opens the form and leaves Foods showing.
    @MainActor
    func testTypingAFoodByHand() {
        let app = launchApp(arguments: ["-seed-duplicate-foods", "YES"])
        select(section: "foods", title: "Foods", in: app)
        #if os(macOS)
        XCTContext.runActivity(named: "typingKeepsTheFocusAsRowsComeAndGo") { _ in
            typingKeepsTheFocusAsRowsComeAndGo(in: app)
        }
        #endif
        XCTContext.runActivity(named: "showFoodGoesToTheFoodYouHave") { _ in
            showFoodGoesToTheFoodYouHave(in: app)
        }
        XCTContext.runActivity(named: "nextWalksTheForm") { _ in
            nextWalksTheForm(in: app)
        }
        XCTContext.runActivity(named: "moreNutrientsOpensForAValue") { _ in
            moreNutrientsOpensForAValue(in: app)
        }
    }

    #if os(macOS)
    /// "You already have…" and the Energy caution coming or going doesn't
    /// take the keyboard focus from the field being typed in, above or below
    /// them (issue #365 was the scan review's version). Cancels the form.
    @MainActor
    private func typingKeepsTheFocusAsRowsComeAndGo(in app: XCUIApplication) {
        openNewFood(in: app)
        let match = found("new-food-duplicate", in: app)
        let caution = found("food-energy-caution", in: app)

        /// Replaces the field's text with `start`, waits for `row` to appear
        /// or go away, then types `rest` without clicking the field again.
        func type(_ start: String, then rest: String, into identifier: String, until row: XCUIElement, isShown: Bool) {
            let field = element(identifier, in: app)
            press(field)
            app.typeKey("a", modifierFlags: .command)
            if start.isEmpty {
                app.typeKey(.delete, modifierFlags: [])
            } else {
                app.typeText(start)
            }
            let changed = isShown ? row.waitToExist(timeout: 15) : row.waitToDisappear(timeout: 15)
            XCTAssertTrue(changed, "\(row) didn't \(isShown ? "appear" : "go away") after typing “\(start)” in \(identifier)")
            app.typeText(rest)
            XCTAssertTrue(
                field.wait(for: \.stringValue, toEqual: start + rest, timeout: 10),
                "\(identifier) lost the keyboard focus: \(field.stringValue ?? "no value")")
        }

        // Name, above the row, and Brand, beside it.
        // A word typed twice doesn't change what the name matches.
        type(yogurt, then: " Plain", into: "food-name", until: match, isShown: true)
        type("Plain Greek", then: " Dip", into: "food-name", until: match, isShown: false)
        type(yogurt, then: " Plain", into: "food-name", until: match, isShown: true)
        type("Liber", then: "té", into: "food-brand", until: match, isShown: false)
        type("Oikos", then: " Pro", into: "food-brand", until: match, isShown: true)
        // Nutrition counts once two values can be compared per 100 g, and
        // Energy is below the row. Its caution goes with the first digit.
        self.type("175", into: "food-serving-grams", in: app)
        self.type("23", into: "food-protein", in: app)
        XCTAssertTrue(caution.exists, "No caution under an empty Energy")
        type("9", then: "00", into: "food-energy", until: match, isShown: false)
        XCTAssertFalse(caution.exists, "Energy's caution stayed with a value")
        type("130", then: ".5", into: "food-energy", until: match, isShown: true)
        type("", then: "130", into: "food-energy", until: caution, isShown: true)
        cancelAndDiscard(in: app)
    }
    #endif

    /// New Food points out the yogurt, and Show Food closes the form without
    /// asking or saving, and shows its details.
    @MainActor
    private func showFoodGoesToTheFoodYouHave(in app: XCUIApplication) {
        openNewFood(in: app)
        _ = element("food-name", in: app)
        XCTAssertFalse(found("new-food-duplicate", in: app).exists, "An empty form has a match")
        attachScreenshot(named: "Food form 1 New Food, empty", app: app)
        type("Greek yogurt plain", into: "food-name", in: app)
        XCTAssertEqual(displayedText("new-food-duplicate", in: app), "You already have \(yogurt) (Oikos).")
        attachScreenshot(named: "Food form 2 You already have this food", app: app)
        press("duplicate-show-\(yogurt)", in: app)
        XCTAssertTrue(found("food-name", in: app).waitToDisappear(timeout: 10), "Show Food didn't close New Food")
        // Its details: in the inspector, or pushed on iPhone.
        XCTAssertEqual(displayedText("inspector-title", in: app), yogurt)
        attachScreenshot(named: "Food form 3 After Show Food", app: app)
        closeFoodDetail(in: app)
        XCTAssertTrue(element("food-row-\(yogurt)", in: app).isHittable, "The food's row isn't in the list after Show Food")
        XCTAssertFalse(found("food-row-Greek yogurt plain", in: app).exists, "Show Food saved a new food")
    }

    /// From Name, Return and Next reach every field in order, and Next stops
    /// at the last one. Tab does the same on the Mac, so there the fields are
    /// typed in directly. Leaves the form filled in for the next stage.
    @MainActor
    private func nextWalksTheForm(in app: XCUIApplication) {
        openNewFood(in: app)
        #if os(iOS)
        // Return goes on to Brand.
        type("\(kefir)\n", into: "food-name", in: app)
        assertFocus("food-brand", in: app)
        app.typeText("Liberté")
        XCTAssertTrue(found("food-name", in: app).wait(for: \.stringValue, toEqual: kefir, timeout: 5), "Return changed the name")
        let steps = [
            ("food-notes", note), ("food-serving-name", ""), ("food-serving-grams", "250"), ("food-serving-milliliters", ""),
            ("food-energy", "160"), ("food-totalFat", "4"), ("food-saturatedFat", "2.5"), ("food-transFat", ""),
            ("food-cholesterol", ""), ("food-sodium", "95"), ("food-potassium", ""), ("food-totalCarbohydrate", "24"),
            ("food-dietaryFiber", ""), ("food-totalSugars", "22"), ("food-protein", "8"), ("food-calcium", "300"), ("food-iron", ""),
        ]
        let emptyNotes = found("food-notes", in: app).frame.height
        for (field, value) in steps {
            press("keyboard-next", in: app)
            assertFocus(field, in: app)
            if !value.isEmpty { app.typeText(value) }
            if field == "food-notes" {
                assertNotesShowEveryLine(line: emptyNotes, in: app)
                attachScreenshot(named: "Food form 4 Notes", app: app)
            }
            if field == "food-energy" {
                XCTAssertTrue(found("food-energy-caution", in: app).waitToDisappear(timeout: 5), "Energy's caution stayed with a value")
                attachScreenshot(named: "Food form 4 Next at Energy", app: app)
            }
        }
        // More Nutrients is closed, so Iron is the last field.
        XCTAssertFalse(element("keyboard-next", in: app).isEnabled, "Next goes past the last field")
        press("keyboard-previous", in: app)
        assertFocus("food-calcium", in: app)
        press("keyboard-done", in: app)
        XCTAssertTrue(found("keyboard-done", in: app).waitToDisappear(timeout: 5), "Done didn't close the keyboard")
        #else
        type(kefir, into: "food-name", in: app)
        type("Liberté", into: "food-brand", in: app)
        XCTAssertFalse(found("keyboard-next", in: app).exists, "The Mac has a keyboard bar")
        let emptyNotes = found("food-notes", in: app).frame.height
        type(note, into: "food-notes", in: app)
        assertNotesShowEveryLine(line: emptyNotes, in: app)
        type("160", into: "food-energy", in: app)
        #endif
    }

    /// More Nutrients is closed in a new food, opens for its fields, and is
    /// open when a food with a value in it is edited. Edit Food never says
    /// the food is one you already have.
    @MainActor
    private func moreNutrientsOpensForAValue(in app: XCUIApplication) {
        let vitaminC = found("food-vitaminC", in: app)
        showMoreNutrients(in: app)
        XCTAssertFalse(vitaminC.exists, "More Nutrients is open in a new food")
        press("food-more-nutrients", in: app)
        show(vitaminC, in: app)
        type("6", into: "food-vitaminC", in: app)
        attachScreenshot(named: "Food form 5 More Nutrients", app: app)
        press("food-save", in: app)

        let row = element("food-row-\(kefir)", in: app)
        openContextMenu(of: row)
        #if os(macOS)
        let edit = app.menuItems.matching(NSPredicate(format: "title == %@", "Edit…")).firstMatch
        #else
        let edit = app.buttons["Edit…"].firstMatch
        #endif
        XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit… missing")
        press(edit)
        _ = element("food-name", in: app)
        attachScreenshot(named: "Food form 6 Edit Food", app: app)
        XCTAssertFalse(found("new-food-duplicate", in: app).exists, "Edit Food looks for duplicates")
        assertNotesShowEveryLine(line: found("food-brand", in: app).frame.height, in: app)
        show(vitaminC, in: app)
        XCTAssertEqual(vitaminC.stringValue, "6")
        press(cancelButton(in: app))
        XCTAssertTrue(found("food-name", in: app).waitToDisappear(timeout: 10), "Edit Food didn't close")
    }

    /// The form at an accessibility text size on iOS, and in dark mode: New
    /// Food, a scan's review with its flags, and Check Label.
    @MainActor
    func testEvidenceLargerTextAndDark() {
        var arguments = [
            "-seed-duplicate-foods", "YES", "-seed-pending-scans", "YES", "-stub-label-scanner", "YES", "-barcode-region", "CA",
            "-ui-appearance", "light",
        ]
        #if os(iOS)
        arguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        #endif
        let app = launchApp(arguments: arguments)
        select(section: "foods", title: "Foods", in: app)
        attachNewFood("light", in: app)

        // A scan of its own: the seeded one has no flags. The newest is first.
        openScanFoodPhotos(in: app)
        press("capture-use-sample", in: app)
        waitUntilGone("capture-use-sample", in: app)
        open(element("pending-scan-Pineapple Passion Mango Cocktail", in: app))
        let brand = found("flag-brand", in: app)
        show(brand, in: app)
        attachScreenshot(named: "Food form 9 Scan review’s brand flag, larger text", app: app)
        let energy = found("flag-energy", in: app)
        show(energy, in: app)
        attachScreenshot(named: "Food form 9 Scan review’s energy flag, larger text", app: app)
        cancelAndDiscard(in: app)

        open(element("pending-scan-Label check: Peanut Butter", in: app))
        _ = element("correction-close", in: app)
        attachScreenshot(named: "Food form 10 Check Label, larger text", app: app)
        press("correction-close", in: app)

        // An open sheet on iOS keeps its colour scheme, so switch between.
        setAppearance("dark", in: app)
        attachNewFood("dark", in: app)
    }

    /// New Food with a match, from its top to More Nutrients.
    @MainActor
    private func attachNewFood(_ variant: String, in app: XCUIApplication) {
        openNewFood(in: app)
        _ = element("food-name", in: app)
        attachScreenshot(named: "Food form 7 New Food, larger text, \(variant)", app: app)
        #if os(iOS)
        // At this size the field is under its label, and only it takes the
        // focus: tap low in the row.
        element("food-name", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.8)).tap()
        XCTAssertTrue(waitForKeyboardFocus("food-name", in: app), "Name isn't focused")
        app.typeText(yogurt)
        _ = element("new-food-duplicate", in: app)
        attachScreenshot(named: "Food form 7 Keyboard bar, larger text, \(variant)", app: app)
        press("keyboard-done", in: app)
        #else
        type(yogurt, into: "food-name", in: app)
        _ = element("new-food-duplicate", in: app)
        #endif
        attachScreenshot(named: "Food form 7 You already have, larger text, \(variant)", app: app)
        #if os(iOS)
        let emptyNotes = element("food-notes", in: app).frame.height
        type(note, into: "food-notes", in: app)
        press("keyboard-done", in: app)
        scroll(to: found("food-form-favorite", in: app), in: found("food-form", in: app), maxDrags: 5, x: 0.02)
        attachScreenshot(named: "Food form 7 Notes, larger text, \(variant)", app: app)
        assertNotesShowEveryLine(line: emptyNotes, in: app)
        #endif
        show(found("food-energy-caution", in: app), in: app)
        attachScreenshot(named: "Food form 7 Energy, larger text, \(variant)", app: app)
        showMoreNutrients(in: app)
        press("food-more-nutrients", in: app)
        show(found("food-vitaminD", in: app), in: app)
        attachScreenshot(named: "Food form 8 More Nutrients, larger text, \(variant)", app: app)
        cancelAndDiscard(in: app)
    }

    // MARK: Helpers

    @MainActor
    private func openNewFood(in app: XCUIApplication) {
        pressFoodsAddItem("add-food", in: app)
    }

    /// A long note shows in full: its field is several lines tall, and
    /// Favourite is below all of it. `line` is a one-line field's height.
    @MainActor
    private func assertNotesShowEveryLine(line height: CGFloat, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let notes = element("food-notes", in: app, file: file, line: line).frame
        XCTAssertGreaterThan(notes.height, height * 1.8, "Notes doesn't grow with its text", file: file, line: line)
        let favourite = element("food-form-favorite", in: app, file: file, line: line).frame
        XCTAssertLessThanOrEqual(notes.maxY, favourite.minY + 1, "Notes is cut off", file: file, line: line)
    }

    @MainActor
    private func found(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func waitUntilGone(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(found(identifier, in: app).waitToDisappear(timeout: 30), "\(identifier) still shown", file: file, line: line)
    }

    @MainActor
    private func assertFocus(_ identifier: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(waitForKeyboardFocus(identifier, in: app), "\(identifier) isn't focused", file: file, line: line)
        XCTAssertTrue(found(identifier, in: app).isHittable, "\(identifier) is focused but covered", file: file, line: line)
    }

    /// Scrolls the food form down to `target`; its rows load lazily on iOS.
    @MainActor
    private func show(_ target: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
        scroll(to: target, in: found("food-form", in: app), maxDrags: 20, x: 0.02)
        #else
        XCTAssertTrue(target.waitToExist(timeout: 10), "\(target) not found", file: file, line: line)
        // `reveal` leaves a row alone that's below the whole sheet.
        let form = found("food-form", in: app)
        for _ in 0..<15 where target.frame.maxY > form.frame.maxY {
            form.scroll(byDeltaX: 0, deltaY: -120)
        }
        reveal(target)
        #endif
        XCTAssertTrue(target.exists, "\(target) not found", file: file, line: line)
    }

    @MainActor
    private func showMoreNutrients(in app: XCUIApplication) {
        show(found("food-more-nutrients", in: app), in: app)
    }

    @MainActor
    private func open(_ row: XCUIElement) {
        #if os(macOS)
        row.doubleClick()
        #else
        row.tap()
        #endif
    }

    @MainActor
    private func cancelButton(in app: XCUIApplication) -> XCUIElement {
        #if os(macOS)
        app.sheets.buttons["Cancel"].firstMatch
        #else
        app.navigationBars.buttons["Cancel"].firstMatch
        #endif
    }

    /// Cancels a form with unsaved changes.
    @MainActor
    private func cancelAndDiscard(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        press(cancelButton(in: app))
        let discard = app.buttons.matching(NSPredicate(format: "identifier == %@ OR label == %@", "discard-changes", "Discard Changes")).firstMatch
        if discard.waitToExist(timeout: 5) { press(discard) }
        waitUntilGone("food-name", in: app, file: file, line: line)
    }
}
