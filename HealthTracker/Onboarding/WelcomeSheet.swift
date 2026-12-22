import HealthCore
import SwiftUI

/// What the welcome sheet shows (`Onboarding.launch`). One sheet holds every
/// state, so it stays put when the iCloud check moves on to a page.
struct WelcomeSheet: View {
    @Binding var showTips: Bool

    @Environment(Onboarding.self) private var onboarding: Onboarding?

    var body: some View {
        Group {
            switch onboarding?.launch ?? .full {
            // `none` too: data arrived, and the check stays in view while the
            // sheet closes.
            case .checkingICloud, .none:
                ICloudCheckView { onboarding?.setUpNow() }
            // One case, so moving between them keeps the view's state.
            case .appleHealthOnly, .full:
                WelcomeView(showTips: $showTips)
            }
        }
        #if os(macOS)
        // Short enough, with a page's own button bar below it, to fit the
        // main window's default 640-point height; the pages scroll.
        .frame(width: 520, height: 440)
        #endif
    }
}

/// Shown on a first launch while iCloud may still bring another device's
/// data. Only Set Up Now, or the check ending, leaves it.
private struct ICloudCheckView: View {
    let setUpNow: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .padding(.bottom, 8)
                    // The title says it.
                    .accessibilityHidden(true)
                Text("Checking iCloud for your data…")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("welcome-checking-icloud")
                Text("If you use HealthTracker on another device, your data will appear here.")
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar(progress: nil) {
                Button("Set Up Now", action: setUpNow)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-set-up-now")
            }
        }
        .interactiveDismissDisabled()
        .onAppear {
            AccessibilityNotification.Announcement(String(localized: "Checking iCloud for your data…")).post()
        }
    }
}

#Preview("Checking iCloud") {
    ICloudCheckView {}
}
