import Foundation
import Testing
@testable import HealthCore

struct AddFoodTextTests {
    private let us = Locale(identifier: "en_US")
    private let today = LoggedDay(year: 2026, month: 12, day: 16)

    @Test func theDestinationNamesTheMealAndTheDay() {
        #expect(AddFoodText.destination(mealType: .lunch, day: today, today: today, locale: us) == "Lunch · Today")
        #expect(AddFoodText.destination(mealType: .dinner, day: today.adding(days: -1), today: today, locale: us) == "Dinner · Yesterday")
        #expect(AddFoodText.destination(mealType: .breakfast, day: LoggedDay(year: 2026, month: 12, day: 15).adding(days: -7), today: today, locale: us)
            == "Breakfast · Tue, Dec 8")
        // Across New Year, yesterday is still "Yesterday"; older days get
        // their year.
        let newYear = LoggedDay(year: 2027, month: 1, day: 1)
        #expect(AddFoodText.destination(mealType: .snack, day: LoggedDay(year: 2026, month: 12, day: 31), today: newYear, locale: us) == "Snack · Yesterday")
        #expect(AddFoodText.destination(mealType: .snack, day: LoggedDay(year: 2026, month: 12, day: 15), today: newYear, locale: us)
            == "Snack · Tue, Dec 15, 2026")
    }

    @Test func theCatalogueCountRoundsDownToTheThousand() {
        #expect(AddFoodText.catalogueCount(0, locale: us) == "0")
        #expect(AddFoodText.catalogueCount(999, locale: us) == "999")
        #expect(AddFoodText.catalogueCount(1000, locale: us) == "1,000")
        #expect(AddFoodText.catalogueCount(12_000, locale: us) == "12,000")
        #expect(AddFoodText.catalogueCount(12_345, locale: us) == "12,000+")
        #expect(AddFoodText.catalogueCount(1_001, locale: us) == "1,000+")
    }
}
