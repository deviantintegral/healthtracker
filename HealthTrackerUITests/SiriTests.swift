import XCTest

/// Siri's route when a spoken food isn't in the library: after the user
/// agrees to add it, the app opens New Food with only the name filled in.
///
/// Live Siri can't run in CI, so the app is launched with
/// `SIRI_NEW_FOOD=<name>` in its environment (see `SiriRequests` in the
/// app), which makes the same request the intent makes. The other Siri paths are covered by the
/// HealthIntents package tests.
final class SiriTests: XCTestCase {
    private let shortName = "Banana bread"
    // An apostrophe, as names often have: it travels in the environment,
    // which isn't split like launch arguments.
    private let longName = "Grandma's sourdough banana bread with walnuts"

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testNewFoodOpensWithTheSpokenName() {
        let app = launchApp(environment: newFood(shortName))
        checkPrefilledForm(app, name: shortName)
        attachScreenshot(named: "New Food from Siri", app: app)

        // Saving adds the food, with the name as spoken. Energy is below
        // the fold of the iPad's form sheet; the sheet is centred, so a
        // swipe from the middle of the screen scrolls it. (On macOS the
        // app has no hit point to swipe, and `press` reveals the field.)
        #if !os(macOS)
        let energy = app.descendants(matching: .any).matching(identifier: "food-energy").firstMatch
        for _ in 0..<6 where !(energy.exists && energy.isHittable) {
            app.swipeUp()
        }
        #endif
        type("150", into: "food-energy", in: app)
        press("food-save", in: app)
        _ = element("food-row-\(shortName)", in: app)
    }

    @MainActor
    func testLongNameAndDarkAppearance() {
        #if os(macOS)
        let app = launchApp(arguments: ["-ui-appearance", "dark"], environment: newFood(longName))
        #else
        let app = launchApp(arguments: ["-ui-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"], environment: newFood(longName))
        #endif
        checkPrefilledForm(app, name: longName)
        attachScreenshot(named: "New Food from Siri, long name, dark", app: app)
    }

    @MainActor
    func testLongNameLight() {
        let app = launchApp(arguments: ["-ui-appearance", "light"], environment: newFood(longName))
        checkPrefilledForm(app, name: longName)
        attachScreenshot(named: "New Food from Siri, long name", app: app)
    }

    @MainActor
    func testShortNameDark() {
        let app = launchApp(arguments: ["-ui-appearance", "dark"], environment: newFood(shortName))
        checkPrefilledForm(app, name: shortName)
        attachScreenshot(named: "New Food from Siri, dark", app: app)
    }

    private func newFood(_ name: String) -> [String: String] {
        ["SIRI_NEW_FOOD": name]
    }

    /// New Food is open with the spoken name in its name field.
    @MainActor
    private func checkPrefilledForm(_ app: XCUIApplication, name: String) {
        let field = element("food-name", in: app)
        XCTAssertEqual(field.value as? String, name)
        XCTAssertTrue(element("food-save", in: app).exists)
    }
}
