import XCTest
#if os(iOS)
import UIKit
#endif

/// The Foods and Weight inspectors on the Mac and iPad: Weight edits the
/// selected weight in place (a Health weight is read-only), and Foods shows
/// the selected food, recipe or reference food. iPhone keeps the sheets.
///
/// XCTest has no screen recording under `xcodebuild test`; the PR's flow
/// video is made from the numbered screenshots in order.
final class FoodsWeightInspectorTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Mac and iPad in regular width have the inspector.
    @MainActor
    private var hasInspector: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    @MainActor
    private func launchWeight() -> XCUIApplication {
        launchApp(arguments: ["-seed-trends", "YES", "-seed-health-weight", "YES", "-ui-appearance", "light"])
    }

    /// An app-origin weight is edited in place and undone; several
    /// selected show the shared state.
    @MainActor
    func testEditWeightInPlace() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launchWeight()
        select(section: "weight", title: "Weight", in: app)

        _ = element("inspector-empty", in: app)
        attachScreenshot(named: "Weight 01 nothing selected", app: app)

        // The newest app weight is the first value row.
        let first = element("weight-row-value", in: app)
        let original = displayedText("weight-row-value", in: app)
        press(first)
        let field = element("inspector-weight-value", in: app)
        XCTAssertFalse(exists("inspector-weight-readonly", in: app), "An app weight shows as read-only")
        attachScreenshot(named: "Weight 02 weight selected", app: app)

        replaceText(in: field, with: "99.5")
        XCTAssertTrue(first.wait(for: \.[showing: "99.5"], toEqual: true, timeout: 10), "The row didn't show the new value: \(original) → \(first.label)")
        attachScreenshot(named: "Weight 03 value changed", app: app)

        #if os(macOS)
        // Click the row to move focus out of the field, then undo.
        press(first)
        app.typeKey("z", modifierFlags: .command)
        XCTAssertTrue(first.wait(for: \.[showing: "99.5"], toEqual: false, timeout: 10), "Undo didn't restore the weight")
        XCTAssertEqual(displayedText("weight-row-value", in: app), original)
        attachScreenshot(named: "Weight 04 change undone", app: app)

        // ⌘-click adds a second weight to the selection.
        let second = app.descendants(matching: .any).matching(identifier: "weight-row-value").element(boundBy: 1)
        XCTAssertTrue(second.waitToExist(timeout: 10), "No second weight row")
        XCUIElement.perform(withKeyModifiers: .command) {
            second.click()
        }
        _ = element("inspector-multiple", in: app)
        attachScreenshot(named: "Weight 05 several selected", app: app)
        #endif
    }

    /// A Health weight is read-only, and Edit… (double-click on the Mac,
    /// the context menu on iPad) opens the inspector, not the sheet.
    @MainActor
    func testHealthWeightIsReadOnlyAndEditOpensInspector() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launchWeight()
        select(section: "weight", title: "Weight", in: app)

        // Yesterday 7:30 is near the top; scroll if it isn't on screen.
        let health = app.descendants(matching: .any).matching(identifier: "weight-row-health").firstMatch
        #if os(iOS)
        scroll(to: health, in: app)
        #endif
        XCTAssertTrue(health.waitToExist(timeout: 10), "No Health weight row")
        press(health)
        _ = element("inspector-weight-readonly", in: app)
        XCTAssertFalse(exists("inspector-weight-value", in: app), "A Health weight is editable")
        attachScreenshot(named: "Weight 06 Health weight read-only", app: app)

        // An app weight: Edit… focuses the inspector's field.
        let first = element("weight-row-value", in: app)
        #if os(macOS)
        first.doubleClick()
        #else
        first.press(forDuration: 1)
        let edit = app.buttons["Edit…"].firstMatch
        XCTAssertTrue(edit.waitToExist(timeout: 10), "Edit… missing")
        press(edit)
        #endif
        let field = element("inspector-weight-value", in: app)
        #if os(macOS)
        // Selecting alone shows the field; the edit action also focuses it.
        XCTAssertTrue(waitForFocus(field), "Double-click didn't focus the weight")
        #endif
        XCTAssertFalse(exists("weight-save", in: app), "Edit… opened the Edit Weight sheet")
        attachScreenshot(named: "Weight 07 Edit opens the inspector", app: app)
    }

    /// Foods shows each kind of selection in the inspector, and Edit…
    /// opens the editor.
    @MainActor
    func testFoodsInspector() throws {
        try XCTSkipUnless(hasInspector, "iPhone has no inspector")
        let app = launchApp(arguments: ["-seed-recipes", "YES", "-ui-appearance", "light"])
        select(section: "foods", title: "Foods", in: app)

        _ = element("inspector-empty", in: app)
        attachScreenshot(named: "Foods 01 nothing selected", app: app)

        // A recipe: title, photo and ingredients.
        press("food-row-Tomato lentil soup", in: app)
        XCTAssertTrue(waitForText("Tomato lentil soup", in: "inspector-title", app: app), "The inspector doesn't show the recipe")
        _ = element("inspector-food-photo", in: app)
        let ingredient = app.descendants(matching: .any).matching(identifier: "inspector-ingredient-Lentils, cooked").firstMatch
        #if os(iOS)
        // The inspector's form loads rows lazily; it's the right-hand column.
        scroll(to: ingredient, in: app, maxDrags: 6, x: 0.85)
        #endif
        XCTAssertTrue(ingredient.waitToExist(timeout: 10), "The recipe's ingredient isn't listed")
        attachScreenshot(named: "Foods 02 recipe selected", app: app)

        // A plain food.
        press("food-row-Lentils, cooked", in: app)
        XCTAssertTrue(waitForText("Lentils, cooked", in: "inspector-title", app: app), "The inspector doesn't show the food")
        _ = element("inspector-food-logged", in: app)
        XCTAssertFalse(exists("inspector-food-photo", in: app), "A food without a photo shows one")
        attachScreenshot(named: "Foods 03 food selected", app: app)

        #if os(macOS)
        // ⌘-click adds a second food.
        let soup = element("food-row-Tomato lentil soup", in: app)
        XCUIElement.perform(withKeyModifiers: .command) {
            soup.click()
        }
        _ = element("inspector-multiple", in: app)
        attachScreenshot(named: "Foods 04 several selected", app: app)
        #endif

        #if os(iOS)
        // A tap opens a food's details, so it shows a hidden inspector, even
        // on the food it showed before.
        press("toggle-inspector", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "inspector-title").firstMatch.waitToDisappear(timeout: 10),
            "Hide Inspector didn't hide it"
        )
        #endif
        press("food-row-Lentils, cooked", in: app)
        XCTAssertTrue(waitForText("Lentils, cooked", in: "inspector-title", app: app), "Selecting the food didn't show its details")

        // Log… opens the amount and meal for today.
        press("food-detail-log", in: app)
        _ = element("log-food-meal", in: app)
        attachScreenshot(named: "Foods 05 Log… from the inspector", app: app)
        press("log-food-cancel", in: app)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "log-food-meal").firstMatch.waitToDisappear(timeout: 10),
            "Cancel didn't close Log…"
        )

        // Edit… opens the recipe editor.
        press("food-row-Tomato lentil soup", in: app)
        XCTAssertTrue(waitForText("Tomato lentil soup", in: "inspector-title", app: app))
        press("inspector-food-edit", in: app)
        _ = element("recipe-save", in: app)
        attachScreenshot(named: "Foods 06 recipe editor", app: app)
        press(app.buttons["Cancel"].firstMatch)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "recipe-save").firstMatch.waitToDisappear(timeout: 10),
            "Cancel didn't close the editor"
        )

        // A reference food offers Add to My Foods.
        search("apple", in: app)
        let reference = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'reference-row-'")).firstMatch
        XCTAssertTrue(reference.waitToExist(timeout: 30), "No reference food found")
        press(reference)
        _ = element("inspector-reference-add", in: app)
        attachScreenshot(named: "Foods 07 reference food selected", app: app)
    }

    // MARK: Helpers

    @MainActor
    private func exists(_ identifier: String, in app: XCUIApplication) -> Bool {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch.exists
    }

    /// Waits until the element's label or value contains `text`.
    @MainActor
    private func waitForText(_ text: String, in identifier: String, app: XCUIApplication, timeout: TimeInterval = 10) -> Bool {
        element(identifier, in: app).wait(for: \.[showing: text], toEqual: true, timeout: timeout)
    }

    #if os(macOS)
    @MainActor
    private func waitForFocus(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
        let deadline = Date.now.addingTimeInterval(timeout)
        repeat {
            if element.value(forKey: "hasKeyboardFocus") as? Bool == true { return true }
            RunLoop.current.run(until: .now.addingTimeInterval(0.25))
        } while Date.now < deadline
        return false
    }
    #endif

    /// Replaces a field's text and presses Return, which saves it.
    @MainActor
    private func replaceText(in field: XCUIElement, with text: String) {
        #if os(macOS)
        press(field)
        field.typeKey("a", modifierFlags: .command)
        field.typeText(text + XCUIKeyboardKey.return.rawValue)
        #else
        // A double tap would select only part of "84.3", so put the cursor
        // at the end of the right-aligned text and delete it all.
        press(field)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        let current = (field.value as? String) ?? ""
        let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2)
        field.typeText(deletes + text + XCUIKeyboardKey.return.rawValue)
        #endif
    }
}
