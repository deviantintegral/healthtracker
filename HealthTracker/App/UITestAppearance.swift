import CoreFoundation
import Foundation
import Observation
import SwiftUI

/// The colour scheme UI tests force, which a running test can change
/// without relaunching the app. Under `-ui-testing` only.
///
/// It starts from `-ui-appearance dark` (or `light`). A test then posts the
/// Darwin notification `ca.furrypaws.healthtracker.uitest.appearance.dark`
/// (or `.light`), and every view using `uiTestColorScheme()` re-renders in
/// that scheme. Each of those views also carries an invisible marker,
/// identified `ui-appearance-dark` or `ui-appearance-light`, that reports
/// the scheme it is drawn in, so the test knows when the switch has shown.
///
/// On iOS a sheet that is already open follows only if its own content
/// uses `uiTestColorScheme()` (Settings does). Any other sheet keeps the
/// scheme it was presented with, even if the simulator's appearance is
/// switched too, so tests switch before presenting it. On macOS open
/// sheets follow.
///
/// Larger text isn't switched here: `-UIPreferredContentSizeCategoryName`
/// sets it for the whole process, including what UIKit draws.
@MainActor
@Observable
final class UITestAppearance {
    static let shared = UITestAppearance()

    /// The Darwin notification that switches to `appearance` (`dark` or
    /// `light`). The UI tests post the same names.
    nonisolated static func notificationName(_ appearance: String) -> String {
        "ca.furrypaws.healthtracker.uitest.appearance.\(appearance)"
    }

    /// The forced colour scheme, or `nil` to follow the system.
    private(set) var colorScheme: ColorScheme?

    @ObservationIgnored private var isObserving = false

    private init() {
        colorScheme = UITestSeed.isUITesting
            ? Self.colorScheme(named: UserDefaults.standard.string(forKey: UITestSeed.appearanceKey))
            : nil
    }

    /// Listens for a test's switch. Does nothing outside UI tests.
    func startObserving() {
        guard UITestSeed.isUITesting, !isObserving else { return }
        isObserving = true
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        // Darwin notifications carry no payload, so each scheme has its own
        // name. The callback is a C function: it captures nothing and hops
        // to the main actor with the name it received.
        let observer = UnsafeRawPointer(Unmanaged.passUnretained(self).toOpaque())
        for appearance in ["dark", "light"] {
            CFNotificationCenterAddObserver(
                center,
                observer,
                { _, _, name, _, _ in
                    guard let name = name?.rawValue as String?,
                          let appearance = name.split(separator: ".").last.map(String.init)
                    else { return }
                    Task { @MainActor in
                        UITestAppearance.shared.colorScheme = UITestAppearance.colorScheme(named: appearance)
                    }
                },
                Self.notificationName(appearance) as CFString,
                nil,
                .deliverImmediately
            )
        }
    }

    private static func colorScheme(named name: String?) -> ColorScheme? {
        switch name {
        case "dark": .dark
        case "light": .light
        default: nil
        }
    }
}

extension View {
    /// Forces the UI test's colour scheme (`UITestSeed.colorScheme`), and
    /// follows a running test's switch. Outside UI tests it does nothing.
    func uiTestColorScheme() -> some View {
        modifier(UITestColorScheme())
    }
}

private struct UITestColorScheme: ViewModifier {
    func body(content: Content) -> some View {
        content
            // Behind the content, so it never shows in a screenshot.
            .background {
                if UITestSeed.isUITesting {
                    UITestAppearanceMarker()
                }
            }
            .preferredColorScheme(UITestSeed.colorScheme)
    }
}

/// Reports the colour scheme the window is drawn in, for UI tests to wait
/// on after a switch. One point, almost transparent, and behind the content.
private struct UITestAppearanceMarker: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle()
            .fill(Color.black.opacity(0.01))
            .frame(width: 1, height: 1)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier(colorScheme == .dark ? "ui-appearance-dark" : "ui-appearance-light")
    }
}
