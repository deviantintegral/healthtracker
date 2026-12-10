import SwiftUI

/// The Apple Watch companion: today's calories and meals, logging a
/// favourite, recent or searched food, and logging a weight. Everything
/// comes from and goes to the iPhone app over WatchConnectivity.
@main
struct HealthTrackerWatchApp: App {
    /// The watch app's pages, so a complication can open Today.
    enum Page: Hashable {
        case today, log, weight
    }

    @State private var session: WatchSession
    @State private var page = Page.today
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Activated here, not in the window's `.task`, so a background
        // launch for a complication update also receives it.
        let session = WatchSession()
        session.start()
        _session = State(initialValue: session)
    }

    var body: some Scene {
        WindowGroup {
            // The stack shows each page's title (Today, Log, Weight).
            NavigationStack {
                TabView(selection: $page) {
                    TodayGlance()
                        .tag(Page.today)
                    FoodLogPage()
                        .tag(Page.log)
                    WeightLogView()
                        .tag(Page.weight)
                }
                .tabViewStyle(.verticalPage)
            }
            .environment(session)
            .onOpenURL { url in
                if url == WatchSnapshotFile.todayURL {
                    page = .today
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                session.requestSnapshot()
            }
        }
        // The iPhone's complication updates wake the app in the background.
        .backgroundTask(.watchConnectivity) { [session] in
            await session.receivePendingContent()
        }
    }
}

/// Shown until the iPhone has sent anything.
struct OpenOnIPhoneView: View {
    var body: some View {
        ContentUnavailableView {
            Label("Open HealthTracker on your iPhone", systemImage: "iphone")
        }
    }
}

/// The outcome of a logged food, the weight's Log button or a weight edit.
struct LogStateLabel: View {
    let state: WatchSession.LogState?
    /// What a success says: "Logged", or "Saved" for an edit.
    var successText = "Logged"
    /// What the iPhone will do with a queued request: "log", or "save"
    /// for an edit.
    var queuedVerb = "log"

    var body: some View {
        switch state {
        case .sending:
            ProgressView()
                .accessibilityLabel("Sending")
        case .logged:
            Label(successText, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .queued:
            Text("Sent, will \(queuedVerb) when your iPhone is nearby")
                .foregroundStyle(.secondary)
        case .failed(let message):
            Text(message)
                .foregroundStyle(.red)
        case nil:
            EmptyView()
        }
    }
}
