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
                ICloudCheckView(note: onboarding?.iCloudNote ?? .firstMinute) { onboarding?.setUpNow() }
                    .onAppear { onboarding?.checkDidAppear() }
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
    let note: ICloudCheckNote
    let setUpNow: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                    .padding(.bottom, 8)
                    // The title says it.
                    .accessibilityHidden(true)
                Text("Syncing with iCloud…")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("welcome-checking-icloud")
                Text(noteText)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("welcome-icloud-note")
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
        // One announcement for both: a second would cut off the first.
        .onAppear {
            let title = String(localized: "Syncing with iCloud…")
            AccessibilityNotification.Announcement(title + " " + noteText).post()
        }
        .onChange(of: noteText) {
            AccessibilityNotification.Announcement(noteText).post()
        }
    }

    private var noteText: String {
        switch note {
        case .firstMinute: String(localized: "This can take a minute.")
        case .offline: String(localized: "You’re offline. Syncing continues when you’re back online.")
        case .slow: String(localized: "The first sync on a new device can take a while.")
        }
    }
}

#Preview("Checking iCloud") {
    ICloudCheckView(note: .firstMinute) {}
}
