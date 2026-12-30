import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct UserDataTests {
    private let container: ModelContainer
    private let context: ModelContext

    init() throws {
        container = try HealthStoreContainer.make(.inMemory)
        context = ModelContext(container)
    }

    @Test func anEmptyStoreAndASavedFoodAreNotSetUp() throws {
        #expect(try !UserData.exists(in: context))

        context.insert(Food(name: "Oats"))
        try context.save()
        #expect(try !UserData.exists(in: context))
    }

    @Test(arguments: ["profile", "weight goal", "daily goal", "nutrient goal", "weigh-in", "food entry"])
    func anyOneRecordMeansSetUp(record: String) throws {
        let day = LoggedDay(year: 2026, month: 3, day: 1)
        let model: any PersistentModel = switch record {
        case "profile": UserProfile()
        case "weight goal": WeightGoal(goalKilograms: 60, startKilograms: nil, targetDay: nil, timeZone: .gmt)
        case "daily goal": CalorieGoal(effectiveFrom: day, kilocalories: 2000)
        case "nutrient goal": NutrientGoal(
            nutrientRaw: Nutrient.protein.rawValue, amount: 120, effectiveFrom: day, timeZone: .gmt)
        case "weigh-in": WeightEntry(kilograms: 70)
        default: try FoodEntry.make(
            food: Food(name: "Oats", labelBasis: .per100Grams), amount: .grams(50))
        }
        context.insert(model)
        try context.save()

        #expect(try UserData.exists(in: context))
    }
}
