import Foundation
import HealthCore
import HealthStore
import SwiftData
import Testing
@testable import HealthTracker

/// The updater against an in-memory store and a temporary file.
@MainActor
struct WidgetUpdaterTests {
    private final class Counter {
        var reloads = 0
    }

    @Test func aSaveReplacesTheFileAndReloadsOnlyWhenFiguresChange() async throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = container.mainContext
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let counter = Counter()
        let updater = WidgetUpdater(container: container, url: url, debounce: .zero) { counter.reloads += 1 }

        updater.start()
        #expect(WidgetSnapshotFile.load(from: url)?.eatenKilocalories == 0)
        #expect(counter.reloads == 1)

        // Weight isn't on the widget.
        context.insert(WeightEntry(kilograms: 80))
        try context.save()
        updater.update()
        #expect(counter.reloads == 1)

        let soup = Food(name: "Soup", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 50, .protein: 4]))
        let lunch = Meal(timestamp: .now, timeZone: .current, mealType: .lunch)
        context.insert(soup)
        context.insert(lunch)
        let entry = try FoodEntry.make(food: soup, amount: .grams(300))
        context.insert(entry)
        entry.meal = lunch
        try context.save()

        // The save's notification writes it, without a call.
        let deadline = ContinuousClock.now + .seconds(10)
        while WidgetSnapshotFile.load(from: url)?.eatenKilocalories != 150, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        let written = try #require(WidgetSnapshotFile.load(from: url))
        #expect(written.eatenKilocalories == 150)
        #expect(written.protein.grams == 12)
        #expect(counter.reloads == 2)
    }
}
