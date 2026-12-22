import HealthCore
import SwiftUI

/// The Apple Watch companion: today's calories and meals, logging a
/// favourite, recent or searched food or quick calories, and logging a
/// weight. Everything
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

/// A waiting state: what the page is waiting for and how to fix it. Log and
/// Weight show it until the iPhone has sent anything; Today also shows it
/// when the snapshot is an earlier day's. The title and message come from
/// the state; a current state has none, so it draws nothing.
struct OpenOnIPhoneView: View {
    let state: WatchGlanceState

    var body: some View {
        if let title = state.title, let message = state.message {
            ScrollView {
                ContentUnavailableView {
                    Label(title, systemImage: "iphone")
                } description: {
                    Text(message)
                }
            }
            .accessibilityIdentifier("watch-waiting")
        } else {
            EmptyView()
        }
    }
}

/// The outcome of a logged food or quick calories (or its undo), the
/// weight's Log button or a weight edit.
struct LogStateLabel: View {
    let state: WatchSession.LogState?
    /// What a success says: "Logged", "Saved" for an edit, or "Deleted" for
    /// an undo.
    var successText = "Logged"
    /// What a queued request says: the iPhone will log it, save it (an
    /// edit) or delete it (an undo).
    var queuedText = "Sent, will log when your iPhone is nearby"

    var body: some View {
        switch state {
        case .sending:
            ProgressView()
                .accessibilityLabel("Sending")
        case .logged:
            Label(successText, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .queued:
            Text(queuedText)
                .foregroundStyle(.secondary)
        case .failed(let message):
            Text(message)
                .foregroundStyle(.red)
        case nil:
            EmptyView()
        }
    }
}
