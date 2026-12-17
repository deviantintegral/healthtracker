import XCTest

/// DIAGNOSTIC BRANCH ONLY (#288). Each test launches the app several times,
/// switches to the Log and opens the + menu: the step that waits 60 s for
/// "App animations complete" in every CI iPhone run since #331. It logs how
/// long the tap took and what the app says is still animating.
final class AnimationStallDiagnosticTests: XCTestCase {
    private let iterations = 4
    private let dumpPath = "/tmp/diag288-dump.txt"

    override func setUp() {
        continueAfterFailure = true
        executionTimeAllowance = 600
    }

    private func dumps() -> [String] {
        guard let text = try? String(contentsOfFile: dumpPath, encoding: .utf8) else { return ["(no dump file)"] }
        return text.components(separatedBy: "DUMP ").map { "DUMP " + $0 }
    }

    @MainActor
    private func run(_ variant: String, arguments: [String] = [], pause: TimeInterval = 0, dump: Bool = true) {
        #if os(iOS)
        var stalls = 0
        var times: [String] = []
        var printedQuiet = false
        for iteration in 1...iterations {
            let app = launchApp(arguments: ["-seed-log-day", "YES", "-ui-appearance", "light", "-diag-dump", dump ? "YES" : "NO"] + arguments)
            select(section: "log", title: "Log", in: app)
            _ = element("entry-row-Oatmeal", in: app)
            let menu = app.descendants(matching: .any).matching(identifier: "log-add-menu").firstMatch
            XCTAssertTrue(menu.waitForExistence(timeout: 10), "No + menu")
            if pause > 0 { Thread.sleep(forTimeInterval: pause) }
            let start = Date()
            menu.tap()
            let seconds = Date().timeIntervalSince(start)
            let stalled = seconds > 50
            if stalled { stalls += 1 }
            times.append(String(format: "%.1f", seconds))
            print("DIAG288 variant=\(variant) iteration=\(iteration) tap=\(String(format: "%.1f", seconds))s")
            let all = dump ? dumps() : []
            if stalled {
                // The first dump (classes), the ones around the tap, and
                // two from deep in the wait.
                let picked = Array(all.prefix(1)) + Array(all.suffix(32).prefix(6)) + Array(all.suffix(2))
                print("DIAG288 STALL DUMPS variant=\(variant) iteration=\(iteration) count=\(all.count)\n" + picked.joined(separator: "\n"))
            } else if !printedQuiet {
                printedQuiet = true
                Thread.sleep(forTimeInterval: 5)
                print("DIAG288 QUIET DUMPS variant=\(variant) iteration=\(iteration) count=\(all.count)\n" + dumps().suffix(5).joined(separator: "\n"))
            }
            app.terminate()
        }
        print("DIAG288 SUMMARY variant=\(variant) stalls=\(stalls)/\(iterations) taps=\(times.joined(separator: ","))")
        #endif
    }

    @MainActor func testA_Baseline() { run("baseline-no-dump", dump: false) }
    @MainActor func testA2_BaselineDump() { run("baseline-dump") }
    @MainActor func testB_NoAnimations() { run("no-animations", arguments: ["-diag-no-animations", "YES"]) }
    @MainActor func testC_NoTip() { run("no-tip", arguments: ["-diag-no-tip", "YES"]) }
    @MainActor func testD_NoDayBar() { run("no-day-bar", arguments: ["-diag-no-day-bar", "YES"]) }
    @MainActor func testE_NoSummary() { run("no-summary", arguments: ["-diag-no-summary", "YES"]) }
    @MainActor func testF_NoBannerAnimation() { run("no-banner-animation", arguments: ["-diag-no-banner-animation", "YES"]) }
    @MainActor func testG_NoInspector() { run("no-inspector", arguments: ["-diag-no-inspector", "YES"]) }
    @MainActor func testH_Pause() { run("pause-10s", pause: 10) }
    @MainActor func testI_BaselineAgain() { run("baseline-again-no-dump", dump: false) }
}
