import Foundation
import Testing
import HealthCore

private let us = Locale(identifier: "en_US")
private let day = LoggedDay(year: 2026, month: 3, day: 10)

private func snapshot(
    eaten: Double,
    goal: Double? = 2000,
    remaining: Double? = nil,
    day: LoggedDay = day,
    unit: EnergyUnit = .kilocalories
) -> WatchSnapshot {
    let left: RemainingCalories = goal.map { .kilocalories(remaining ?? ($0 - eaten)) } ?? .noGoal
    return WatchSnapshot(
        day: day,
        eatenKilocalories: eaten,
        goalKilocalories: goal,
        remaining: left,
        createdAt: Date(timeIntervalSince1970: 1_800_000_000),
        energyUnit: unit,
        weightUnit: .kilograms,
        latestWeight: nil,
        foods: []
    )
}

struct WatchComplicationTests {
    @Test func leftOverNoGoalAndKilojoules() {
        let left = WatchComplication(snapshot: snapshot(eaten: 1180), locale: us)
        #expect(left.label == "Left")
        #expect(left.value == "820 kcal")
        #expect(left.shortValue == "820")
        #expect(left.inline == "820 kcal left")
        #expect(left.title == "Left 820 kcal")
        #expect(left.detail == "1,180 eaten of 2,000 kcal")
        #expect(left.caption == "left")
        #expect(left.gaugeFraction == 0.59)
        #expect(!left.isOver)
        #expect(left.hasData)

        // The circular and corner families say "over" too, so a full ring
        // with 120 doesn't read as 120 left.
        let over = WatchComplication(snapshot: snapshot(eaten: 2120), locale: us)
        #expect(over.label == "Over")
        #expect(over.value == "120 kcal")
        #expect(over.shortValue == "120")
        #expect(over.caption == "over")
        #expect(over.inline == "120 kcal over")
        #expect(over.gaugeFraction == 1)
        #expect(over.isOver)

        // Active energy can leave calories left although the goal is passed:
        // the ring measures the day's allowance, so it isn't full yet.
        let earned = WatchComplication(snapshot: snapshot(eaten: 2120, remaining: 80), locale: us)
        #expect(earned.label == "Left")
        #expect(earned.gaugeFraction == 2120.0 / 2200.0)

        let noGoal = WatchComplication(snapshot: snapshot(eaten: 1850, goal: nil), locale: us)
        #expect(noGoal.label == "Eaten")
        #expect(noGoal.value == "1,850 kcal")
        #expect(noGoal.inline == "1,850 kcal eaten")
        #expect(noGoal.caption == "eaten")
        #expect(noGoal.detail == nil)
        #expect(noGoal.gaugeFraction == nil)

        let kilojoules = WatchComplication(snapshot: snapshot(eaten: 1000, goal: 2000, unit: .kilojoules), locale: us)
        #expect(kilojoules.value == "4,184 kJ")
        #expect(kilojoules.shortValue == "4,184")
        #expect(kilojoules.inline == "4,184 kJ left")
        #expect(kilojoules.detail == "4,184 eaten of 8,368 kJ")
    }

    @Test func noSnapshotAndOldDay() {
        let none = WatchComplication(snapshot: nil, locale: us)
        #expect([none.value, none.shortValue, none.inline].allSatisfy { $0 == "—" })
        #expect(!none.hasData)
        #expect(none.caption.isEmpty)
        // Rectangular and corner say what it is and what to do.
        #expect(none.label == "Calories")
        #expect(none.title == "Calories")
        #expect(none.detail == "Open HealthTracker on your iPhone")
        #expect(none.gaugeFraction == nil)
        #expect(!none.isOver)

        // An old day's figures show as they are.
        let old = WatchComplication(snapshot: snapshot(eaten: 500, day: LoggedDay(year: 2020, month: 1, day: 1)), locale: us)
        #expect(old.inline == "1,500 kcal left")

        // A zero goal never divides by zero.
        #expect(WatchComplication(snapshot: snapshot(eaten: 100, goal: 0), locale: us).gaugeFraction == 1)
    }

    @Test func accessibilityLabelSpellsOutTheFigures() {
        #expect(WatchComplication(snapshot: snapshot(eaten: 1180), locale: us).accessibilityLabel == "820 kcal left, 1,180 eaten of 2,000 kcal")
        #expect(WatchComplication(snapshot: snapshot(eaten: 1850, goal: nil), locale: us).accessibilityLabel == "1,850 kcal eaten")
        #expect(WatchComplication(snapshot: nil, locale: us).accessibilityLabel == "No calorie data yet")
    }

    /// With a goal the second line names the unit, since the ring's figure
    /// is bare; without one the figure itself has it (issue #359).
    @Test(arguments: [
        (EnergyUnit.kilocalories, "1,180 eaten of 2,000 kcal", "2,120 eaten of 2,000 kcal", "1,850 kcal", "kcal"),
        (EnergyUnit.kilojoules, "4,937 eaten of 8,368 kJ", "8,870 eaten of 8,368 kJ", "7,740 kJ", "kJ"),
    ])
    func everyStateNamesTheUnit(unit: EnergyUnit, underDetail: String, overDetail: String, noGoalValue: String, symbol: String) {
        let under = WatchComplication(snapshot: snapshot(eaten: 1180, unit: unit), locale: us)
        #expect(under.detail == underDetail)
        #expect(under.title.hasSuffix(" \(symbol)"))
        #expect(under.accessibilityLabel.hasSuffix(underDetail))

        let over = WatchComplication(snapshot: snapshot(eaten: 2120, unit: unit), locale: us)
        #expect(over.detail == overDetail)
        #expect(over.title.hasSuffix(" \(symbol)"))
        #expect(over.inline.hasSuffix(" \(symbol) over"))
        #expect(over.accessibilityLabel.hasSuffix(overDetail))

        let noGoal = WatchComplication(snapshot: snapshot(eaten: 1850, goal: nil, unit: unit), locale: us)
        #expect(noGoal.value == noGoalValue)
        #expect(noGoal.title == "Eaten \(noGoalValue)")
        #expect(noGoal.accessibilityLabel == "\(noGoalValue) eaten")
    }

    @Test func pushOnlyWhenTheFiguresChange() {
        let base = snapshot(eaten: 1180)
        let figures = WatchComplication.Figures(base)
        #expect(WatchComplication.needsPush(base, lastPushed: nil))
        #expect(!WatchComplication.needsPush(base, lastPushed: figures))
        // Something the complication doesn't draw changes nothing.
        var other = base
        other.createdAt = base.createdAt.addingTimeInterval(600)
        other.meals = []
        #expect(!WatchComplication.needsPush(other, lastPushed: figures))
        // A change that doesn't move a shown digit (Active Energy adding a
        // fraction, a re-save) doesn't spend the daily push budget.
        #expect(!WatchComplication.needsPush(snapshot(eaten: 1180.3, remaining: 819.9), lastPushed: figures))
        #expect(WatchComplication.needsPush(snapshot(eaten: 1180, remaining: 821), lastPushed: figures))
        #expect(WatchComplication.needsPush(snapshot(eaten: 1200), lastPushed: figures))
        #expect(WatchComplication.needsPush(snapshot(eaten: 1180, goal: 2100), lastPushed: figures))
        #expect(WatchComplication.needsPush(snapshot(eaten: 1180, goal: nil), lastPushed: figures))
        #expect(WatchComplication.needsPush(snapshot(eaten: 1180, day: LoggedDay(year: 2026, month: 3, day: 11)), lastPushed: figures))
        #expect(WatchComplication.needsPush(snapshot(eaten: 1180, unit: .kilojoules), lastPushed: figures))
    }
}
