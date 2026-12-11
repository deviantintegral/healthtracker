import XCTest

/// DIAGNOSTIC BRANCH ONLY (#288). Each test launches the app several times,
/// switches to Foods and opens the Import Recipe menu: the step that most
/// often waits 60 s for "App animations complete" on CI. It logs how long
/// the tap took and never fails on a wait.
final class AnimationStallDiagnosticTests: XCTestCase {
    private let iterations = 5

    override func setUp() {
        continueAfterFailure = true
        executionTimeAllowance = 600
    }

    @MainActor
    private func run(_ variant: String, arguments: [String] = [], pause: TimeInterval = 0) {
        #if os(iOS)
        var stalls = 0
        var times: [String] = []
        for iteration in 1...iterations {
            let app = launchApp(arguments: ["-seed-recipes", "YES", "-stub-label-scanner", "YES", "-ui-appearance", "light"] + arguments)
            select(section: "foods", title: "Foods", in: app)
            let menu = app.buttons.matching(identifier: "import-recipe").firstMatch
            XCTAssertTrue(menu.waitForExistence(timeout: 10), "No import menu")
            if pause > 0 { Thread.sleep(forTimeInterval: pause) }
            let start = Date()
            menu.tap()
            let seconds = Date().timeIntervalSince(start)
            if seconds > 50 { stalls += 1 }
            times.append(String(format: "%.1f", seconds))
            print("DIAG288 variant=\(variant) iteration=\(iteration) tap=\(String(format: "%.1f", seconds))s")
            app.terminate()
        }
        print("DIAG288 SUMMARY variant=\(variant) stalls=\(stalls)/\(iterations) taps=\(times.joined(separator: ","))")
        #endif
    }

    @MainActor func testA_Baseline() { run("baseline") }
    @MainActor func testB_NoAnimations() { run("no-animations", arguments: ["-diag-no-animations", "YES"]) }
    @MainActor func testC_NoSearch() { run("no-search", arguments: ["-diag-no-search", "YES"]) }
    @MainActor func testD_NoEditBars() { run("no-edit-bars", arguments: ["-diag-no-edit-bars", "YES"]) }
    @MainActor func testE_PauseBeforeMenu() { run("pause-10s", pause: 10) }
    @MainActor func testF_SearchAutomatic() { run("search-automatic", arguments: ["-diag-search-automatic", "YES"]) }
    @MainActor func testG_BaselineAgain() { run("baseline-again") }
}
