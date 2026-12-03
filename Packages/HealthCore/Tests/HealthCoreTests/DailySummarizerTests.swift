import Foundation
import Testing
@testable import HealthCore

struct DailySummarizerTests {
    private static func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private static func date(
        _ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int
    ) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func summarizesMultipleDaysSortedAscending() {
        let cal = Self.calendar("UTC")
        let samples = [
            HealthSample(date: Self.date(cal, 2026, 3, 2, 9, 0), value: 10),
            HealthSample(date: Self.date(cal, 2026, 3, 1, 8, 0), value: 4),
            HealthSample(date: Self.date(cal, 2026, 3, 2, 18, 0), value: 30),
            HealthSample(date: Self.date(cal, 2026, 3, 1, 20, 0), value: 2),
            HealthSample(date: Self.date(cal, 2026, 3, 2, 12, 0), value: 20),
        ]

        let summaries = DailySummarizer.summarize(samples, calendar: cal)

        #expect(summaries.count == 2)
        guard summaries.count == 2 else { return }

        let first = summaries[0]
        #expect(first.day.year == 2026 && first.day.month == 3 && first.day.day == 1)
        #expect(first.count == 2)
        #expect(first.total == 6)
        #expect(first.minimum == 2)
        #expect(first.maximum == 4)
        #expect(first.average == 3)

        let second = summaries[1]
        #expect(second.day.year == 2026 && second.day.month == 3 && second.day.day == 2)
        #expect(second.count == 3)
        #expect(second.total == 60)
        #expect(second.minimum == 10)
        #expect(second.maximum == 30)
        #expect(second.average == 20)
    }

    @Test func groupsByDayInCalendarTimeZone() {
        let toronto = Self.calendar("America/Toronto")
        // 23:30 on Mar 1 and 00:30 on Mar 2 local are only an hour apart but on
        // different local days. 00:10 and 23:50 on Mar 3 local span different
        // UTC days (00:10 EST is 05:10 UTC; 23:50 EST is 04:50 UTC next day)
        // but share one local day.
        let samples = [
            HealthSample(date: Self.date(toronto, 2026, 3, 1, 23, 30), value: 1),
            HealthSample(date: Self.date(toronto, 2026, 3, 2, 0, 30), value: 2),
            HealthSample(date: Self.date(toronto, 2026, 3, 3, 0, 10), value: 3),
            HealthSample(date: Self.date(toronto, 2026, 3, 3, 23, 50), value: 4),
        ]

        let summaries = DailySummarizer.summarize(samples, calendar: toronto)

        #expect(summaries.map(\.day.day) == [1, 2, 3])
        #expect(summaries.map(\.count) == [1, 1, 2])
        #expect(summaries.map(\.total) == [1, 2, 7])
    }

    @Test func emptyInputReturnsEmpty() {
        #expect(DailySummarizer.summarize([], calendar: Self.calendar("UTC")).isEmpty)
    }
}
