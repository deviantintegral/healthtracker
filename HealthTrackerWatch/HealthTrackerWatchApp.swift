import SwiftUI

/// The Apple Watch companion: today's calories, one-tap logging of
/// favourite and recent foods, and logging a weight. Everything comes from
/// and goes to the iPhone app over WatchConnectivity.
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
                    FoodLogList()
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

/// A row's or the Log button's outcome, under it.
struct LogStateLabel: View {
    let state: WatchSession.LogState?

    var body: some View {
        switch state {
        case .sending:
            ProgressView()
                .accessibilityLabel("Sending")
        case .logged:
            Label("Logged", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .queued:
            Text("Sent, will log when your iPhone is nearby")
                .foregroundStyle(.secondary)
        case .failed(let message):
            Text(message)
                .foregroundStyle(.red)
        case nil:
            EmptyView()
        }
    }
}
