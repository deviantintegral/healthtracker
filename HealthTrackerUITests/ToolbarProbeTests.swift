import XCTest

/// Throwaway probe for issue #34: does a toolbar + click right after a
/// sidebar switch run the button's action, and does its sheet appear?
@MainActor
final class ToolbarProbeTests: XCTestCase {
    #if os(macOS)
    private struct Case {
        let from: String
        let to: String
        let button: String
        let event: String
    }

    func testToolbarButtonsAfterSidebarSwitch() {
        let app = launchApp()
        let probe = app.staticTexts["toolbar-probe"].firstMatch
        XCTAssertTrue(probe.waitForExistence(timeout: 30))
        func events() -> [String] { ((probe.value as? String) ?? "").split(separator: ",").map(String.init) }

        let cases = [
            Case(from: "today", to: "weight", button: "add-weight", event: "weight"),
            Case(from: "foods", to: "log", button: "add-meal", event: "meal"),
            Case(from: "today", to: "foods", button: "add-food", event: "food"),
            Case(from: "log", to: "weight", button: "add-weight", event: "weight"),
        ]
        var lines: [String] = []
        for delay in [0.0, 1.0, 3.0, 8.0] {
            for hover in [false, true] where delay == 3.0 || !hover {
                for c in cases {
                    press("section-\(c.from)", in: app)
                    Thread.sleep(forTimeInterval: 2)
                    press("section-\(c.to)", in: app)
                    let button = app.toolbars.buttons[c.button].firstMatch
                    _ = button.waitForExistence(timeout: 10)
                    if hover {
                        button.hover()
                        Thread.sleep(forTimeInterval: 1)
                    }
                    Thread.sleep(forTimeInterval: delay)
                    let before = events().count
                    let frame = button.frame
                    let hittable = button.isHittable
                    button.click()
                    // Wait for the form, or give up after 20 s.
                    var outcome = "none"
                    let deadline = Date().addingTimeInterval(20)
                    while Date() < deadline {
                        let new = events().dropFirst(before)
                        if new.contains("\(c.event)-form") {
                            outcome = "form"
                            break
                        }
                        if new.contains("\(c.event)-action") { outcome = "action-only" }
                        Thread.sleep(forTimeInterval: 0.5)
                    }
                    let sheet = app.sheets.firstMatch.exists
                    let line = "PROBE34 delay=\(delay) hover=\(hover) \(c.from)->\(c.to) \(c.button) frame=\(frame) hittable=\(hittable) outcome=\(outcome) sheet=\(sheet) events=\(events().dropFirst(before).joined(separator: "+"))"
                    print(line)
                    lines.append(line)
                    if sheet || outcome == "form" {
                        app.typeKey(.escape, modifierFlags: [])
                        _ = app.sheets.firstMatch.waitForNonExistence(timeout: 10)
                        Thread.sleep(forTimeInterval: 1)
                    }
                    if outcome != "form" {
                        attachScreenshot(named: "probe \(c.button) delay \(delay) hover \(hover)", app: app)
                    }
                }
            }
        }
        let attachment = XCTAttachment(string: lines.joined(separator: "\n"))
        attachment.name = "probe34 results"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    #endif
}
