import Foundation
import Testing
import HealthCore

private let us = Locale(identifier: "en_US")
private let toronto = TimeZone(identifier: "America/Toronto")!
private let day = LoggedDay(year: 2026, month: 3, day: 10)

private func date(_ iso8601: String) -> Date {
    try! Date(iso8601, strategy: .iso8601)
}

/// 10:12 in Toronto on `day`.
private let morning = date("2026-03-10T14:12:00Z")

private func snapshot(
    eaten: Double = 1180,
    goal: Double? = 2000,
    active: Double? = nil,
    entries: [NutrientValues] = [NutrientValues([.protein: 62, .totalCarbohydrate: 140.25, .totalFat: 38])],
    day: LoggedDay = day,
    unit: EnergyUnit = .kilocalories,
    createdAt: Date = morning
) -> WidgetSnapshot {
    WidgetSnapshot(
        day: day,
        eatenKilocalories: eaten,
        goalKilocalories: goal,
        remaining: .compute(goal: goal, eaten: eaten, active: active),
        nutrition: DailyNutrition.total(of: entries),
        hasEntries: !entries.isEmpty,
        energyUnit: unit,
        createdAt: createdAt
    )
}

private func calories(_ snapshot: WidgetSnapshot?, now: Date = morning, timeZone: TimeZone = toronto) -> WidgetCalories {
    WidgetCalories(snapshot: snapshot, now: now, timeZone: timeZone, locale: us)
}

struct WidgetCaloriesTests {
    /// The widget, the watch face and the watch's Today page say the same.
    @Test func figuresReadAsTheWatchComplicationDoes() {
        for (eaten, goal, active, unit) in [
            (1180, 2000, nil, EnergyUnit.kilocalories),
            (2120, 2000, nil, .kilocalories),
            (2120, 2000, 200, .kilocalories),
            (1850, nil, 300, .kilocalories),
            (1000, 2000, nil, .kilojoules),
        ] as [(Double, Double?, Double?, EnergyUnit)] {
            let watch = WatchSnapshot(
                day: day, eatenKilocalories: eaten, goalKilocalories: goal,
                remaining: .compute(goal: goal, eaten: eaten, active: active),
                createdAt: morning, energyUnit: unit, weightUnit: .kilograms, latestWeight: nil, foods: []
            )
            let widget = calories(snapshot(eaten: eaten, goal: goal, active: active, unit: unit))
            #expect(widget.state == .current)
            #expect(widget.figures == WatchComplication(snapshot: watch, locale: us))
        }
        #expect(calories(snapshot()).inline == "820 kcal left")
        #expect(calories(snapshot(eaten: 2120)).inline == "120 kcal over")
        #expect(calories(snapshot()).asOf?.hasPrefix("As of 10:12") == true)
    }

    @Test func macrosAreExactLowerBoundsOrNotListed() {
        let exact = calories(snapshot())
        #expect(exact.macros.map(\.name) == ["Protein", "Carbohydrate", "Fat"])
        #expect(exact.macros.map(\.value) == ["62 g", "140.2 g", "38 g"])

        // The second food lists only fat, and neither lists carbohydrate.
        let partial = calories(snapshot(entries: [
            NutrientValues([.protein: 62, .totalFat: 30]),
            NutrientValues([.totalFat: 8]),
        ]))
        #expect(partial.macros.map(\.value) == ["≥ 62 g", "Not listed", "38 g"])
        #expect(partial.accessibilityLabel(includingDetails: true).contains("Protein at least 62 g, Carbohydrate not listed, Fat 38 g"))
        #expect(!partial.accessibilityLabel(includingDetails: false).contains("Protein"))

        #expect(calories(snapshot(eaten: 0, entries: [])).macros.map(\.value) == ["0 g", "0 g", "0 g"])
    }

    @Test func anotherDaysFiguresAreNeverShown() {
        // A second before midnight in Toronto, then midnight.
        let midnight = date("2026-03-11T04:00:00Z")
        #expect(calories(snapshot(), now: midnight.addingTimeInterval(-1)).state == .current)
        let waiting = calories(snapshot(), now: midnight)
        #expect(waiting.state == .waiting)
        // In a time zone where it's already tomorrow, and back in one where
        // the snapshot's day hasn't started.
        #expect(calories(snapshot(), now: morning, timeZone: TimeZone(identifier: "Pacific/Kiritimati")!).state == .waiting)
        #expect(calories(snapshot(day: day.adding(days: 1))).state == .waiting)

        #expect(waiting.title == "Waiting for Today’s Calories")
        #expect(waiting.message == "Open HealthTracker to update")
        #expect(calories(nil).state == .noData)
        #expect(calories(nil).message == "Open HealthTracker to see today’s calories")
        for empty in [waiting, calories(nil), .placeholder] {
            let texts = [empty.figures.shortValue, empty.inline, empty.title, empty.message ?? "", empty.accessibilityLabel(includingDetails: true)]
            let digits = texts.joined().filter(\.isNumber)
            #expect(digits.isEmpty)
            #expect(empty.macros.isEmpty)
            #expect(empty.asOf == nil)
            #expect(empty.figures.gaugeFraction == nil)
        }
        #expect(WidgetCalories.placeholder.message == nil)
    }

    @Test func theTimelineEndsTheDayAtMidnight() {
        let timeline = WidgetTimeline(snapshot: snapshot(), now: morning, timeZone: toronto, locale: us)
        #expect(timeline.entries.map(\.calories.state) == [.current, .waiting])
        #expect(timeline.entries.map(\.date) == [morning, date("2026-03-11T04:00:00Z")])
        #expect(timeline.refresh == date("2026-03-11T04:00:00Z"))

        // 8 March 2026 has 23 hours in Toronto.
        let short = LoggedDay(year: 2026, month: 3, day: 8)
        let start = date("2026-03-08T05:00:00Z")
        let clocks = WidgetTimeline(snapshot: snapshot(day: short), now: start, timeZone: toronto, locale: us)
        #expect(clocks.entries.map(\.date) == [start, start.addingTimeInterval(23 * 3600)])

        // Yesterday's: one waiting entry, until the app writes or tomorrow.
        let old = WidgetTimeline(snapshot: snapshot(day: day.adding(days: -1)), now: morning, timeZone: toronto, locale: us)
        #expect(old.entries.map(\.calories.state) == [.waiting])
        #expect(old.refresh == date("2026-03-11T04:00:00Z"))

        // After a restart the file can't be read until the first unlock.
        let none = WidgetTimeline(snapshot: nil, now: morning, timeZone: toronto, locale: us)
        #expect(none.entries.map(\.calories.state) == [.noData])
        #expect(none.refresh == morning.addingTimeInterval(3600))
    }

    @Test func onlyAChangeThatShowsOrAnHourReplacesTheSnapshot() {
        let last = snapshot(active: 100)
        let soon = morning.addingTimeInterval(600)
        #expect(snapshot().replaces(nil))
        // Active Energy moved by less than a shown digit.
        #expect(!snapshot(active: 100.2, createdAt: soon).replaces(last))
        #expect(snapshot(active: 102, createdAt: soon).replaces(last))
        #expect(snapshot(active: 100, unit: .kilojoules, createdAt: soon).replaces(last))
        #expect(snapshot(active: 100, day: day.adding(days: 1), createdAt: soon).replaces(last))
        #expect(snapshot(active: 100, entries: [NutrientValues([.protein: 70])], createdAt: soon).replaces(last))
        // "As of" keeps moving, and a clock set back is put right.
        #expect(snapshot(active: 100, createdAt: morning.addingTimeInterval(3601)).replaces(last))
        #expect(snapshot(active: 100, createdAt: morning.addingTimeInterval(-3601)).replaces(last))
    }

    @Test func theFileHoldsOnlyTheFiguresAndRejectsOtherVersions() throws {
        let original = snapshot()
        let data = try original.encoded()
        #expect(try WidgetSnapshot.decode(data) == original)
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == [
            "formatVersion", "day", "eatenKilocalories", "goalKilocalories", "remainingKilocalories",
            "protein", "carbohydrate", "fat", "energyUnit", "createdAt",
        ])
        object["formatVersion"] = 99
        let newer = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: (any Error).self) { try WidgetSnapshot.decode(newer) }
    }

    @Test func onlyTheTodayLinkOpensToday() {
        #expect(WidgetLink.opensToday(WidgetLink.today))
        #expect(!WidgetLink.opensToday(URL(string: "healthtracker://foods")!))
        #expect(!WidgetLink.opensToday(URL(filePath: "/tmp/today")))
    }
}
