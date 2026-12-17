import SwiftUI
#if os(iOS)
import UIKit
#endif

/// DIAGNOSTIC BRANCH ONLY (#288). Launch arguments that turn off parts of
/// the Log, and a dump of what is still animating.
enum Diag288 {
    private static func flag(_ name: String) -> Bool {
        UITestSeed.isUITesting && UserDefaults.standard.string(forKey: name) == "YES"
    }

    static var noAnimations: Bool { flag("diag-no-animations") }
    static var noTip: Bool { flag("diag-no-tip") }
    static var noDayBar: Bool { flag("diag-no-day-bar") }
    static var noSummary: Bool { flag("diag-no-summary") }
    static var noBannerAnimation: Bool { flag("diag-no-banner-animation") }
    static var noInspector: Bool { flag("diag-no-inspector") }
    static var dumps: Bool { flag("diag-dump") }

    #if os(iOS)
    static let dumpPath = "/tmp/diag288-dump.txt"
    @MainActor private static var timer: Timer?
    @MainActor private static var started = Date()

    /// Every 2 s, appends the layers that carry animations to `dumpPath`.
    @MainActor
    static func startDumping() {
        guard dumps else { return }
        try? FileManager.default.removeItem(atPath: dumpPath)
        started = Date()
        append("classes: " + animationClasses().joined(separator: ", ") + "\n")
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            MainActor.assumeIsolated { dump() }
        }
    }

    private static func append(_ text: String) {
        guard let data = text.data(using: .utf8) else { return }
        if let handle = FileHandle(forWritingAtPath: dumpPath) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            FileManager.default.createFile(atPath: dumpPath, contents: data)
        }
    }

    private static func animationClasses() -> [String] {
        [
            "_UIInProcessAnimationManager", "UIViewInProcessAnimationManager", "UIViewInProcessAnimation",
            "_UIViewInProcessAnimationManager", "XCTAnimationsIdleNotifier", "XCUIAnimationsIdleNotifier",
            "XCTApplicationStateObserver", "UIViewPropertyAnimator", "_UIAnimationCoordinator",
        ].filter { NSClassFromString($0) != nil }
    }

    @MainActor
    private static func windows() -> [UIWindow] {
        let result = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        return result
    }

    @MainActor
    private static func dump() {
        var lines: [String] = []
        let elapsed = String(format: "%.1f", Date().timeIntervalSince(started))
        var layerCount = 0
        var matches = 0
        func path(of layer: CALayer) -> String {
            var parts: [String] = []
            var current: CALayer? = layer
            while let item = current, parts.count < 14 {
                if let view = item.delegate as? UIView {
                    var part = String(describing: type(of: view))
                    if let identifier = view.accessibilityIdentifier, !identifier.isEmpty { part += "#\(identifier)" }
                    parts.append(part)
                } else {
                    parts.append("(" + String(describing: type(of: item)) + ")")
                }
                current = item.superlayer
            }
            return parts.joined(separator: " < ")
        }
        func walk(_ layer: CALayer) {
            layerCount += 1
            if let keys = layer.animationKeys(), !keys.isEmpty {
                for key in keys {
                    guard let animation = layer.animation(forKey: key) else { continue }
                    if animation.duration == .infinity, key.contains("match") || key.contains("Match") {
                        matches += 1
                        continue
                    }
                    var detail = "\(type(of: animation)) key=\(key) dur=\(animation.duration) repeat=\(animation.repeatCount) begin=\(animation.beginTime) removed=\(animation.isRemovedOnCompletion) speed=\(animation.speed)"
                    if let property = animation as? CAPropertyAnimation { detail += " keyPath=\(property.keyPath ?? "-")" }
                    lines.append("  ANIM \(detail) frame=\(layer.frame) :: \(path(of: layer).prefix(260))")
                }
            }
            for sublayer in layer.sublayers ?? [] { walk(sublayer) }
        }
        let all = windows()
        for window in all {
            walk(window.layer)
        }
        let state = "t=\(elapsed) now=\(CACurrentMediaTime()) windows=\(all.count) layers=\(layerCount) infiniteMatch=\(matches)"
        append("DUMP \(state)\n" + lines.joined(separator: "\n") + "\n")
    }
    #endif
}

struct Diag288Inspector<Inspector: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let inspector: () -> Inspector

    func body(content: Content) -> some View {
        if Diag288.noInspector {
            content
        } else {
            content.sectionInspector(isPresented: $isPresented) { inspector() }
        }
    }
}
