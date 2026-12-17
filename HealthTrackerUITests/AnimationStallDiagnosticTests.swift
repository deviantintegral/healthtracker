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

    private final class Load: @unchecked Sendable {
        private let lock = NSLock()
        private var running = true
        var isRunning: Bool { lock.withLock { running } }
        func stop() { lock.withLock { running = false } }
    }

    /// Spins `threads` threads in the test runner, which shares the Mac's
    /// CPUs with the simulator, until the returned load is stopped.
    private func startLoad(threads: Int) -> Load {
        let load = Load()
        for _ in 0..<threads {
            Thread.detachNewThread {
                var x: UInt64 = 1
                while load.isRunning { for _ in 0..<100_000 { x = x &* 6364136223846793005 &+ 1 } }
                _ = x
            }
        }
        return load
    }

    private func dumps() -> [String] {
        guard let text = try? String(contentsOfFile: dumpPath, encoding: .utf8) else { return ["(no dump file)"] }
        return text.components(separatedBy: "DUMP ").map { "DUMP " + $0 }
    }

    @MainActor
    private func run(_ variant: String, arguments: [String] = [], pause: TimeInterval = 0, dump: Bool = true, loadThreads: Int = 0) {
        #if os(iOS)
        let load = loadThreads > 0 ? startLoad(threads: loadThreads) : nil
        defer { load?.stop() }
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

    /// Lists XCTest's private idle-wait methods, to see what could cap the wait.
    func testP_ProbeXCTest() {
        for name in ["XCUIApplicationProcess", "XCUIApplication", "XCUIApplicationImpl", "XCUIDevice", "XCTRunnerDaemonSession", "XCAXClient_iOS", "XCUIApplicationMonitor"] {
            guard let cls = NSClassFromString(name) else { print("DIAG288 PROBE \(name): missing"); continue }
            var found: [String] = []
            var current: AnyClass? = cls
            while let c = current, String(cString: class_getName(c)).hasPrefix("XC") {
                var count: UInt32 = 0
                if let methods = class_copyMethodList(c, &count) {
                    for index in 0..<Int(count) {
                        let selector = NSStringFromSelector(method_getName(methods[index]))
                        let lower = selector.lowercased()
                        if lower.contains("quiescen") || lower.contains("idle") || lower.contains("animation") {
                            let types = method_getTypeEncoding(methods[index]).map { String(cString: $0) } ?? "?"
                            found.append("\(String(cString: class_getName(c))).\(selector) [\(types)]")
                        }
                    }
                    free(methods)
                }
                current = class_getSuperclass(c)
            }
            print("DIAG288 PROBE \(name):\n  " + found.joined(separator: "\n  "))
        }
    }

    @MainActor func testA_Baseline() { run("baseline-no-dump", dump: false) }
    @MainActor func testA2_BaselineDump() { run("baseline-dump") }
    @MainActor func testL1_Load() { run("load-cpus", loadThreads: ProcessInfo.processInfo.activeProcessorCount) }
    @MainActor func testL2_LoadDouble() { run("load-2x-cpus", loadThreads: ProcessInfo.processInfo.activeProcessorCount * 2) }
    @MainActor func testB_NoAnimations() { run("no-animations", arguments: ["-diag-no-animations", "YES"]) }
    @MainActor func testC_NoTip() { run("no-tip", arguments: ["-diag-no-tip", "YES"]) }
    @MainActor func testD_NoDayBar() { run("no-day-bar", arguments: ["-diag-no-day-bar", "YES"]) }
    @MainActor func testE_NoSummary() { run("no-summary", arguments: ["-diag-no-summary", "YES"]) }
    @MainActor func testF_NoBannerAnimation() { run("no-banner-animation", arguments: ["-diag-no-banner-animation", "YES"]) }
    @MainActor func testG_NoInspector() { run("no-inspector", arguments: ["-diag-no-inspector", "YES"]) }
    @MainActor func testH_Pause() { run("pause-10s", pause: 10) }
    @MainActor func testI_BaselineAgain() { run("baseline-again-no-dump", dump: false) }
}
