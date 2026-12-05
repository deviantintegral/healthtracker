#if os(macOS)
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest

/// Temporary: reproduces issue #80 against the old sheet.
final class ScanImportReproTests: XCTestCase {
    /// Toolbar Scan Label, Choose Files…, two files, real OCR (no stub).
    @MainActor
    func testToolbarTwoFilesUnstubbed() throws {
        let folder = try writeFixtures()
        let app = launchApp()
        select(section: "foods", title: "Foods", in: app)
        press("scan-label", in: app)
        press("capture-choose", in: app)
        chooseAll(in: folder, app: app)
        attachScreenshot(named: "Repro toolbar two unstubbed", app: app)
        assertReadEnabled(app)
    }

    /// File > New Food from Photos…, one file, stubbed.
    @MainActor
    func testFileMenuOneFile() throws {
        let folder = try writeFixtures()
        let app = launchApp(arguments: ["-stub-label-scanner", "YES"])
        app.menuBars.menuBarItems["File"].click()
        app.menuBars.menuItems["New Food from Photos…"].click()
        attachScreenshot(named: "Repro file menu panel", app: app)
        chooseOne(folder.appendingPathComponent("a.png"), app: app)
        attachScreenshot(named: "Repro file menu after", app: app)
        assertReadEnabled(app)
    }

    /// File > New Food from Photos…, two files, real OCR (no stub).
    @MainActor
    func testFileMenuTwoFilesUnstubbed() throws {
        let folder = try writeFixtures()
        let app = launchApp()
        app.menuBars.menuBarItems["File"].click()
        app.menuBars.menuItems["New Food from Photos…"].click()
        chooseAll(in: folder, app: app)
        attachScreenshot(named: "Repro file menu two unstubbed", app: app)
        assertReadEnabled(app)
    }

    @MainActor
    private func goTo(_ path: String, app: XCUIApplication) {
        let panel = app.dialogs.firstMatch.exists ? app.dialogs.firstMatch : app.sheets.firstMatch
        XCTAssertTrue(panel.waitToExist(timeout: 20), "No open panel")
        app.typeKey("g", modifierFlags: [.command, .shift])
        app.typeText(path + "\r")
    }

    @MainActor
    private func chooseOne(_ url: URL, app: XCUIApplication) {
        goTo(url.path, app: app)
        pressOpen(app)
    }

    @MainActor
    private func chooseAll(in folder: URL, app: XCUIApplication) {
        goTo(folder.path, app: app)
        app.typeKey("a", modifierFlags: .command)
        pressOpen(app)
    }

    @MainActor
    private func pressOpen(_ app: XCUIApplication) {
        let open = app.buttons.matching(NSPredicate(format: "title == 'Open' OR label == 'Open' OR identifier == 'OKButton'")).firstMatch
        if open.waitToExist(timeout: 10), open.isEnabled { open.click() } else { app.typeKey(.return, modifierFlags: []) }
    }

    @MainActor
    private func assertReadEnabled(_ app: XCUIApplication) {
        let read = element("capture-read", in: app)
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: read)
        waitForExpectations(timeout: 30)
    }

    private func writeFixtures() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("scan-fixtures-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (name, red) in [("a.png", 1.0), ("b.png", 0.2)] {
            let context = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.setFillColor(red: red, green: 0.5, blue: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            let url = folder.appendingPathComponent(name)
            let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(destination, context.makeImage()!, nil)
            XCTAssertTrue(CGImageDestinationFinalize(destination))
        }
        return folder
    }
}
#endif
