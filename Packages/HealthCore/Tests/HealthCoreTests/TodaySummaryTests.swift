import Testing
import HealthCore

/// Today's per-meal-type energy and the Calories Remaining or Over figure.
struct MealTypeEnergyTests {
    private func meal(_ type: MealType, _ entries: [NutrientValues]) -> MealTypeEnergy.LoggedMeal {
        MealTypeEnergy.LoggedMeal(mealType: type, entries: entries.map { LoggedNutrition(nutrients: $0) })
    }

    private func energy(_ rows: [MealTypeEnergy], _ type: MealType) -> MealTypeEnergy.Energy? {
        rows.first { $0.mealType == type }?.energy
    }

    @Test func anEmptyDayHasEveryTypeWithNothingLogged() {
        let rows = MealTypeEnergy.rows(for: [])
        #expect(rows.map(\.mealType) == MealType.allCases)
        #expect(rows.allSatisfy { $0.energy == .nothingLogged })
    }

    @Test func mealsOfOneTypeAreSummedAndEmptyMealsCountAsNothingLogged() {
        let rows = MealTypeEnergy.rows(for: [
            meal(.snack, [NutrientValues([.energy: 95])]),
            meal(.breakfast, [NutrientValues([.energy: 150]), NutrientValues([.energy: 146])]),
            meal(.snack, [NutrientValues([.energy: 190])]),
            // A saved meal whose entries were all deleted.
            meal(.dinner, []),
        ])
        #expect(rows.map(\.mealType) == MealType.allCases)
        #expect(energy(rows, .breakfast) == .kilocalories(296, atLeast: false))
        #expect(energy(rows, .snack) == .kilocalories(285, atLeast: false))
        #expect(energy(rows, .dinner) == .nothingLogged)
        #expect(energy(rows, .lunch) == .nothingLogged)
    }

    @Test func entriesWithoutEnergyAreUnknownOrALowerBound() {
        let rows = MealTypeEnergy.rows(for: [
            // Nothing lists energy.
            meal(.lunch, [NutrientValues([.protein: 20])]),
            // Only some entries list it, so the total is at least this.
            meal(.dinner, [NutrientValues([.energy: 620]), NutrientValues([.protein: 3])]),
            meal(.dinner, [NutrientValues([.energy: 100])]),
        ])
        #expect(energy(rows, .lunch) == .unknown)
        #expect(energy(rows, .dinner) == .kilocalories(720, atLeast: true))
    }

    @Test func aRecipePortionWithPartialEnergyIsALowerBound() {
        let partial = LoggedNutrition(nutrients: NutrientValues([.energy: 300]), incomplete: [.energy])
        let rows = MealTypeEnergy.rows(for: [MealTypeEnergy.LoggedMeal(mealType: .lunch, entries: [partial])])
        #expect(energy(rows, .lunch) == .kilocalories(300, atLeast: true))
    }
}

struct RemainingCaloriesDisplayTests {
    @Test func remainingOrOverTheGoal() {
        #expect(RemainingCalories.compute(goal: nil, eaten: 500, active: 300).display == .noGoal)
        #expect(RemainingCalories.compute(goal: 2000, eaten: 1500, active: 350).display == .remaining(850))
        // Exactly at the goal still reads as remaining.
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2000, active: nil).display == .remaining(0))
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2600, active: 350).display == .over(250))
        // Under half a kilocalorie over shows as 0 remaining, never "0 over".
        #expect(RemainingCalories.compute(goal: 2000, eaten: 2000.4, active: nil).display == .remaining(0))
    }
}
