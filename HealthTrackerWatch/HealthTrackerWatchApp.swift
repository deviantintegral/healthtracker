import SwiftUI

/// The Apple Watch companion: today's calories and meals, logging a
/// favourite, recent or searched food, and logging a weight. Everything
/// comes from and goes to the iPhone app over WatchConnectivity.
@main
struct HealthTrackerWatchApp: App {
    @State private var session = WatchSession()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            // The stack shows each page's title (Today, Log, Weight).
            NavigationStack {
                TabView {
                    TodayGlance()
                    FoodLogPage()
                    WeightLogView()
                }
                .tabViewStyle(.verticalPage)
            }
            .environment(session)
            .task { session.start() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                session.requestSnapshot()
            }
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
