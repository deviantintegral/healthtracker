import Foundation
import Testing
import HealthCore

struct NutrientBreakdownTests {
    private let breakfast = Date(timeIntervalSince1970: 1_800_000_000)
    private var lunch: Date { breakfast.addingTimeInterval(4 * 3600) }
    private var dinner: Date { breakfast.addingTimeInterval(10 * 3600) }

    private func id(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
    }

    private func logged(
        _ n: Int, _ name: String, _ values: [Nutrient: Double],
        meal: MealType = .lunch, at time: Date? = nil, incomplete: Set<Nutrient> = []
    ) -> DayEntry {
        DayEntry(
            id: id(n), name: name, brand: nil, mealType: meal, mealTime: time ?? lunch,
            amount: .grams(100),
            nutrition: LoggedNutrition(nutrients: NutrientValues(values), incomplete: incomplete))
    }

    @Test func contributorsAreOrderedLargestFirstWithSharesSummingToOne() {
        let entries = [
            logged(1, "Rice", [.sodium: 100]),
            logged(2, "Soup", [.sodium: 700]),
            logged(3, "Bread", [.sodium: 200]),
        ]
        let breakdown = NutrientBreakdown.compute(.sodium, entries: entries)
        #expect(breakdown.total == 1000)
        #expect(breakdown.contributions.map(\.entry.name) == ["Soup", "Bread", "Rice"])
        #expect(breakdown.contributions.map(\.share) == [0.7, 0.2, 0.1])
        let shares = breakdown.contributions.compactMap(\.share).reduce(0, +)
        #expect(abs(shares - 1) < 1e-9)
        #expect(!breakdown.isIncomplete)
        #expect(breakdown.notListed.isEmpty)
    }

    @Test func tiesBreakByMealTimeThenNameThenID() {
        let entries = [
            logged(5, "Beta", [.sodium: 50], at: lunch),
            logged(4, "Alpha", [.sodium: 50], at: lunch),
            logged(3, "Alpha", [.sodium: 50], at: lunch),
            logged(6, "Zulu", [.sodium: 50], meal: .breakfast, at: breakfast),
        ]
        let breakdown = NutrientBreakdown.compute(.sodium, entries: entries)
        #expect(breakdown.contributions.map(\.entry.id) == [id(6), id(3), id(4), id(5)])
        // Input order doesn't matter.
        let reversed = NutrientBreakdown.compute(.sodium, entries: entries.reversed())
        #expect(reversed == breakdown)
    }

    @Test func anEntryWithoutTheNutrientIsNotListedAndMakesTheBreakdownIncomplete() {
        let entries = [
            logged(1, "Dinner roll", [.sodium: 100], meal: .dinner, at: dinner),
            logged(2, "Mystery", [.protein: 5], meal: .lunch, at: lunch),
            logged(3, "Water", [:], meal: .breakfast, at: breakfast),
        ]
        let breakdown = NutrientBreakdown.compute(.sodium, entries: entries)
        #expect(breakdown.contributions.map(\.entry.name) == ["Dinner roll"])
        #expect(breakdown.notListed.map(\.name) == ["Water", "Mystery"])
        #expect(breakdown.isIncomplete)
        let daily = DailyNutrition.total(logged: entries.map(\.nutrition))
        #expect(daily.incomplete.contains(.sodium))
        #expect(breakdown.total == daily.totals[.sodium])
    }

    @Test func anIncompleteRecipePortionStaysInContributions() {
        let entries = [
            logged(1, "Stew", [.sodium: 300], incomplete: [.sodium]),
            logged(2, "Toast", [.sodium: 100]),
        ]
        let breakdown = NutrientBreakdown.compute(.sodium, entries: entries)
        #expect(breakdown.contributions.map(\.isIncomplete) == [true, false])
        #expect(breakdown.notListed.isEmpty)
        #expect(breakdown.isIncomplete)
    }

    @Test func aZeroTotalHasNoShares() {
        let entries = [logged(1, "Diet soda", [.sodium: 0]), logged(2, "Tea", [.sodium: 0])]
        let breakdown = NutrientBreakdown.compute(.sodium, entries: entries)
        #expect(breakdown.total == 0)
        #expect(breakdown.contributions.count == 2)
        #expect(breakdown.contributions.allSatisfy { $0.share == nil })
        #expect(NutrientBreakdown.compute(.sodium, entries: []).total == 0)
    }

    @Test func energyBreaksDownLikeAnyNutrient() {
        let entries = [
            logged(1, "Oats", [.energy: 150, .protein: 5], meal: .breakfast, at: breakfast),
            logged(2, "Pasta", [.energy: 450, .protein: 15], meal: .dinner, at: dinner),
        ]
        let breakdown = NutrientBreakdown.compute(.energy, entries: entries)
        #expect(breakdown.total == 600)
        #expect(breakdown.contributions.first?.entry.name == "Pasta")
        #expect(breakdown.contributions.first?.share == 0.75)
    }

    @Test func mealsGroupByTypeAndTimeInTimeOrder() {
        let laterSnack = dinner.addingTimeInterval(3600)
        let entries = [
            logged(1, "Cookie", [.totalSugars: 10], meal: .snack, at: laterSnack),
            logged(2, "Pasta", [.totalSugars: 4], meal: .dinner, at: dinner),
            logged(3, "Sauce", [.totalSugars: 8], meal: .dinner, at: dinner),
            logged(4, "Jam", [.totalSugars: 12], meal: .breakfast, at: breakfast),
            logged(5, "Fruit", [.totalSugars: 6], meal: .snack, at: breakfast),
        ]
        let breakdown = NutrientBreakdown.compute(.totalSugars, entries: entries)
        // Same time: meal type order (breakfast before snack).
        #expect(breakdown.meals.map(\.mealType) == [.breakfast, .snack, .dinner, .snack])
        #expect(breakdown.meals.map(\.mealTime) == [breakfast, breakfast, dinner, laterSnack])
        #expect(breakdown.meals.map(\.amount) == [12, 6, 12, 10])
        #expect(breakdown.meals[2].contributions.map(\.entry.name) == ["Sauce", "Pasta"])
    }

    @Test func totalAndIncompleteMatchDailyNutrition() {
        let entries = [
            logged(1, "A", [.totalFat: 0.1, .protein: 1], meal: .breakfast, at: breakfast),
            logged(2, "B", [.totalFat: 0.2], meal: .lunch, at: lunch, incomplete: [.totalFat]),
            logged(3, "C", [.totalFat: 0.3, .protein: 2], meal: .dinner, at: dinner),
        ]
        let daily = DailyNutrition.total(logged: entries.map(\.nutrition))
        for nutrient in [Nutrient.totalFat, .protein] {
            let breakdown = NutrientBreakdown.compute(nutrient, entries: entries)
            #expect(breakdown.total == daily.totals[nutrient] ?? 0)
            #expect(breakdown.isIncomplete == daily.incomplete.contains(nutrient))
        }
    }

    @Test func aNutrientNoEntryListsIsNotALowerBound() {
        let entries = [
            logged(1, "Apple", [.energy: 95], meal: .breakfast, at: breakfast),
            logged(2, "Tea", [:], meal: .lunch, at: lunch),
        ]
        let breakdown = NutrientBreakdown.compute(.vitaminD, entries: entries)
        let daily = DailyNutrition.total(logged: entries.map(\.nutrition))
        #expect(!breakdown.isListed)
        #expect(!breakdown.isIncomplete)
        #expect(breakdown.isIncomplete == daily.incomplete.contains(.vitaminD))
        #expect(breakdown.total == 0)
        #expect(breakdown.notListed.map(\.name) == ["Apple", "Tea"])
    }

    @Test func aMealTypeBreaksDownOnlyItsOwnEntries() {
        let entries = [
            logged(1, "Toast", [.energy: 150], meal: .breakfast, at: breakfast),
            logged(2, "Eggs", [.energy: 140], meal: .breakfast, at: breakfast),
            logged(3, "Salad", [.energy: 470], meal: .lunch, at: lunch),
            logged(4, "Coffee", [:], meal: .breakfast, at: breakfast),
        ]
        let breakdown = NutrientBreakdown.compute(.energy, entries: entries, mealType: .breakfast)
        #expect(breakdown.total == 290)
        #expect(breakdown.contributions.map(\.entry.name) == ["Toast", "Eggs"])
        #expect(breakdown.notListed.map(\.name) == ["Coffee"])
        #expect(breakdown.isIncomplete)
        #expect(breakdown.meals.map(\.mealType) == [.breakfast])
    }
}
