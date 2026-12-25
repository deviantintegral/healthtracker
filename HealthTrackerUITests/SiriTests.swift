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

    /// On iOS a tapped reminder's form is open first: New Food waits until
    /// it closes, and still opens then.
    @MainActor
    func testNewFoodOpensWithTheSpokenName() {
        #if os(iOS)
        let app = launchApp(arguments: ["-open-reminder", "weight"], environment: newFood(shortName))
        _ = element("weight-value", in: app)
        XCTAssertFalse(
            app.descendants(matching: .any).matching(identifier: "food-name").firstMatch.waitForExistence(timeout: 3),
            "Siri's New Food replaced Log Weight"
        )
        press(app.navigationBars.buttons["Cancel"].firstMatch)
        #else
        let app = launchApp(environment: newFood(shortName))
        #endif
        checkPrefilledForm(app, name: shortName)
        attachScreenshot(named: "New Food from Siri", app: app)

        // The prefilled form can be saved as is: a name is all a food needs,
        // and Siri never fills in nutrition. Saving adds the food with the
        // name as spoken. (No scrolling to a nutrient field: on iPad that
        // tapped the field while the form was still decelerating, which
        // only stops the scroll and never focuses the field.)
        press("food-save", in: app)
        _ = element("food-row-\(shortName)", in: app)
    }

    #if os(macOS)
    /// The long name in light, then dark: only the colour scheme differs, so
    /// one launch switches in place.
    @MainActor
    func testEvidenceLongNameLightAndDark() {
        let app = launchApp(arguments: ["-ui-appearance", "light"], environment: newFood(longName))
        checkPrefilledForm(app, name: longName)
        attachScreenshot(named: "New Food from Siri, long name", app: app)

        setAppearance("dark", in: app)
        checkPrefilledForm(app, name: longName)
        attachScreenshot(named: "New Food from Siri, long name, dark", app: app)
    }
    #else
    /// Dark mode also uses larger text here, which can't be switched in
    /// place, so it keeps its own launch.
    @MainActor
    func testEvidenceLongNameAndDarkAppearance() {
        let app = launchApp(arguments: ["-ui-appearance", "dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"], environment: newFood(longName))
        checkPrefilledForm(app, name: longName)
        attachScreenshot(named: "New Food from Siri, long name, dark", app: app)
    }

    @MainActor
    func testEvidenceLongNameLight() {
        let app = launchApp(arguments: ["-ui-appearance", "light"], environment: newFood(longName))
        checkPrefilledForm(app, name: longName)
        attachScreenshot(named: "New Food from Siri, long name", app: app)
    }
    #endif

    @MainActor
    func testEvidenceShortNameDark() {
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
