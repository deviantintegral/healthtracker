import Foundation
import Testing
import HealthCore

private let toronto = TimeZone(identifier: "America/Toronto")!
private let march10 = LoggedDay(year: 2026, month: 3, day: 10)
/// 12:30 in Toronto on 10 March 2026.
private let noon = try! Date("2026-03-10T16:30:00Z", strategy: .iso8601)

private func candidate(_ id: String, amount: EntryAmount? = .grams(100)) -> WatchFoodCandidate {
    WatchFoodCandidate(id: id, name: "Food \(id)", brand: nil, amount: amount)
}

private func snapshot(foods: [WatchSnapshot.Food] = [], remaining: RemainingCalories = .kilocalories(650)) -> WatchSnapshot {
    WatchSnapshot(
        day: march10,
        eatenKilocalories: 1350,
        goalKilocalories: 2000,
        remaining: remaining,
        createdAt: noon,
        energyUnit: .kilojoules,
        weightUnit: .pounds,
        latestWeightKilograms: 82.4,
        foods: foods
    )
}

struct WatchSnapshotTests {
    @Test func snapshotRoundTripsWithUnitsAndLastWeight() throws {
        let foods = WatchFoodList.build(favorites: [candidate("a")], recents: [candidate("b", amount: .servings(2, servingName: "1 slice"))]) { "\($0)" }
        let original = snapshot(foods: foods)
        let decoded = try WatchSnapshot.decode(original.encoded())
        #expect(decoded == original)
        #expect(decoded.energyUnit == .kilojoules)
        #expect(decoded.weightUnit == .pounds)
        #expect(decoded.latestWeightKilograms == 82.4)
        #expect(decoded.remaining == .kilocalories(650))
        // Sorted keys: the same snapshot always encodes to the same bytes.
        #expect(try original.encoded() == decoded.encoded())
    }

    @Test func noGoalSurvivesEncoding() throws {
        let decoded = try WatchSnapshot.decode(snapshot(remaining: .noGoal).encoded())
        #expect(decoded.remaining == .noGoal)
    }

    @Test func anotherFormatVersionIsRejected() throws {
        var newer = snapshot()
        newer.formatVersion = WatchSnapshot.currentFormatVersion + 1
        #expect(throws: WatchMessageError.unsupportedVersion(newer.formatVersion)) {
            try WatchSnapshot.decode(newer.encoded())
        }
    }

    @Test func aSnapshotFromAnEarlierDayIsStale() {
        let made = snapshot()
        #expect(!made.isStale(now: noon, timeZone: toronto))
        // 23:59 the same day is still fresh; 00:01 the next day isn't.
        #expect(!made.isStale(now: try! Date("2026-03-11T03:59:00Z", strategy: .iso8601), timeZone: toronto))
        #expect(made.isStale(now: try! Date("2026-03-11T04:01:00Z", strategy: .iso8601), timeZone: toronto))
    }

    @Test func theFoodListPutsFavouritesFirstWithoutDuplicates() {
        let foods = WatchFoodList.build(
            favorites: [candidate("fav1"), candidate("fav2")],
            recents: [candidate("recent1"), candidate("fav2"), candidate("noAmount", amount: nil), candidate("recent2")]
        ) { _ in "" }
        #expect(foods.map(\.id) == ["fav1", "fav2", "recent1", "recent2"])
        #expect(foods.map(\.isFavorite) == [true, true, false, false])
    }

    @Test func theFoodListIsCapped() {
        let foods = WatchFoodList.build(favorites: (0..<15).map { candidate("f\($0)") }, recents: (0..<15).map { candidate("r\($0)") }) { _ in "" }
        #expect(foods.count == WatchSnapshot.maximumFoods)
        #expect(foods.first?.id == "f0")
        #expect(foods.last?.id == "r4")
    }

    @Test func glanceTextUsesTheSnapshotsEnergyUnit() {
        let locale = Locale(identifier: "en_US")
        #expect(WatchGlanceText.energy(1850, unit: .kilocalories, locale: locale) == "1,850 kcal")
        #expect(WatchGlanceText.energy(100, unit: .kilojoules, locale: locale) == "418 kJ")
        #expect(WatchGlanceText.remaining(.kilocalories(-120), unit: .kilocalories, locale: locale)! == ("Over", "120 kcal"))
        #expect(WatchGlanceText.remaining(.kilocalories(-0.2), unit: .kilocalories, locale: locale)! == ("Left", "0 kcal"))
        #expect(WatchGlanceText.remaining(.noGoal, unit: .kilocalories, locale: locale) == nil)
    }
}

struct WatchLogRequestTests {
    @Test func bothPayloadsRoundTrip() throws {
        let food = WatchLogRequest(tappedAt: noon, payload: .food(id: "abc", amount: .servings(1.5, servingName: "1 cup")))
        let weight = WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: 82.4))
        #expect(try WatchLogRequest.decode(food.encoded()) == food)
        #expect(try WatchLogRequest.decode(weight.encoded()) == weight)
        #expect(food.validationFailure == nil)
        #expect(weight.validationFailure == nil)
    }

    @Test func anotherFormatVersionIsRejected() throws {
        var old = WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: 80))
        old.formatVersion = 0
        #expect(throws: WatchMessageError.unsupportedVersion(0)) {
            try WatchLogRequest.decode(old.encoded())
        }
    }

    @Test func aWeightOutsideThePickersRangeIsRejected() {
        for kilograms in [0, 19.9, 300.1, -5, .nan, .infinity] {
            #expect(WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: kilograms)).validationFailure == .weightOutOfRange)
        }
        // The pound picker's ends convert to kilograms inside the range.
        for pounds in [45.0, 660.0] {
            let kilograms = WatchWeightPicker.kilograms(fromDisplayValue: pounds, unit: .pounds)
            #expect(WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: kilograms)).validationFailure == nil)
        }
    }

    @Test func theLedgerRemembersTheLast100Requests() {
        var ledger = WatchRequestLedger()
        let ids = (0..<101).map { _ in UUID() }
        for id in ids { ledger.record(id) }
        ledger.record(ids[100])
        #expect(ledger.ids.count == WatchRequestLedger.capacity)
        #expect(!ledger.contains(ids[0]))
        #expect(ledger.contains(ids[1]))
        #expect(ledger.contains(ids[100]))
        #expect(ledger.outcomes.count == WatchRequestLedger.outcomeCapacity)
        #expect(ledger.outcomes.last == WatchLogOutcome(requestID: ids[100], failure: nil))
    }

    @Test func aFailedRequestIsReportedButCanBeSentAgain() throws {
        var ledger = WatchRequestLedger()
        let id = UUID()
        ledger.record(id, failure: .foodNotFound)
        #expect(!ledger.contains(id))
        #expect(ledger.outcomes == [WatchLogOutcome(requestID: id, failure: .foodNotFound)])
        ledger.record(id)
        #expect(ledger.contains(id))
        #expect(ledger.outcomes == [WatchLogOutcome(requestID: id, failure: nil)])

        // The outcomes reach the watch in the snapshot.
        let made = WatchSnapshot(day: march10, eatenKilocalories: 0, goalKilocalories: nil, remaining: .noGoal, createdAt: noon, energyUnit: .kilocalories, weightUnit: .kilograms, latestWeightKilograms: nil, foods: [], requestOutcomes: ledger.outcomes)
        #expect(try WatchSnapshot.decode(made.encoded()).requestOutcomes == ledger.outcomes)
    }
}

struct WatchWeightPickerTests {
    @Test func boundsAndStepPerUnit() {
        #expect(WatchWeightPicker.bounds(.kilograms) == 20...300)
        #expect(WatchWeightPicker.bounds(.pounds) == 45...660)
        #expect(WatchWeightPicker.step == 0.1)
    }

    @Test func startsAtTheLastWeightRoundedOrADefault() {
        #expect(WatchWeightPicker.startingValue(latestKilograms: nil, unit: .kilograms) == 70)
        #expect(WatchWeightPicker.startingValue(latestKilograms: nil, unit: .pounds) == 155)
        #expect(tenths(WatchWeightPicker.startingValue(latestKilograms: 82.44, unit: .kilograms)) == 824)
        // 82.4 kg is 181.660… lb.
        #expect(tenths(WatchWeightPicker.startingValue(latestKilograms: 82.4, unit: .pounds)) == 1817)
        // A weight outside the picker's range starts at its nearest end.
        #expect(WatchWeightPicker.startingValue(latestKilograms: 5, unit: .kilograms) == 20)
    }

    @Test func everyPoundStepRoundTripsThroughKilograms() {
        let range = WatchWeightPicker.bounds(.pounds)
        for step in Int(range.lowerBound * 10)...Int(range.upperBound * 10) {
            let pounds = Double(step) / 10
            let kilograms = WatchWeightPicker.kilograms(fromDisplayValue: pounds, unit: .pounds)
            let shown = WatchWeightPicker.rounded(WatchWeightPicker.displayValue(kilograms: kilograms, unit: .pounds))
            #expect(tenths(shown) == step, "\(pounds) lb came back as \(shown)")
            // And as the iPhone's Weight list shows it.
            let units = SiriAnswers.Units(energy: .kilocalories, weight: .pounds, locale: Locale(identifier: "en_US_POSIX"))
            #expect(SiriAnswers.weight(kilograms, units: units) == WatchWeightPicker.text(pounds, unit: .pounds, locale: Locale(identifier: "en_US_POSIX")))
        }
    }

    @Test func textShowsOneDecimalAndTheUnit() {
        #expect(WatchWeightPicker.text(82.4, unit: .kilograms, locale: Locale(identifier: "en_US")) == "82.4 kg")
        #expect(WatchWeightPicker.text(155, unit: .pounds, locale: Locale(identifier: "en_US")) == "155.0 lb")
    }

    private func tenths(_ value: Double) -> Int {
        Int((value * 10).rounded())
    }
}
