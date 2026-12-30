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

        // Active Energy the main context has loaded, changed in another
        // context as Apple Health sync does, is read at once.
        let today = LoggedDay(date: .now, timeZone: .current)
        try CalorieGoal.set(kilocalories: 2000, from: today, timeZone: .current, in: context)
        let loaded = try DailyActivityStore.upsert(day: today, timeZone: .current, activeKilocalories: 100, in: context)
        try context.save()
        updater.update()
        #expect(loaded.activeKilocalories == 100)
        #expect(WidgetSnapshotFile.load(from: url)?.remainingKilocalories == 1950)
        let health = ModelContext(container)
        try DailyActivityStore.upsert(day: today, timeZone: .current, activeKilocalories: 300, in: health)
        try health.save()
        updater.update()
        #expect(WidgetSnapshotFile.load(from: url)?.remainingKilocalories == 2150)

        // Opening the app reloads the widget even when nothing changed.
        let reloads = counter.reloads
        updater.update()
        #expect(counter.reloads == reloads)
        updater.update(alwaysReloads: true)
        #expect(counter.reloads == reloads + 1)
    }
}
