import Foundation
import Testing
@testable import HealthCore

private let locale = Locale(identifier: "en_CA")
private let metric = SiriAnswers.Units(energy: .kilocalories, weight: .kilograms, locale: locale)
private let imperialKJ = SiriAnswers.Units(energy: .kilojoules, weight: .pounds, locale: locale)

struct SiriAnswersTests {
    @Test func numbersAreRoundedAsTheAppShowsThem() {
        #expect(SiriAnswers.energy(1850.4, units: metric) == "1,850 kcal")
        #expect(SiriAnswers.energy(1850, units: imperialKJ) == "7,740 kJ")
        #expect(SiriAnswers.weight(82.44, units: metric) == "82.4 kg")
        #expect(SiriAnswers.weight(82.4, units: imperialKJ) == "181.7 lb")
    }

    /// Spoken sentences say the energy unit in words, in the user's unit.
    @Test func spokenEnergySaysTheUnitInWords() {
        #expect(SiriAnswers.spokenEnergy(1850.4, units: metric) == "1,850 calories")
        #expect(SiriAnswers.spokenEnergy(1, units: metric) == "1 calorie")
        #expect(SiriAnswers.spokenEnergy(1850, units: imperialKJ) == "7,740 kilojoules")
        #expect(SiriAnswers.spokenEnergy(0.24, units: imperialKJ) == "1 kilojoule")
    }

    @Test func dayAndRangePhrases() {
        let today = LoggedDay(year: 2026, month: 3, day: 10)
        #expect(SiriAnswers.dayPhrase(today, today: today, formattedDate: "Mar 10") == "today")
        #expect(SiriAnswers.dayPhrase(today.adding(days: -1), today: today, formattedDate: "Mar 9") == "yesterday")
        #expect(SiriAnswers.dayPhrase(today.adding(days: -2), today: today, formattedDate: "Mar 8") == "on Mar 8")
        #expect(TrendRange.allCases.map(SiriAnswers.rangePhrase) == ["the past week", "the past 30 days", "the past 6 months", "the past year", "your whole history"])
    }

    @Test func caloriesLeftOverNoGoalAndNothingLogged() {
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 750, hasEntries: true, remaining: .kilocalories(1250), units: metric)
            == "You have 1,250 calories left today.")
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 2120, hasEntries: true, remaining: .kilocalories(-120), units: metric)
            == "You’re 120 calories over your goal today.")
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 1480, hasEntries: true, remaining: .noGoal, units: metric)
            == "You’ve eaten 1,480 calories today. Set a calorie goal in Settings to see what’s left.")
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 0, hasEntries: false, remaining: .kilocalories(2000), units: metric)
            == "You haven’t logged anything today. You have 2,000 calories left.")
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 0, hasEntries: false, remaining: .noGoal, units: metric)
            == "You haven’t logged anything today. Set a calorie goal in Settings to see what’s left.")
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 750, hasEntries: true, remaining: .kilocalories(1250), units: imperialKJ)
            == "You have 5,230 kilojoules left today.")
        // Less than half a unit over rounds to nothing over: still "left".
        #expect(SiriAnswers.caloriesLeft(dayPhrase: "today", eatenKilocalories: 2000, hasEntries: true, remaining: .kilocalories(-0.3), units: metric)
            == "You have 0 calories left today.")
    }

    @Test func nutrientTotals() {
        #expect(SiriAnswers.nutrientTotal(.protein, amount: 54, incomplete: false, dayPhrase: "today", units: metric)
            == "You’ve had 54 g of protein today.")
        #expect(SiriAnswers.nutrientTotal(.protein, amount: 54.04, incomplete: true, dayPhrase: "today", units: metric)
            == "You’ve had at least 54 g of protein today. Some foods don’t list it.")
        #expect(SiriAnswers.nutrientTotal(.sodium, amount: 412.36, incomplete: false, dayPhrase: "today", units: metric)
            == "You’ve had 412.4 mg of sodium today.")
        #expect(SiriAnswers.nutrientTotal(.vitaminC, amount: 30, incomplete: false, dayPhrase: "today", units: metric)
            == "You’ve had 30 mg of Vitamin C today.")
        #expect(SiriAnswers.nutrientTotal(.energy, amount: 1850, incomplete: false, dayPhrase: "today", units: imperialKJ)
            == "You’ve had 7,740 kilojoules of energy today.")
        #expect(SiriAnswers.nutrientTotal(.dietaryFiber, amount: nil, incomplete: false, dayPhrase: "today", units: metric)
            == "None of today’s foods list fibre.")
        #expect(SiriAnswers.nutrientTotal(.dietaryFiber, amount: nil, incomplete: false, hasEntries: false, dayPhrase: "today", units: metric)
            == "You haven’t logged anything today.")
        #expect(SiriAnswers.nutrientTotal(.dietaryFiber, amount: nil, incomplete: false, dayPhrase: "on Mar 8", units: metric)
            == "None of the foods on Mar 8 list fibre.")
    }

    @Test func dayLogGroupsByMealInOrder() {
        let meals = [
            SiriAnswers.LoggedMeal(mealType: .lunch, items: ["Whole wheat bread"]),
            SiriAnswers.LoggedMeal(mealType: .breakfast, items: ["Rolled oats", "Greek yogurt"]),
            SiriAnswers.LoggedMeal(mealType: .breakfast, items: ["Banana"]),
            SiriAnswers.LoggedMeal(mealType: .dinner, items: []),
        ]
        #expect(SiriAnswers.dayLog(meals, meal: nil, dayPhrase: "yesterday")
            == "Yesterday you had Rolled oats, Greek yogurt and Banana for breakfast, and Whole wheat bread for lunch.")
        #expect(SiriAnswers.dayLog(meals, meal: .lunch, dayPhrase: "on Mar 8")
            == "On Mar 8 you had Whole wheat bread for lunch.")
        #expect(SiriAnswers.dayLog(meals + [.init(mealType: .snack, items: ["Apple"])], meal: nil, dayPhrase: "today")
            == "Today you had Rolled oats, Greek yogurt and Banana for breakfast, Whole wheat bread for lunch, and Apple as a snack.")
        #expect(SiriAnswers.dayLog(meals, meal: .dinner, dayPhrase: "yesterday") == "You didn’t log dinner yesterday.")
        #expect(SiriAnswers.dayLog([], meal: nil, dayPhrase: "yesterday") == "You didn’t log anything yesterday.")
    }

    @Test func latestWeightAndTrend() {
        #expect(SiriAnswers.latestWeight(kilograms: 82.4, datePhrase: "today", units: metric) == "Your latest weight is 82.4 kg, from today.")
        #expect(SiriAnswers.latestWeight(kilograms: 82.4, datePhrase: "Mar 8", units: imperialKJ) == "Your latest weight is 181.7 lb, from Mar 8.")
        #expect(SiriAnswers.latestWeight(kilograms: nil, datePhrase: "today", units: metric) == "You haven’t logged a weight yet.")

        #expect(SiriAnswers.weightChange(-1.2, range: .week, units: metric) == "Your weight trend is down 1.2 kg over the past week.")
        #expect(SiriAnswers.weightChange(1, range: .month, units: imperialKJ) == "Your weight trend is up 2.2 lb over the past 30 days.")
        #expect(SiriAnswers.weightChange(-0.04, range: .week, units: metric) == "Your weight trend is steady over the past week.")
        #expect(SiriAnswers.weightChange(nil, range: .week, units: metric) == "There aren’t enough weigh-ins in the past week to show a trend.")
    }

    @Test func averageCalories() {
        let withBudget = CalorieSummary(averageEatenKilocalories: 1920.3, averageBudgetKilocalories: 2000, daysOnBudget: 5, daysWithBudget: 6)
        #expect(SiriAnswers.averageCalories(withBudget, range: .week, units: metric)
            == "Over the past week you averaged 1,920 calories a day, and stayed within your budget on 5 of 6 days.")
        let oneDay = CalorieSummary(averageEatenKilocalories: 1920, averageBudgetKilocalories: 2000, daysOnBudget: 1, daysWithBudget: 1)
        #expect(SiriAnswers.averageCalories(oneDay, range: .week, units: metric)
            == "Over the past week you averaged 1,920 calories a day, and stayed within your budget on 1 of 1 day.")
        let noBudget = CalorieSummary(averageEatenKilocalories: 1920, averageBudgetKilocalories: nil, daysOnBudget: 0, daysWithBudget: 0)
        #expect(SiriAnswers.averageCalories(noBudget, range: .year, units: imperialKJ)
            == "Over the past year you averaged 8,033 kilojoules a day.")
        let nothing = CalorieSummary(averageEatenKilocalories: nil, averageBudgetKilocalories: nil, daysOnBudget: 0, daysWithBudget: 0)
        #expect(SiriAnswers.averageCalories(nothing, range: .week, units: metric)
            == "You haven’t logged enough over the past week to show an average.")
    }

    @Test func changesMadeByVoice() {
        #expect(SiriAnswers.amount(.servings(1, servingName: "1 medium (118 g)"), units: metric) == "1 medium (118 g)")
        #expect(SiriAnswers.amount(.servings(2.5, servingName: "1 slice"), units: metric) == "2.5 × 1 slice")
        #expect(SiriAnswers.amount(.grams(150), units: metric) == "150 g")
        #expect(SiriAnswers.logged(["Banana", "Toast"], mealType: .breakfast, dayPhrase: "today", remaining: .kilocalories(1250), units: metric)
            == "Logged Banana and Toast for breakfast today. You have 1,250 calories left.")
        #expect(SiriAnswers.logged(["Apple"], mealType: .snack, dayPhrase: "today", remaining: .kilocalories(-20), units: metric)
            == "Logged Apple as a snack today. You’re 20 calories over your goal.")
        // Another day, or no goal: no calories left.
        #expect(SiriAnswers.logged(["Apple"], mealType: .lunch, dayPhrase: "yesterday", remaining: .kilocalories(500), units: metric)
            == "Logged Apple for lunch yesterday.")
        #expect(SiriAnswers.logged(["Apple"], mealType: .lunch, dayPhrase: "today", remaining: .noGoal, units: metric)
            == "Logged Apple for lunch today.")
        #expect(SiriAnswers.loggedWeight(82.4, units: imperialKJ) == "Logged 181.7 lb.")
        #expect(SiriAnswers.movedEntry("Banana", mealType: .snack) == "Moved Banana to a snack.")
        #expect(SiriAnswers.openedNewFood("banana bread") == "Add banana bread in New Food, then log it.")
        #expect(SiriAnswers.changedAndMovedEntry("Banana", amount: .grams(150), mealType: .lunch, units: metric)
            == "Changed Banana to 150 g and moved it to lunch.")
        #expect(SiriAnswers.confirmDeleteEntry("Banana", mealType: .breakfast, dayPhrase: "today") == "Delete Banana from breakfast today?")
        #expect(SiriAnswers.foodNotFound("banana bread") == "I couldn’t find banana bread in your foods, so I didn’t log anything. Do you want to add it?")
        #expect(SiriAnswers.askAmount("Toast", servings: [ServingSize(name: "1 slice (35 g)", grams: 35)], canUseGrams: true, canUseMilliliters: false)
            == "How much Toast? For example 1 slice (35 g) or 100 g.")
        #expect(SiriAnswers.healthWeightIsReadOnly(sourceName: "Smart Scale") == "That weight is from Smart Scale. Change or delete it in the Health app.")
    }
}
