import HealthCore
import HealthStore
import SwiftUI
#if os(iOS)
import HealthSync
#endif

/// The welcome, shown once per device as a sheet on the main window
/// (`RootView`): what the app does, privacy and a medical disclaimer, then
/// optional setup pages (Apple Health on iPhone and iPad, Units, Weight
/// Goal). Which pages and in what order is `OnboardingRules`. The sheet
/// records that it was seen when it closes, however it closes, so this view
/// never calls `finishWelcome` itself.
struct WelcomeView: View {
    /// The Show Tips toggle. `RootView` keeps it, so its `onDismiss` can pass
    /// the final value to `Onboarding.finishWelcome(showTips:)`.
    @Binding var showTips: Bool

    /// Closes the sheet. Read here, outside the stack, so the pages close the
    /// sheet rather than pop themselves.
    @Environment(\.dismiss) private var dismiss
    #if os(iOS)
    /// Optional, so previews without a coordinator don't crash.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?
    @State private var isConnecting = false
    #endif

    @State private var path: [WelcomeStep] = []
    /// The pages, fixed when the intro is left: connecting Apple Health must
    /// not remove its own page from under the user.
    @State private var frozenSteps: [WelcomeStep]?
    /// Loaded by the Weight Goal section, as in Settings.
    @State private var weightGoalStatus: WeightGoalStatus?

    var body: some View {
        NavigationStack(path: $path) {
            intro
                .navigationDestination(for: WelcomeStep.self) { step in
                    page(for: step)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Skip Setup") { dismiss() }
                                    .accessibilityIdentifier("welcome-skip-setup")
                            }
                        }
                }
        }
        .accessibilityIdentifier("welcome-sheet")
        #if os(macOS)
        // Short enough, with the sheet's own Skip Setup bar below it, to fit
        // the main window's default 640-point height; the pages scroll.
        .frame(width: 520, height: 440)
        #endif
    }

    // MARK: Pages

    private var intro: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Welcome to HealthTracker")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 20) {
                    WelcomePoint(
                        systemImage: "fork.knife",
                        title: "Log Your Day",
                        message: "Log what you eat and what you weigh.")
                    WelcomePoint(
                        systemImage: "chart.line.uptrend.xyaxis",
                        title: "See Your Progress",
                        message: "See your trends and set goals.")
                    WelcomePoint(
                        systemImage: "lock.shield",
                        title: "Private by Design",
                        message: privacyMessage)
                }

                VStack(alignment: .leading, spacing: 16) {
                    MedicalDisclaimer()
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("welcome-disclaimer")

                    Toggle("Show Tips", isOn: $showTips)
                        .accessibilityIdentifier("welcome-show-tips")
                    Text("A short tip appears the first time you open each screen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar {
                Button("Get Started") { advance(from: .intro) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-get-started")
            }
        }
    }

    private var privacyMessage: LocalizedStringKey {
        #if HEALTHTRACKER_CLOUDKIT
        "Your data stays on your devices and in your own iCloud account. There are no accounts and no servers."
        #else
        "Your data stays on this device. There are no accounts and no servers."
        #endif
    }

    @ViewBuilder
    private func page(for step: WelcomeStep) -> some View {
        switch step {
        case .intro:
            EmptyView()
        case .appleHealth:
            appleHealth
        case .units:
            units
        case .weightGoal:
            weightGoal
        }
    }

    #if os(iOS)
    private var appleHealth: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.red)
                    .accessibilityHidden(true)
                Text("HealthTracker can read your weight and Active Energy from Apple Health, and write the weights and food you log.")
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar {
                Button("Connect Apple Health") { connectHealth() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isConnecting)
                    .accessibilityIdentifier("welcome-connect-health")
                Button("Not Now") { advance(from: .appleHealth) }
                    .buttonStyle(.borderless)
                    .disabled(isConnecting)
                    .accessibilityIdentifier("welcome-not-now")
            }
        }
    }

    /// Asks for access, then moves on whether or not it was granted.
    private func connectHealth() {
        isConnecting = true
        Task {
            await healthSync?.connect()
            isConnecting = false
            advance(from: .appleHealth)
        }
    }
    #else
    /// The Mac has no Health store, so `OnboardingRules` never lists the page.
    private var appleHealth: some View {
        EmptyView()
    }
    #endif

    private var units: some View {
        Form {
            UnitsSettingsSection()
        }
        .formStyle(.grouped)
        .navigationTitle("Units")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar {
                Button("Continue") { advance(from: .units) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-continue")
            }
        }
    }

    private var weightGoal: some View {
        Form {
            Section {
                Text("Set a goal weight to get a recommended daily goal. You can change it later in Settings.")
                    .foregroundStyle(.secondary)
            }
            WeightGoalSettingsSection(status: $weightGoalStatus)
            ProfileSettingsSection()
        }
        .formStyle(.grouped)
        .navigationTitle("Weight Goal")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar {
                Button("Done") { advance(from: .weightGoal) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-done")
            }
        }
    }

    // MARK: Navigation

    /// The pages for this device now.
    private var currentSteps: [WelcomeStep] {
        #if os(iOS)
        OnboardingRules.steps(
            healthAvailable: healthSync?.isAvailable ?? false,
            healthConnected: healthSync?.isConnected ?? false)
        #else
        OnboardingRules.steps(healthAvailable: false, healthConnected: false)
        #endif
    }

    /// Goes to the page after `step`, or closes the sheet after the last.
    private func advance(from step: WelcomeStep) {
        let steps = frozenSteps ?? currentSteps
        frozenSteps = steps
        if let next = OnboardingRules.step(after: step, in: steps) {
            path.append(next)
        } else {
            dismiss()
        }
    }
}

/// One intro point: a symbol, a short heading and a sentence.
private struct WelcomePoint: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The buttons pinned under a page, so large text never pushes them out of
/// reach of a scrolling page.
private struct WelcomeButtonBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 8) {
            content
        }
        .controlSize(.large)
        .frame(maxWidth: 560)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }
}

#Preview {
    WelcomeView(showTips: .constant(true))
        .modelContainer(AppStore.makeContainer(.inMemory))
}
