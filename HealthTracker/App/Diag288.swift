import SwiftUI
#if os(iOS)
import UIKit
import ObjectiveC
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
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            FileManager.default.createFile(atPath: dumpPath, contents: data)
        }
    }

    private static func animationClasses() -> [String] {
        var count: UInt32 = 0
        guard let list = objc_copyClassList(&count) else { return [] }
        defer { free(UnsafeMutableRawPointer(list)) }
        var names: [String] = []
        for index in 0..<Int(count) {
            let name = String(cString: class_getName(list[index]))
            if name.contains("InProcessAnimation") || name.contains("AnimationsIdle") || name.contains("XCTAnimation") {
                names.append(name)
            }
        }
        return names.sorted()
    }

    @MainActor
    private static func windows() -> [UIWindow] {
        var result = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        let selector = NSSelectorFromString("allWindowsIncludingInternalWindows:onlyVisibleWindows:")
        if UIWindow.responds(to: selector),
           let more = (UIWindow.self as AnyObject).perform(selector, with: true, with: true)?.takeUnretainedValue() as? [UIWindow] {
            for window in more where !result.contains(window) { result.append(window) }
        }
        return result
    }

    @MainActor
    private static func dump() {
        var lines: [String] = []
        let elapsed = String(format: "%.1f", Date().timeIntervalSince(started))
        var layerCount = 0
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
                    var detail = "\(type(of: animation)) key=\(key) dur=\(animation.duration) repeat=\(animation.repeatCount) repeatDur=\(animation.repeatDuration) begin=\(animation.beginTime) removed=\(animation.isRemovedOnCompletion) fill=\(animation.fillMode.rawValue) speed=\(animation.speed)"
                    if let property = animation as? CAPropertyAnimation { detail += " keyPath=\(property.keyPath ?? "-")" }
                    lines.append("  ANIM \(detail) frame=\(layer.frame) hidden=\(layer.isHidden) opacity=\(layer.opacity) :: \(path(of: layer))")
                }
            }
            for sublayer in layer.sublayers ?? [] { walk(sublayer) }
        }
        let all = windows()
        for window in all {
            lines.append(" WINDOW \(type(of: window)) hidden=\(window.isHidden) level=\(window.windowLevel.rawValue)")
            walk(window.layer)
        }
        var state = "t=\(elapsed) now=\(CACurrentMediaTime()) windows=\(all.count) layers=\(layerCount)"
        let inBlock = NSSelectorFromString("_isInAnimationBlock")
        if UIView.responds(to: inBlock) {
            state += " inAnimationBlock=\((UIView.self as AnyObject).perform(inBlock) != nil)"
        }
        for name in ["_UIInProcessAnimationManager", "UIViewInProcessAnimationManager"] {
            guard let cls = NSClassFromString(name) as? NSObject.Type else { continue }
            for getter in ["sharedManager", "sharedInstance"] where cls.responds(to: NSSelectorFromString(getter)) {
                if let manager = cls.perform(NSSelectorFromString(getter))?.takeUnretainedValue() as? NSObject {
                    state += " \(name)=\(manager.debugDescription)"
                    var count: UInt32 = 0
                    if let ivars = class_copyIvarList(type(of: manager), &count) {
                        for index in 0..<Int(count) {
                            guard let cName = ivar_getName(ivars[index]) else { continue }
                            let ivarName = String(cString: cName)
                            let encoding = ivar_getTypeEncoding(ivars[index]).map { String(cString: $0) } ?? "?"
                            state += " \(ivarName):\(encoding)"
                        }
                        free(ivars)
                    }
                }
            }
        }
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
