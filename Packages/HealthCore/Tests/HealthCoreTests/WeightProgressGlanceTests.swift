import Foundation
import Testing
import HealthCore

/// Plan 77's Today and Weight rules: the calorie bar's share, the sum's
/// signed energies and the Weight history's month sections.
struct WeightProgressGlanceTests {
    @Test(arguments: [
        // (goal, eaten, active, budget, share)
        (nil, 500.0, 300.0, nil, nil),            // no goal: no bar
        (2000.0, 500.0, nil, 2000.0, 0.25),       // no activity data: goal alone
        (2000.0, 882.0, 616.0, 2616.0, 882.0 / 2616.0), // under
        (2000.0, 2616.0, 616.0, 2616.0, 1.0),     // exactly at
        (2000.0, 3000.0, 616.0, 2616.0, 1.0),     // over: full
        (0.0, 0.0, nil, 0.0, 0.0),                // zero budget, nothing eaten
        (0.0, 10.0, nil, 0.0, 1.0),               // zero budget, something eaten
    ] as [(Double?, Double, Double?, Double?, Double?)])
    func calorieBudget(goal: Double?, eaten: Double, active: Double?, budget: Double?, share: Double?) throws {
        let value = CalorieBudget(goal: goal, eaten: eaten, active: active)
        #expect(value.budgetKilocalories == budget)
        if let share {
            #expect(abs(try #require(value.eatenShare) - share) < 0.0001)
            // Agrees with the remaining figure: budget − eaten = remaining.
            if case .kilocalories(let remaining) = RemainingCalories.compute(goal: goal, eaten: eaten, active: active) {
                #expect(try #require(value.budgetKilocalories) - eaten == remaining)
            }
        } else {
            #expect(value.eatenShare == nil)
        }
    }

    @Test func signedEnergyInEitherUnit() {
        let locale = Locale(identifier: "en_CA")
        #expect(EnergyUnit.kilocalories.signedText(kilocalories: -882, locale: locale) == "\u{2212}882 kcal")
        #expect(EnergyUnit.kilocalories.signedText(kilocalories: 1616, locale: locale) == "+1,616 kcal")
        #expect(EnergyUnit.kilocalories.signedText(kilocalories: 0.2, locale: locale) == "0 kcal")
        #expect(EnergyUnit.kilojoules.signedText(kilocalories: -100, locale: locale) == "\u{2212}418 kJ")
    }

    @Test func monthSectionsNewestFirstAcrossAYear() {
        let toronto = TimeZone(identifier: "America/Toronto")!
        let locale = Locale(identifier: "en_CA")
        func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 7) -> Date {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = toronto
            return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
        }
        // Newest first, as the Weight list sorts them. 11 pm on Dec 31 in
        // Toronto is already January in UTC, but stays in December here.
        let dates = [date(2027, 1, 2), date(2026, 12, 31, hour: 23), date(2026, 12, 1), date(2026, 11, 30)]
        let sections = MonthSections.group(dates, date: { $0 }, timeZone: toronto, locale: locale)
        #expect(sections.map(\.title) == ["January 2027", "December 2026", "November 2026"])
        #expect(sections.map(\.items.count) == [1, 2, 1])
        #expect(sections[1].items == [dates[1], dates[2]])
        #expect(sections.map(\.id) == [202701, 202612, 202611])
    }

    @Test func weightRowDayLabels() {
        // Weight rows reuse the Log's day wording (`DayLabel`).
        let today = LoggedDay(year: 2026, month: 12, day: 16)
        #expect(DayLabel(today, today: today) == .today)
        #expect(DayLabel(today.adding(days: -1), today: today) == .yesterday)
        #expect(DayLabel(LoggedDay(year: 2026, month: 3, day: 2), today: today) == .date(includesYear: false))
        #expect(DayLabel(LoggedDay(year: 2025, month: 12, day: 14), today: today) == .date(includesYear: true))
    }
}
