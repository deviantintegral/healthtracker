import HealthCore
import SwiftUI

/// The Log page: a Log Food button that opens the food picker, and what
/// became of the last food logged.
struct FoodLogPage: View {
    @Environment(WatchSession.self) private var session
    @State private var isPicking = false

    var body: some View {
        TimelineView(.everyMinute) { context in
            if session.snapshot != nil {
                ScrollView {
                    VStack(spacing: 8) {
                        Button {
                            isPicking = true
                        } label: {
                            Label("Log Food", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("watch-log-food")
                        if let food = session.lastLoggedFood {
                            lastFood(food, now: context.date)
                        }
                    }
                }
            } else {
                OpenOnIPhoneView(state: .noSnapshot)
            }
        }
        .navigationTitle("Log")
        .sheet(isPresented: $isPicking) {
            FoodPicker()
        }
    }
}

extension FoodLogPage {
    /// The last food logged, what became of it, and an Undo while that's
    /// still possible. The Undo is offered until another food is logged, the
    /// app is relaunched or the day changes. It goes by the day of the tap,
    /// not the snapshot's, so a log made in the morning, before the iPhone
    /// has sent today's snapshot, can still be undone.
    @ViewBuilder
    private func lastFood(_ food: WatchSnapshot.Food, now: Date) -> some View {
        let state = session.states[food.id]
        let undone = session.lastFoodUndoID != nil
        VStack(spacing: 2) {
            Text(food.name)
                .font(.headline)
            LogStateLabel(
                state: state,
                successText: undone ? "Deleted" : "Logged",
                queuedText: undone ? "Sent, will delete when your iPhone is nearby" : "Sent, will log when your iPhone is nearby"
            )
            .font(.footnote)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
        if !undone, state == .logged || state == .queued, let request = session.lastFoodRequest,
           LoggedDay(date: request.tappedAt, timeZone: .current) == LoggedDay(date: now, timeZone: .current) {
            Button("Undo") {
                session.undoLastFood()
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("Undo Logging \(food.name)")
            .accessibilityIdentifier("watch-undo-food")
        }
    }
}

/// The favourite and recent foods, and a search of the user's foods and
/// recipes on the iPhone (or of this list when the iPhone isn't nearby).
/// One tap logs the food, with the amount shown, into the current meal and
/// closes the picker.
private struct FoodPicker: View {
    @Environment(WatchSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var search = SearchState.idle

    private enum SearchState: Equatable {
        case idle
        case searching
        /// The iPhone's results.
        case results([WatchSnapshot.Food])
        /// The iPhone didn't answer: this list, filtered on the watch.
        case offline([WatchSnapshot.Food])
    }

    /// Waits for typing to pause before asking the iPhone.
    private static let debounce: Duration = .milliseconds(400)

    var body: some View {
        NavigationStack {
            List {
                // A field in the list rather than `.searchable`, so it's
                // always the first thing on the screen.
                TextField(text: $text, prompt: Text("Search your foods")) {
                    Label("Search", systemImage: "magnifyingglass")
                }
                .accessibilityIdentifier("watch-food-search")
                content
            }
            .navigationTitle("Log Food")
        }
        .task(id: text) {
            await runSearch()
        }
    }

    @ViewBuilder
    private var content: some View {
        let foods = session.snapshot?.foods ?? []
        switch search {
        case .idle:
            if foods.isEmpty {
                Text("Log a food on your iPhone first, or search your foods.")
                    .foregroundStyle(.secondary)
            } else {
                rows(foods)
            }
        case .searching:
            HStack {
                ProgressView()
                    .frame(width: 24)
                Text("Searching on your iPhone…")
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        case .results(let results):
            rowsOrNoMatches(results)
        case .offline(let results):
            Section {
                rowsOrNoMatches(results)
            } header: {
                Label("iPhone not nearby. Showing recent foods only.", systemImage: "iphone.slash")
                    .textCase(nil)
                    .accessibilityIdentifier("watch-search-offline")
            }
        }
    }

    @ViewBuilder
    private func rowsOrNoMatches(_ foods: [WatchSnapshot.Food]) -> some View {
        if foods.isEmpty {
            Text("No matching foods")
                .foregroundStyle(.secondary)
        } else {
            rows(foods)
        }
    }

    private func rows(_ foods: [WatchSnapshot.Food]) -> some View {
        ForEach(foods) { food in
            row(food)
        }
    }

    private func row(_ food: WatchSnapshot.Food) -> some View {
        Button {
            session.log(food)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(food.name)
                        .font(.headline)
                    if food.isFavorite {
                        Spacer(minLength: 4)
                        Image(systemName: "star.fill")
                            .foregroundStyle(.yellow)
                            .accessibilityLabel("Favourite")
                    }
                }
                Text([food.brand, food.amountText].compactMap(\.self).joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityHint("Logs \(food.amountText) to the current meal")
        .accessibilityIdentifier("watch-food-\(food.name)")
    }

    /// Asks the iPhone once typing pauses. `task(id:)` cancels this when the
    /// text changes, so an older search never replaces a newer one.
    private func runSearch() async {
        let query = text.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            search = .idle
            return
        }
        try? await Task.sleep(for: Self.debounce)
        guard !Task.isCancelled else { return }
        search = .searching
        let results = await session.search(query)
        guard !Task.isCancelled else { return }
        if let results {
            search = .results(results)
        } else {
            search = .offline(WatchFoodSearch.filter(session.snapshot?.foods ?? [], text: query))
        }
    }
}
