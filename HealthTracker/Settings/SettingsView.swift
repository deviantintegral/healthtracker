import HealthCore
import HealthStore
import SwiftUI

/// Shared settings content: a tabbed Settings window on macOS (⌘,) and a
/// sheet presented from Today on iOS, with a list of panes. Debug builds
/// without iCloud add Developer to Backup & Restore.
struct SettingsView: View {
    #if os(iOS)
    @Environment(\.dismiss) private var dismiss
    /// Optional, so previews without one don't crash.
    @Environment(ReminderRouter.self) private var reminderRouter: ReminderRouter?
    /// The panes pushed on the stack.
    @State private var path: [SettingsPane]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// `initialPane` opens Settings with that pane already pushed.
    init(initialPane: SettingsPane? = nil) {
        _path = State(initialValue: initialPane.map { [$0] } ?? [])
    }
    /// Optional too. Show Welcome and Tips Again closes this sheet so
    /// RootView can present the welcome.
    @Environment(Onboarding.self) private var onboarding: Onboarding?
    #else
    @Environment(SettingsSelection.self) private var selection
    #endif
    /// Set by Settings > Backup & Restore; `backupFlow` runs it in this window.
    @State private var dataAction: DataAction?
    #if DEBUG && !HEALTHTRACKER_CLOUDKIT
    /// Settings > Backup & Restore > Developer > Sample Data; `sampleDataFlow` runs it.
    @State private var sampleDataRequested = false
    @State private var isFillingSampleData = false
    #endif

    var body: some View {
        #if os(macOS)
        @Bindable var selection = selection
        TabView(selection: $selection.pane) {
            ForEach(SettingsPane.available) { pane in
                Tab(pane.title, systemImage: pane.systemImage, value: pane) {
                    paneView(pane)
                }
            }
        }
        .frame(width: 480, height: 600)
        #else
        NavigationStack(path: $path) {
            Form {
                ForEach(SettingsPane.available) { pane in
                    NavigationLink(value: pane) {
                        // Without its icon, which makes the title wrap and
                        // hyphenate, at accessibility sizes.
                        if dynamicTypeSize.isAccessibilitySize {
                            Text(pane.title)
                        } else {
                            Label(pane.title, systemImage: pane.systemImage)
                        }
                    }
                    .accessibilityIdentifier(pane.accessibilityIdentifier)
                }
            }
            .accessibilityIdentifier("settings-root")
            .navigationTitle("Settings")
            .navigationDestination(for: SettingsPane.self) { pane in
                paneView(pane)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        // A tapped reminder closes Settings, wherever it was opened from,
        // so the reminder's form can open.
        .onAppear {
            reminderRouter?.openSettingsSheets += 1
            closeForTappedReminder()
        }
        .onDisappear { reminderRouter?.openSettingsSheets -= 1 }
        .onChange(of: reminderRouter?.pending) { closeForTappedReminder() }
        .onChange(of: onboarding?.welcomeRequested) {
            if onboarding?.welcomeRequested == true { dismiss() }
        }
        #endif
    }

    @ViewBuilder
    private func paneView(_ pane: SettingsPane) -> some View {
        switch pane {
        case .myGoals:
            MyGoalsSettingsView()
                .paneForm(pane)
        case .reminders:
            #if os(iOS)
            Form { RemindersSettingsSection() }
                .paneForm(pane)
            #else
            EmptyView()
            #endif
        case .units:
            Form { UnitsSettingsSection() }
                .paneForm(pane)
        case .health:
            Form { HealthSettingsSection() }
                .paneForm(pane)
        case .backup:
            Form {
                ICloudSyncSection()
                DataSettingsSection(request: $dataAction)
                #if DEBUG && !HEALTHTRACKER_CLOUDKIT
                DeveloperSettingsSection(request: $sampleDataRequested, isFilling: isFillingSampleData)
                #endif
            }
            .paneForm(pane)
            .backupFlow(request: $dataAction)
            #if DEBUG && !HEALTHTRACKER_CLOUDKIT
            .sampleDataFlow(request: $sampleDataRequested, isFilling: $isFillingSampleData)
            #endif
        case .about:
            AboutSettingsView()
                .paneForm(pane)
        }
    }
}

private extension View {
    /// Every pane's form: its identifier and title, grouped on the Mac.
    @ViewBuilder
    func paneForm(_ pane: SettingsPane) -> some View {
        #if os(macOS)
        accessibilityIdentifier("settings-form")
            .navigationTitle(pane.title)
            .formStyle(.grouped)
        #else
        accessibilityIdentifier("settings-form")
            .navigationTitle(pane.title)
            .modifier(PaneTitleDisplay(pane: pane))
            .numberFieldForm()
        #endif
    }
}

#if os(iOS)
/// Backup & Restore's large title doesn't fit at accessibility text sizes
/// and would be cut; the inline one reads whole.
private struct PaneTitleDisplay: ViewModifier {
    let pane: SettingsPane

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.navigationBarTitleDisplayMode(
            pane == .backup && dynamicTypeSize.isAccessibilitySize ? .inline : .automatic
        )
    }
}

extension SettingsView {
    private func closeForTappedReminder() {
        if reminderRouter?.pending != nil { dismiss() }
    }
}
#endif

extension Bundle {
    /// The app's marketing version, such as "0.1.0".
    var marketingVersion: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    /// The version as shown to the user: the marketing version, followed by
    /// the commit hash in Debug builds, such as "0.1.0 (abc1234-dirty)", and
    /// otherwise by the build number, such as "0.1.0 (202612221930)".
    /// Backups record `marketingVersion`, not this.
    var displayVersion: String {
        version(commit: object(forInfoDictionaryKey: "HTGitCommit") as? String)
    }

    /// Whether `displayVersion` names a commit instead of the build number.
    var displaysCommit: Bool {
        displayVersion != version(commit: nil)
    }

    private func version(commit: String?) -> String {
        BuildVersion.display(
            marketingVersion: marketingVersion,
            build: object(forInfoDictionaryKey: "CFBundleVersion") as? String,
            commit: commit
        )
    }
}
