import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct ReminderStateTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    private let march1 = LoggedDay(year: 2026, month: 3, day: 1)

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func date(_ iso: String) -> Date {
        try! Date(iso, strategy: .iso8601)
    }

    @Test func countsMealsWithEntriesAndWeightsOfAnyOrigin() throws {
        let oats = Food(name: "Oats", labelBasis: .per100Grams, nutrients: NutrientValues([.energy: 380]))
        context.insert(oats)

        // 1 March, 12:30 and 18:30 in Toronto: a lunch with an entry and an empty dinner.
        let lunch = Meal(timestamp: date("2026-03-01T17:30:00Z"), timeZone: toronto, mealType: .lunch)
        let dinner = Meal(timestamp: date("2026-03-01T23:30:00Z"), timeZone: toronto, mealType: .dinner)
        // 3 March, the day after a two-day range.
        let later = Meal(timestamp: date("2026-03-03T13:00:00Z"), timeZone: toronto, mealType: .breakfast)
        for meal in [lunch, dinner, later] { context.insert(meal) }
        for meal in [lunch, later] {
            let entry = try FoodEntry.make(food: oats, amount: .grams(50))
            context.insert(entry)
            entry.meal = meal
        }

        // 2 March, 07:00 in Toronto, imported from Apple Health.
        try WeightEntry.upsertFromHealth(sampleUUID: UUID(), date: date("2026-03-02T12:00:00Z"), kilograms: 80, sourceName: "Scale", in: context)
        try context.save()

        let state = try ReminderLoggedState.load(from: march1, days: 2, timeZone: toronto, in: context)

        #expect(state == [
            march1: DayLogStatus(loggedMeals: [.lunch]),
            march1.adding(days: 1): DayLogStatus(hasWeight: true),
        ])
    }
}
