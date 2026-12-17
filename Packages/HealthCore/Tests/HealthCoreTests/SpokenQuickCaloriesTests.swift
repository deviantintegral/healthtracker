import Foundation
import Testing
@testable import HealthCore

private let locale = Locale(identifier: "en_CA")
private let metric = SiriAnswers.Units(energy: .kilocalories, weight: .kilograms, locale: locale)
private let kilojoules = SiriAnswers.Units(energy: .kilojoules, weight: .kilograms, locale: locale)

struct SpokenQuickCaloriesTests {
    @Test func eachMarkersMeanPerServing() throws {
        let parsed = try #require(SpokenQuickCalories.parse("2 slices of pizza at 260 calories each"))
        #expect(parsed.name == "Pizza")
        #expect(parsed.servings == 2)
        #expect(parsed.servingName == "slice")
        #expect(parsed.energyKilocalories == 260)
        #expect(parsed.basis == .perServing)

        for item in ["2 slices of pizza at 260 calories", "2 slices of pizza, 260 calories apiece", "2 slices of pizza 260 calories per slice"] {
            #expect(SpokenQuickCalories.parse(item)?.basis == .perServing, "\(item)")
        }
    }

    @Test func totalMarkersMeanTheTotal() throws {
        for item in ["2 slices of pizza, 520 calories in total", "2 slices of pizza, 520 calories total", "two slices of pizza 520 calories altogether", "2 slices of pizza, a total of 520 calories"] {
            let parsed = try #require(SpokenQuickCalories.parse(item), "\(item)")
            #expect(parsed.basis == .total, "\(item)")
            #expect(parsed.servings == 2)
            #expect(parsed.name == "Pizza")
            let quick = try #require(parsed.quickCalories())
            #expect(quick.energyKilocalories == 260)
            #expect(quick.totalKilocalories == 520)
        }
    }

    @Test func moreThanOneServingWithoutAMarkerIsUnclear() throws {
        let parsed = try #require(SpokenQuickCalories.parse("2 slices of pizza, 260 calories"))
        #expect(parsed.basis == .unclear)
        #expect(parsed.quickCalories() == nil)
        #expect(parsed.quickCalories(resolving: .perServing)?.totalKilocalories == 520)
        #expect(parsed.quickCalories(resolving: .total)?.totalKilocalories == 260)
        #expect(parsed.quickCalories(resolving: .unclear) == nil)
    }

    @Test func oneServingIsNeverUnclear() throws {
        let bare = try #require(SpokenQuickCalories.parse("300 calories"))
        #expect(bare.name == nil)
        #expect(bare.servings == 1)
        #expect(bare.servingName == "serving")
        #expect(bare.basis == .perServing)
        #expect(bare.quickCalories()?.displayName == "Quick Calories")

        let coffee = try #require(SpokenQuickCalories.parse("a coffee, 90 calories"))
        #expect(coffee.name == "Coffee")
        #expect(coffee.servings == 1)
        #expect(coffee.basis == .perServing)
        #expect(coffee.energyKilocalories == 90)
    }

    @Test func aWeightOrVolumeIsTheWholeAmountNotServings() throws {
        for (item, name, energy) in [("100 g of rice at 130 calories", "Rice", 130.0), ("250 ml of juice, 110 calories", "Juice", 110), ("8 oz steak 600 calories each", "Steak", 600)] {
            let parsed = try #require(SpokenQuickCalories.parse(item), "\(item)")
            #expect(parsed.name == name, "\(item)")
            #expect(parsed.servings == 1, "\(item)")
            #expect(parsed.servingName == "serving", "\(item)")
            #expect(parsed.quickCalories()?.totalKilocalories == energy, "\(item)")
        }
        // Energy for some other amount isn't worked out.
        #expect(SpokenQuickCalories.parse("50 g of chicken, 165 calories per 100 g") == nil)
        // "in total" before the number leaves nothing in the name.
        #expect(SpokenQuickCalories.parse("2 slices of pizza, in total 500 calories")?.name == "Pizza")
    }

    @Test func kilojoulesAreConverted() throws {
        let parsed = try #require(SpokenQuickCalories.parse("two tacos for 418.4 kilojoules each"))
        #expect(parsed.name == "Tacos")
        #expect(parsed.servings == 2)
        #expect(abs(parsed.energyKilocalories - 100) < 1e-9)
        let kj = try #require(SpokenQuickCalories.parse("a bar with 1000 kJ"))
        #expect(abs(kj.energyKilocalories - 1000 / 4.184) < 1e-9)
        #expect(SpokenQuickCalories.parse("150 kcal")?.energyKilocalories == 150)
        #expect(SpokenQuickCalories.parse("1,200 calories")?.energyKilocalories == 1200)
    }

    @Test func itemsWithoutAStandAloneEnergyPhraseAreNotQuick() {
        for item in ["100 calorie pack", "two calorie bars", "two eggs", "toast", "", "pizza calories", "300 calories of pizza", "2 slices of pizza at 260 calories each and a soda"] {
            #expect(SpokenQuickCalories.parse(item) == nil, "\(item)")
        }
    }

    @Test func answersWordTheQuestionAndTheItem() {
        #expect(SiriAnswers.quickCaloriesBasisQuestion(kilocalories: 260, units: metric) == "Is that 260 calories each, or in total?")
        #expect(SiriAnswers.quickCaloriesBasisQuestion(kilocalories: 100, units: kilojoules) == "Is that 418 kilojoules each, or in total?")
        #expect(SiriAnswers.quickItem(name: "Pizza", servings: 2, servingName: "slice", totalKilocalories: 520, units: metric) == "2 slices of pizza, 520 calories")
        #expect(SiriAnswers.quickItem(name: "Pizza", servings: 1, servingName: "slice", totalKilocalories: 300, units: metric) == "pizza, 300 calories")
        #expect(SiriAnswers.quickItem(name: nil, servings: 1, servingName: "serving", totalKilocalories: 300, units: metric) == "300 calories")
        #expect(SiriAnswers.quickItem(name: nil, servings: 2, servingName: "serving", totalKilocalories: 600, units: metric) == "2 servings, 600 calories")
        #expect(SiriAnswers.quickItem(name: "KFC burger", servings: 1.5, servingName: "serving", totalKilocalories: 600, units: kilojoules) == "1.5 servings of KFC burger, 2,510 kilojoules")
    }
}
