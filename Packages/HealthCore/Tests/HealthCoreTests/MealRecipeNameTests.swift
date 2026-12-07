import Foundation
import Testing
@testable import HealthCore

struct MealRecipeNameTests {
    private let utc = TimeZone(identifier: "UTC")!
    private let gb = Locale(identifier: "en_GB")
    private let us = Locale(identifier: "en_US")

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    @Test func aNonBlankNoteIsTheName() {
        let name = MealRecipeName.defaultName(
            note: "  Sunday roast \n", mealType: .dinner, date: date(2026, 12, 6),
            timeZone: utc, now: date(2026, 12, 7), locale: gb)
        #expect(name == "Sunday roast")
    }

    @Test func aBlankOrMissingNoteFallsBackToTypeAndDate() {
        for note in [nil, "", "  \n "] as [String?] {
            let name = MealRecipeName.defaultName(
                note: note, mealType: .lunch, date: date(2026, 12, 6),
                timeZone: utc, now: date(2026, 12, 7), locale: gb)
            #expect(name == "Lunch, 6 Dec")
        }
        let american = MealRecipeName.defaultName(
            note: nil, mealType: .lunch, date: date(2026, 12, 6),
            timeZone: utc, now: date(2026, 12, 7), locale: us)
        #expect(american == "Lunch, Dec 6")
    }

    @Test func theYearIsAddedOnlyForAnotherYear() {
        let sameYear = MealRecipeName.defaultName(
            note: nil, mealType: .snack, date: date(2026, 1, 2),
            timeZone: utc, now: date(2026, 12, 7), locale: gb)
        #expect(!sameYear.contains("2026"))
        let otherYear = MealRecipeName.defaultName(
            note: nil, mealType: .snack, date: date(2025, 12, 31),
            timeZone: utc, now: date(2026, 1, 1), locale: gb)
        #expect(otherYear.hasPrefix("Snack, "))
        #expect(otherYear.contains("2025"))
        #expect(otherYear.contains("31"))
    }

    @Test func theYearComparisonUsesTheTimeZone() {
        // 23:00 UTC on 31 Dec is already 1 Jan in Tokyo, the same year as now.
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        let name = MealRecipeName.defaultName(
            note: nil, mealType: .dinner, date: date(2025, 12, 31, hour: 23),
            timeZone: tokyo, now: date(2026, 6, 1), locale: gb)
        #expect(name == "Dinner, 1 Jan")
    }
}

struct RecipeNameSuggestionTests {
    @Test func inputTrimsDedupesAndCaps() {
        let names = [" Rice ", "rice", "", "  ", "Beans", "RICE", "Salsa"]
        #expect(RecipeNameSuggestion.input(names) == ["Rice", "Beans", "Salsa"])
        let many = (1...20).map { "Food \($0)" }
        #expect(RecipeNameSuggestion.input(many) == Array(many.prefix(12)))
    }

    @Test func cleanTidiesAnAnswer() {
        #expect(RecipeNameSuggestion.clean("Chicken Burrito Bowl") == "Chicken Burrito Bowl")
        #expect(RecipeNameSuggestion.clean("\n  \"Chicken Burrito Bowl.\"  \nextra") == "Chicken Burrito Bowl")
        #expect(RecipeNameSuggestion.clean("\u{201C}Veggie Stir Fry\u{201D}") == "Veggie Stir Fry")
        #expect(RecipeNameSuggestion.clean("'Soup'.") == "Soup")
        #expect(RecipeNameSuggestion.clean(nil) == nil)
        #expect(RecipeNameSuggestion.clean(" \n \"\" ") == nil)
        #expect(RecipeNameSuggestion.clean(String(repeating: "a", count: 61)) == nil)
        #expect(RecipeNameSuggestion.clean(String(repeating: "a", count: 60)) != nil)
    }

    @Test func replacementOnlyWhileTheNameIsUntouched() {
        #expect(RecipeNameSuggestion.replacement(
            for: "\"Burrito Bowl.\"", current: "Lunch, 6 Dec", defaultName: "Lunch, 6 Dec") == "Burrito Bowl")
        #expect(RecipeNameSuggestion.replacement(
            for: "Burrito Bowl", current: "My bowl", defaultName: "Lunch, 6 Dec") == nil)
        #expect(RecipeNameSuggestion.replacement(
            for: "", current: "Lunch, 6 Dec", defaultName: "Lunch, 6 Dec") == nil)
    }
}
