import HealthCore
import HealthStore
import SwiftData
import SwiftUI
#if os(iOS)
import HealthSync
#endif

/// The welcome, shown once per device as a sheet on the main window
/// (`RootView`, in `WelcomeSheet`): what the app does, privacy and a
/// medical disclaimer, then optional setup pages (Apple Health on iPhone
/// and iPad, Units, Profile with the current weight, then Weight Goal with
/// its result, the daily goal and Show Tips). Which pages, in what order,
/// their "Step N of M" and the last button's Skip or Done are
/// `OnboardingRules`. The pages write only through the sections Settings
/// uses and the welcome's Current Weight. The sheet records that it was
/// seen when it closes, however it closes, so this view never calls
/// `finishWelcome` itself.
///
/// The number fields save by themselves, also as their page closes, so
/// Continue, Back and Done keep a number that was just typed. Skip Setup and
/// the last page's Skip throw it away instead, after asking
/// (`OnboardingRules.skipConfirmation`, `UnsavedFields`; issue #346).
///
/// When another device's data arrived through iCloud
/// (`WelcomeLaunch.appleHealthOnly`), the Apple Health page is all there is.
struct WelcomeView: View {
    /// The Show Tips toggle. `RootView` keeps it, so its `onDismiss` can pass
    /// the final value to `Onboarding.finishWelcome(showTips:)`.
    @Binding var showTips: Bool

    /// Closes the sheet. Read here, outside the stack, so the pages close the
    /// sheet rather than pop themselves.
    @Environment(\.dismiss) private var dismiss
    /// Optional, so previews without one don't crash: they get every page.
    @Environment(Onboarding.self) private var onboarding: Onboarding?
    #if os(iOS)
    /// Optional, so previews without a coordinator don't crash.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @State private var isConnecting = false
    #else
    private let isConnecting = false
    @Environment(\.undoManager) private var undoManager
    #endif

    @State private var path: [WelcomeStep] = []
    /// The pages, fixed when the intro is left: connecting Apple Health must
    /// not remove its own page from under the user.
    @State private var frozenSteps: [WelcomeStep]?
    /// Loaded by the Weight Goal section, as in Settings.
    @State private var weightGoalStatus: WeightGoalStatus?
    /// What the goal pages started from, taken when Profile first shows, so
    /// the last button reads Done only once something was entered.
    @State private var snapshot: GoalSnapshot?
    /// The number fields holding a typed value they haven't saved, which the
    /// fields report and Skip asks about.
    @State private var unsavedFields = UnsavedFields()
    /// Set while Skip asks: what skipping would lose.
    @State private var skipConfirmation: WelcomeSkipConfirmation?
    /// Whether the offer of the data from iCloud is on screen.
    @State private var syncedDataOffered = false

    // What the snapshot compares, read live.
    @Query(sort: [SortDescriptor(\UserProfile.updatedAt, order: .reverse), SortDescriptor(\UserProfile.createdAt)])
    private var profiles: [UserProfile]
    @Query private var latestWeights: [WeightEntry]
    @Query private var weightGoals: [WeightGoal]
    @Query(CalorieGoal.history) private var calorieGoals: [CalorieGoal]

    init(showTips: Binding<Bool>) {
        _showTips = showTips
        var latest = WeightEntry.newestFirst
        latest.fetchLimit = 1
        _latestWeights = Query(latest)
    }

    var body: some View {
        NavigationStack(path: $path) {
            root
                .navigationDestination(for: WelcomeStep.self) { step in
                    page(for: step)
                        #if os(iOS)
                        .navigationSubtitle(progressText(step) ?? "")
                        #endif
                        .toolbar {
                            // Trailing on iPhone and iPad, clear of Back and
                            // the title; the Mac keeps it on Escape.
                            #if os(iOS)
                            ToolbarItem(placement: .topBarTrailing) {
                                skipSetup
                            }
                            #else
                            ToolbarItem(placement: .cancellationAction) {
                                skipSetup
                            }
                            #endif
                        }
                }
        }
        .environment(unsavedFields)
        .alert(
            "Are you sure you want to skip setup?",
            isPresented: Binding(get: { skipConfirmation != nil }, set: { if !$0 { skipConfirmation = nil } }),
            presenting: skipConfirmation
        ) { _ in
            Button("Skip", role: .destructive) {
                // Nothing more is saved, so the typed values go with the sheet.
                unsavedFields.discard()
                dismiss()
            }
            .accessibilityIdentifier("welcome-confirm-skip")
            Button("Cancel", role: .cancel) { unsavedFields.release() }
                .accessibilityIdentifier("welcome-cancel-skip")
        } message: { confirmation in
            switch confirmation {
            case .profile: Text("Any changes to your profile will be lost.")
            case .goals: Text("Any changes to your goals will be lost.")
            }
        }
        // The user's data arrived from another device while they were setting
        // up. It waits for Skip's question and for Apple Health.
        .alert("Use Your Data from iCloud?", isPresented: $syncedDataOffered) {
            Button("Use iCloud Data", role: .destructive, action: useSyncedData)
                .accessibilityIdentifier("welcome-use-icloud-data")
            Button("Continue Setup", role: .cancel) {
                onboarding?.keepSettingUp()
                unsavedFields.release()
            }
            .accessibilityIdentifier("welcome-continue-setup")
        } message: {
            Text("Your data from another device has arrived. If you use it, anything you entered here is deleted. If you continue setup, the profile and goals you enter here replace the ones from that device.")
        }
        .task(id: canOfferSyncedData) {
            guard canOfferSyncedData else { return }
            // Lets Skip's question finish closing first.
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, canOfferSyncedData else { return }
            // As for Skip: the question can take focus from a field, which
            // would save its value.
            unsavedFields.hold()
            syncedDataOffered = true
        }
        // Skip Setup is a toolbar button that sets `skipConfirmation`; see
        // `observes(_:)` (issue #34).
        .observes(skipConfirmation)
        .accessibilityIdentifier("welcome-sheet")
    }

    private var canOfferSyncedData: Bool {
        onboarding?.offersSyncedData == true && skipConfirmation == nil && !isConnecting
    }

    /// Leaves the welcome to the other device's data. Undo of what was typed
    /// here goes too: there's nothing left for it to change.
    private func useSyncedData() {
        unsavedFields.discard()
        undoManager?.removeAllActions()
        onboarding?.useSyncedData()
        // The Apple Health page, if it's still to come, is the root.
        path = []
    }

    private var onlyAppleHealth: Bool { onboarding?.launch == .appleHealthOnly }

    @ViewBuilder
    private var root: some View {
        if onlyAppleHealth {
            appleHealth
        } else {
            intro
        }
    }

    private var skipSetup: some View {
        Button("Skip Setup") { skip() }
            #if os(iOS)
            // Only true on the Apple Health page, until it moves on.
            .disabled(isConnecting)
            #endif
            .accessibilityIdentifier("welcome-skip-setup")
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
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar(progress: nil) {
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
        case .profile:
            profile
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
                Text("HealthTracker can read your weight and activity from Apple Health, to help manage your daily calorie goal. It can also write the weights and food you log back to Apple Health, so you can see them in other apps.")
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Apple Health")
        .navigationBarTitleDisplayMode(.inline)
        // Leaving now would not stop the connection. Hiding Back also stops
        // the swipe back.
        .navigationBarBackButtonHidden(isConnecting)
        .interactiveDismissDisabled(isConnecting)
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar(progress: progressText(.appleHealth)) {
                // In the bar, so large text never scrolls it out of sight.
                if isConnecting {
                    connectingProgress
                }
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

    /// Shown while connecting: the first sync can take a while.
    private var connectingProgress: some View {
        VStack(spacing: 4) {
            ProgressView("Connecting to Apple Health…")
            Text("This can take a minute.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("welcome-connecting")
    }

    /// Asks for access, fills the profile's empty fields from Health, then
    /// moves on whether or not access was granted.
    private func connectHealth() {
        isConnecting = true
        AccessibilityNotification.Announcement(String(localized: "Connecting to Apple Health…")).post()
        Task {
            await healthSync?.connect()
            if let fromHealth = await healthSync?.readProfile() {
                modelContext.fillProfile(from: fromHealth, undoManager: undoManager)
            }
            isConnecting = false
            // Show Welcome and Tips Again meanwhile put the intro here.
            guard onlyAppleHealth || path.last == .appleHealth else { return }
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
            WelcomeButtonBar(progress: progressText(.units)) {
                Button("Continue") { advance(from: .units) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-continue")
            }
        }
    }

    /// The current weight and what the maintenance estimate needs, saved
    /// before Weight Goal opens, so its result appears right under the goal.
    private var profile: some View {
        Form {
            WelcomeCurrentWeightSection()
            ProfileSettingsSection()
        }
        .formStyle(.grouped)
        .numberFieldForm()
        .navigationTitle("Profile")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear(perform: takeSnapshot)
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar(progress: progressText(.profile)) {
                Button("Continue") { advance(from: .profile) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-continue")
            }
        }
    }

    /// The goal, its result with Use This Goal, the daily goal (for a goal
    /// without a target date), then Show Tips.
    private var weightGoal: some View {
        Form {
            Section {
                Text("Optional. You can change these later in Settings > My Goals.")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("welcome-goal-note")
            }
            WeightGoalSettingsSection(status: $weightGoalStatus)
            WeightGoalResultSection(status: weightGoalStatus)
            GoalSettingsSection(status: weightGoalStatus, showsFooter: false)
            Section {
                Toggle("Show Tips", isOn: $showTips)
                    .accessibilityIdentifier("welcome-show-tips")
            } footer: {
                Text("A short tip appears the first time you open each screen.")
            }
        }
        .formStyle(.grouped)
        .numberFieldForm()
        .navigationTitle("Weight Goal")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear(perform: takeSnapshot)
        .safeAreaInset(edge: .bottom) {
            WelcomeButtonBar(progress: progressText(.weightGoal)) {
                Button(finishTitle) { finishSetup() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("welcome-done")
            }
        }
    }

    // MARK: Progress and the last button

    /// "Step 2 of 3" for a setup page; nil for the intro and for the Apple
    /// Health page alone.
    private func progressText(_ step: WelcomeStep) -> String? {
        guard !onlyAppleHealth else { return nil }
        return OnboardingRules.progress(of: step, in: frozenSteps ?? currentSteps).map {
            String(localized: "Step \($0.number) of \($0.total)")
        }
    }

    /// What the goal pages compare against to tell Skip from Done.
    private struct GoalSnapshot {
        let profile: BodyProfile
        let latestWeight: PersistentIdentifier?
        let latestKilograms: Double?
    }

    private var liveSnapshot: GoalSnapshot {
        GoalSnapshot(
            profile: profiles.first?.profile ?? BodyProfile(),
            latestWeight: latestWeights.first?.persistentModelID,
            latestKilograms: latestWeights.first?.kilograms)
    }

    /// Taken once, when the first goal page shows.
    private func takeSnapshot() {
        if snapshot == nil { snapshot = liveSnapshot }
    }

    /// Skip or Done, from what is saved. A number still being typed doesn't
    /// count, so Skip asks before losing one.
    private var finish: WelcomeFinish {
        let live = liveSnapshot
        let start = snapshot ?? live
        return OnboardingRules.finishTitle(
            hasWeightGoal: !weightGoals.isEmpty,
            hasDailyGoal: CalorieGoalSelector.goal(for: .today, in: calorieGoals.map(\.record)) != nil,
            profileChanged: live.profile != start.profile,
            weightChanged: live.latestWeight != start.latestWeight || live.latestKilograms != start.latestKilograms)
    }

    private var finishTitle: LocalizedStringKey {
        switch finish {
        case .skip: return "Skip"
        case .done: return "Done"
        }
    }

    /// The last button. Done closes the welcome, and a number just typed is
    /// saved as its page closes. Skip asks first when there is one.
    private func finishSetup() {
        switch finish {
        case .skip: skip()
        case .done: advance(from: .weightGoal)
        }
    }

    /// Skip Setup and the last page's Skip: closes the welcome, after asking
    /// when a number field on the page holds a typed value that isn't saved.
    private func skip() {
        guard let confirmation = OnboardingRules.skipConfirmation(
            on: path.last, hasTypedValue: !unsavedFields.isEmpty)
        else {
            dismiss()
            return
        }
        // Showing the question can take focus from the field, which would
        // save its value: hold saves until the question is answered.
        unsavedFields.hold()
        skipConfirmation = confirmation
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
        guard !onlyAppleHealth else {
            dismiss()
            return
        }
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
struct WelcomeButtonBar<Content: View>: View {
    /// "Step 2 of 3", shown here on the Mac, where a sheet has no subtitle;
    /// iPhone and iPad show it under the navigation title.
    let progress: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 8) {
            #if os(macOS)
            if let progress {
                Text(progress)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("welcome-progress")
            }
            #endif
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
