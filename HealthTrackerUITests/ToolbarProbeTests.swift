import XCTest

/// Throwaway probe for issue #34, with no instrumentation in the app: how
/// often does a toolbar + click after a sidebar switch present its sheet?
@MainActor
final class ToolbarProbeTests: XCTestCase {
    #if os(macOS)
    func testPlain() { run(arguments: [], tag: "plain") }

    func testReadingSheetInBody() { run(arguments: ["-probe-read-sheet", "YES"], tag: "read-sheet") }

    private func run(arguments: [String], tag: String) {
        let app = launchApp(arguments: arguments)
        let cases = [
            ("today", "weight", "add-weight"),
            ("foods", "log", "add-meal"),
            ("today", "foods", "add-food"),
            ("log", "weight", "add-weight"),
        ]
        var presented = 0
        var total = 0
        for round in 1...5 {
            for (from, to, button) in cases {
                press("section-\(from)", in: app)
                Thread.sleep(forTimeInterval: 1)
                press("section-\(to)", in: app)
                let target = app.toolbars.buttons[button].firstMatch
                _ = target.waitForExistence(timeout: 10)
                target.click()
                let shown = app.sheets.firstMatch.waitForExistence(timeout: 20)
                total += 1
                if shown { presented += 1 }
                print("PROBE34 \(tag) round=\(round) \(from)->\(to) \(button) presented=\(shown)")
                if shown {
                    app.typeKey(.escape, modifierFlags: [])
                    _ = app.sheets.firstMatch.waitForNonExistence(timeout: 10)
                } else {
                    attachScreenshot(named: "probe \(tag) \(button) round \(round)", app: app)
                }
            }
        }
        print("PROBE34 \(tag) total presented=\(presented)/\(total)")
    }
    #endif
}
