import XCTest

// PROBE: temporary iOS drop diagnostics (not for merge).
#if os(iOS)
final class ProbeDropTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    @MainActor
    private func counts(_ app: XCUIApplication) -> String {
        element("probe-counts", in: app).label
    }

    @MainActor
    private func drag(_ source: XCUIElement, to target: XCUIElement, press: TimeInterval) {
        source.press(forDuration: press, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 1.5)
        RunLoop.current.run(until: .now.addingTimeInterval(1.5))
    }

    @MainActor
    func testProbeDrops() {
        let app = launchApp(arguments: ["-seed-drag-foods", "YES", "-probe-drop", "YES"])
        select(section: "log", title: "Log", in: app)
        _ = element("entry-row-Oatmeal", in: app)
        let source = element("probe-source", in: app)
        let stringTarget = element("probe-string-target", in: app)
        let entryTarget = element("probe-entry-target", in: app)
        let itemTarget = element("probe-item-target", in: app)
        print("PROBE start: \(counts(app))")

        // 1. Plain view to plain view (String payload).
        drag(source, to: stringTarget, press: 0.6)
        print("PROBE plain->plain (0.6s): \(counts(app))")
        XCTContext.runActivity(named: "PROBE plain->plain: \(counts(app))") { _ in }

        drag(source, to: stringTarget, press: 1.2)
        print("PROBE plain->plain (1.2s): \(counts(app))")

        // 2. Plain view onto .onDrop(of: [.item]).
        drag(source, to: itemTarget, press: 0.6)
        print("PROBE plain->item: \(counts(app))")

        // 3. List row onto plain LogEntryDrag target.
        drag(element("entry-row-Apple", in: app), to: entryTarget, press: 0.6)
        print("PROBE row->entry (0.6s): \(counts(app))")
        drag(element("entry-row-Apple", in: app), to: entryTarget, press: 1.2)
        print("PROBE row->entry (1.2s): \(counts(app))")

        // 4. List row onto .onDrop(of: [.item]).
        drag(element("entry-row-Apple", in: app), to: itemTarget, press: 0.6)
        print("PROBE row->item: \(counts(app))")

        // 5. Coordinate-based drag with a slow drag and long hold.
        let from = element("entry-row-Apple", in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        let to = entryTarget.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 1.0, thenDragTo: to, withVelocity: XCUIGestureVelocity(100), thenHoldForDuration: 2)
        RunLoop.current.run(until: .now.addingTimeInterval(1.5))
        print("PROBE row->entry coord: \(counts(app))")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "probe-final"
        shot.lifetime = .keepAlways
        add(shot)
        XCTFail("PROBE final: \(counts(app))")
    }
}
#endif
