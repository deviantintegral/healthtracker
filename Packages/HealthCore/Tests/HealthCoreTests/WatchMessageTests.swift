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

private let latest = WatchSnapshot.LatestWeight(
    id: "x-coredata://4F1C2B7A-0000-0000-0000-000000000000/WeightEntry/p12",
    kilograms: 82.4,
    timestamp: noon.addingTimeInterval(-5 * 3600),
    isEditable: true
)

private func snapshot(foods: [WatchSnapshot.Food] = [], remaining: RemainingCalories = .kilocalories(650)) -> WatchSnapshot {
    WatchSnapshot(
        day: march10,
        eatenKilocalories: 1350,
        goalKilocalories: 2000,
        remaining: remaining,
        createdAt: noon,
        energyUnit: .kilojoules,
        weightUnit: .pounds,
        latestWeight: latest,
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
        #expect(decoded.latestWeight == latest)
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
    @Test func everyPayloadRoundTrips() throws {
        let food = WatchLogRequest(tappedAt: noon, payload: .food(id: "abc", amount: .servings(1.5, servingName: "1 cup")))
        let weight = WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: 82.4))
        let update = WatchLogRequest(tappedAt: noon, payload: .updateWeight(id: latest.id, kilograms: 81.9))
        let quick = WatchLogRequest(tappedAt: noon, payload: .quickCalories(QuickCalories(energyKilocalories: 285, servings: 3)))
        for request in [food, weight, update, quick] {
            #expect(try WatchLogRequest.decode(request.encoded()) == request)
            #expect(request.validationFailure == nil)
            // Every request is written in the current version.
            #expect(request.formatVersion == 2)
        }
    }

    @Test func aFormatVersionOutsideTheSupportedOnesIsRejected() throws {
        #expect(WatchLogRequest.supportedFormatVersions == 1...2)
        // 0 never existed; 3 comes from a newer watch app.
        for version in [0, 3] {
            var other = WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: 80))
            other.formatVersion = version
            #expect(throws: WatchMessageError.unsupportedVersion(version)) {
                try WatchLogRequest.decode(other.encoded())
            }
        }
    }

    /// What the app wrote before version 2 (captured from that code): an
    /// iPhone that has updated still logs a request from a watch app that
    /// hasn't, or one queued before the update.
    @Test func version1RequestsStillDecode() throws {
        let id = try #require(UUID(uuidString: "11111111-2222-3333-4444-555555555555"))
        let undone = try #require(UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"))
        let tappedAt = Date(timeIntervalSinceReferenceDate: 794_836_800)
        let written: [(json: String, payload: WatchLogRequest.Payload)] = [
            (#"{"food":{"amount":{"servings":{"_0":1.5,"servingName":"1 cup"}},"id":"abc"}}"#, .food(id: "abc", amount: .servings(1.5, servingName: "1 cup"))),
            (#"{"weight":{"kilograms":82.4}}"#, .weight(kilograms: 82.4)),
            (#"{"updateWeight":{"id":"w1","kilograms":81.9}}"#, .updateWeight(id: "w1", kilograms: 81.9)),
            (#"{"undoFood":{"requestID":"AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"}}"#, .undoFood(requestID: undone)),
        ]
        for (json, payload) in written {
            let data = Data(#"{"formatVersion":1,"id":"11111111-2222-3333-4444-555555555555","payload":\#(json),"tappedAt":794836800}"#.utf8)
            let request = try WatchLogRequest.decode(data)
            #expect(request.formatVersion == 1)
            #expect(request.id == id)
            #expect(request.tappedAt == tappedAt)
            #expect(request.payload == payload)
        }
    }

    @Test func quickCaloriesOutsideTheLimitsAreRejected() throws {
        let invalid = [
            QuickCalories(energyKilocalories: 0),
            QuickCalories(energyKilocalories: 10_000),
            QuickCalories(energyKilocalories: .nan),
            QuickCalories(energyKilocalories: 250, servings: 0),
            QuickCalories(energyKilocalories: 250, servings: 101),
            QuickCalories(energyKilocalories: 250, proteinGrams: -1),
        ]
        for value in invalid {
            #expect(WatchLogRequest(tappedAt: noon, payload: .quickCalories(value)).validationFailure == .quickCaloriesOutOfRange)
        }
        #expect(WatchLogRequest(tappedAt: noon, payload: .quickCalories(QuickCalories(energyKilocalories: 9999, servings: 100))).validationFailure == nil)
        #expect(!WatchLogRequest.Payload.quickCalories(QuickCalories(energyKilocalories: 250)).isUndo)

        #expect(WatchLogFailure.quickCaloriesOutOfRange.message == "That energy is out of range.")
        let reply = WatchLogReply(requestID: UUID(), failure: .quickCaloriesOutOfRange)
        #expect(try WatchLogReply.decode(reply.encoded()) == reply)
    }

    /// The quick calories payload as written, so a change to it is seen.
    @Test func aQuickCaloriesRequestIsWrittenAsVersion2() throws {
        let id = try #require(UUID(uuidString: "11111111-2222-3333-4444-555555555555"))
        let request = WatchLogRequest(
            id: id,
            tappedAt: Date(timeIntervalSinceReferenceDate: 794_836_800),
            payload: .quickCalories(QuickCalories(energyKilocalories: 285, servings: 3))
        )
        let expected = #"{"formatVersion":2,"id":"11111111-2222-3333-4444-555555555555","payload":{"quickCalories":{"_0":{"energyKilocalories":285,"servingName":"serving","servings":3}}},"tappedAt":794836800}"#
        #expect(String(decoding: try request.encoded(), as: UTF8.self) == expected)
        #expect(try WatchLogRequest.decode(Data(expected.utf8)) == request)
    }

    @Test func aWeightOutsideThePickersRangeIsRejected() {
        for kilograms in [0, 19.9, 300.1, -5, .nan, .infinity] {
            #expect(WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: kilograms)).validationFailure == .weightOutOfRange)
            #expect(WatchLogRequest(tappedAt: noon, payload: .updateWeight(id: "w", kilograms: kilograms)).validationFailure == .weightOutOfRange)
        }
        // The pound picker's ends convert to kilograms inside the range.
        for pounds in [45.0, 660.0] {
            let kilograms = WatchWeightPicker.kilograms(fromDisplayValue: pounds, unit: .pounds)
            #expect(WatchLogRequest(tappedAt: noon, payload: .weight(kilograms: kilograms)).validationFailure == nil)
        }
    }

    @Test func aWeightEditsFailuresSayWhy() throws {
        #expect(WatchLogFailure.weightNotFound.message == "This weight was deleted on your iPhone.")
        #expect(WatchLogFailure.weightNotEditable.message == "Weights from Apple Health can’t be changed here.")
        let reply = WatchLogReply(requestID: UUID(), failure: .weightNotEditable)
        #expect(try WatchLogReply.decode(reply.encoded()) == reply)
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

    @Test func anUndoRoundTripsAndAnyFailureOfOneSaysSo() throws {
        let undo = WatchLogRequest(tappedAt: noon, payload: .undoFood(requestID: UUID()))
        #expect(try WatchLogRequest.decode(undo.encoded()) == undo)
        #expect(undo.validationFailure == nil)
        #expect(undo.payload.isUndo)
        #expect(!WatchLogRequest.Payload.weight(kilograms: 80).isUndo)

        let undoMessage = "Couldn’t undo this. Delete it on your iPhone."
        #expect(WatchLogFailure.undoNotFound.message == undoMessage)
        for failure in [WatchLogFailure.notSaved, .unsupportedVersion, .undoNotFound] {
            #expect(failure.message(forUndo: true) == undoMessage)
        }
        #expect(WatchLogFailure.notSaved.message(forUndo: false) == WatchLogFailure.notSaved.message)
        #expect(WatchLogFailure.unsupportedVersion.message(forUndo: false) == WatchLogFailure.unsupportedVersion.message)
    }

    @Test func theLedgerKeepsWhichEntriesARequestMadeForUndo() throws {
        // A ledger saved before the entry map existed still decodes.
        let old = UUID()
        let json = "{\"ids\":[\"\(old.uuidString)\"],\"outcomes\":[{\"requestID\":\"\(old.uuidString)\"}]}"
        var ledger = try JSONDecoder().decode(WatchRequestLedger.self, from: Data(json.utf8))
        #expect(ledger.ids == [old])
        #expect(ledger.outcomes == [WatchLogOutcome(requestID: old, failure: nil)])
        #expect(ledger.loggedEntries.isEmpty)
        #expect(ledger.undoLookup(for: old) == .nothingToDelete)

        let withEntries = UUID()
        let syncIDs = [UUID(), UUID()]
        ledger.record(withEntries, entries: syncIDs)
        #expect(ledger.undoLookup(for: withEntries) == .entries(syncIDs))
        #expect(try JSONDecoder().decode(WatchRequestLedger.self, from: JSONEncoder().encode(ledger)) == ledger)

        // Recorded again: the entries are replaced, not duplicated.
        let replaced = [UUID()]
        ledger.record(withEntries, entries: replaced)
        #expect(ledger.loggedEntries.filter { $0.requestID == withEntries }.count == 1)
        #expect(ledger.undoLookup(for: withEntries) == .entries(replaced))

        // Failed, or never heard of.
        let failed = UUID()
        ledger.record(failed, failure: .foodNotFound, entries: [UUID()])
        #expect(ledger.undoLookup(for: failed) == .nothingToDelete)
        #expect(ledger.loggedEntries.allSatisfy { $0.requestID != failed })
        #expect(ledger.undoLookup(for: UUID()) == .unknown)
        // Failed first, then sent again and logged.
        ledger.record(failed, entries: syncIDs)
        #expect(ledger.undoLookup(for: failed) == .entries(syncIDs))
    }

    @Test func theEntryMapIsCappedLikeTheIDs() {
        var ledger = WatchRequestLedger()
        let ids = (0..<(WatchRequestLedger.capacity + 1)).map { _ in UUID() }
        for id in ids { ledger.record(id, entries: [UUID()]) }
        #expect(ledger.loggedEntries.count == WatchRequestLedger.capacity)
        #expect(ledger.undoLookup(for: ids[0]) == .unknown)
        #expect(!ledger.loggedEntries.contains { $0.requestID == ids[0] })
        #expect(ledger.loggedEntries.last?.requestID == ids[100])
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
        let made = WatchSnapshot(day: march10, eatenKilocalories: 0, goalKilocalories: nil, remaining: .noGoal, createdAt: noon, energyUnit: .kilocalories, weightUnit: .kilograms, latestWeight: nil, foods: [], requestOutcomes: ledger.outcomes)
        #expect(try WatchSnapshot.decode(made.encoded()).requestOutcomes == ledger.outcomes)
    }
}

struct WatchQuickCaloriesEntryTests {
    private let locale = Locale(identifier: "en_US")

    private func entry(_ digits: [Int], unit: EnergyUnit = .kilocalories, servings: Int = 1) -> WatchQuickCaloriesEntry {
        var entry = WatchQuickCaloriesEntry(unit: unit)
        for digit in digits { entry.type(digit: digit) }
        entry.servings = servings
        return entry
    }

    @Test func nothingIsLoggedUntilAnEnergyIsTyped() {
        let empty = WatchQuickCaloriesEntry(unit: .kilocalories)
        #expect(empty.energy == nil)
        #expect(empty.quickCalories == nil)
        #expect(empty.energyText(locale: locale) == "0 kcal")
        #expect(empty.totalEnergyText(locale: locale) == nil)
        #expect(empty.servings == 1)
    }

    @Test func typedDigitsMakeOneServingsEnergy() {
        var typed = entry([2, 5, 0])
        #expect(typed.digits == "250")
        #expect(typed.quickCalories == QuickCalories(energyKilocalories: 250))
        #expect(typed.energyText(locale: locale) == "250 kcal")
        typed.deleteLastDigit()
        #expect(typed.quickCalories == QuickCalories(energyKilocalories: 25))
        typed.deleteLastDigit()
        typed.deleteLastDigit()
        // Deleting past the start does nothing.
        typed.deleteLastDigit()
        #expect(typed.digits.isEmpty)
        #expect(typed.quickCalories == nil)
    }

    @Test func aLeadingZeroIsIgnored() {
        var typed = WatchQuickCaloriesEntry(unit: .kilocalories)
        #expect(!typed.accepts(digit: 0))
        typed.type(digit: 0)
        #expect(typed.digits.isEmpty)
        typed.type(digit: 5)
        #expect(typed.accepts(digit: 0))
        typed.type(digit: 0)
        #expect(typed.digits == "50")
        // Not a digit.
        #expect(!typed.accepts(digit: 10))
        #expect(!typed.accepts(digit: -1))
    }

    @Test func theEnergyStopsAtQuickCaloriesLimit() {
        var typed = entry([9, 9, 9, 9])
        #expect(typed.quickCalories?.energyKilocalories == 9999)
        #expect(typed.energyText(locale: locale) == "9,999 kcal")
        // 10,000 kcal and more isn't valid, so a fifth digit isn't typed.
        for digit in 0...9 { #expect(!typed.accepts(digit: digit)) }
        typed.type(digit: 9)
        #expect(typed.digits == "9999")
        #expect(entry([1, 0, 0, 0]).accepts(digit: 0) == false)
    }

    @Test func kilojoulesAreTypedAndConvertedOnce() throws {
        let typed = entry([1, 0, 4, 6], unit: .kilojoules)
        // Shown as typed, not converted to kcal and back.
        #expect(typed.energyText(locale: locale) == "1,046 kJ")
        let value = try #require(typed.quickCalories)
        #expect(value.energyKilocalories == 1046 / 4.184)
        #expect(abs(value.energyKilocalories - 250) < 0.001)
        // The limit is 10,000 kcal, so five digits fit in kJ, up to 41,839.
        #expect(entry([4, 1, 8, 3, 9], unit: .kilojoules).quickCalories != nil)
        #expect(!entry([4, 1, 8, 4], unit: .kilojoules).accepts(digit: 1))
        #expect(!entry([4, 1, 8, 3, 9], unit: .kilojoules).accepts(digit: 0))
    }

    @Test func servingsMultiplyTheTotalOnly() {
        let one = entry([2, 8, 5])
        #expect(one.servingsText == "1 serving")
        #expect(one.totalEnergyText(locale: locale) == "285 kcal")
        #expect(one.totalLine(locale: locale) == nil)

        let three = entry([2, 8, 5], servings: 3)
        #expect(three.quickCalories == QuickCalories(energyKilocalories: 285, servings: 3))
        #expect(three.quickCalories?.totalKilocalories == 855)
        #expect(three.servingsText == "3 servings")
        #expect(three.energyText(locale: locale) == "285 kcal")
        #expect(three.totalEnergyText(locale: locale) == "855 kcal")
        #expect(three.totalLine(locale: locale) == "Total 855 kcal")
        // No total before an energy is typed.
        #expect(entry([], servings: 3).totalLine(locale: locale) == nil)
    }

    @Test func servingsStepByOneWithinTheRange() {
        var typed = entry([2, 5, 0])
        #expect(!typed.canRemoveServing)
        typed.removeServing()
        #expect(typed.servings == 1)
        typed.addServing()
        typed.addServing()
        #expect(typed.servings == 3)
        #expect(typed.canRemoveServing)
        typed.removeServing()
        #expect(typed.servings == 2)

        typed.servings = 100
        #expect(!typed.canAddServing)
        typed.addServing()
        #expect(typed.servings == 100)
        #expect(typed.quickCalories?.servings == 100)
    }

    @Test func servingsOutsideTheRangeLogNothing() {
        #expect(WatchQuickCaloriesEntry.servingsRange == 1...100)
        #expect(entry([2, 5, 0], servings: 100).quickCalories != nil)
        #expect(entry([2, 5, 0], servings: 101).quickCalories == nil)
        #expect(entry([2, 5, 0], servings: 0).quickCalories == nil)
    }

    @Test func whatTheWatchSendsIsWhatTheIPhoneAccepts() throws {
        for typed in [entry([1]), entry([9, 9, 9, 9], servings: 100), entry([4, 1, 8, 3, 9], unit: .kilojoules)] {
            let value = try #require(typed.quickCalories)
            let request = WatchLogRequest(tappedAt: noon, payload: .quickCalories(value))
            #expect(try WatchLogRequest.decode(request.encoded()).validationFailure == nil)
            // No name or macros from the watch: the entry is "Quick Calories".
            #expect(value.displayName == "Quick Calories")
            #expect(value.labelNutrients.knownNutrients == [.energy])
        }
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

    @Test func theLastLineShowsTodaysTimeOrAnEarlierDate() {
        let locale = Locale(identifier: "en_US_POSIX")
        // ICU puts a narrow no-break space before AM on some platforms.
        func lastText(_ weight: WatchSnapshot.LatestWeight, unit: SiriAnswers.WeightUnit) -> String {
            WatchWeightPicker.lastText(weight, unit: unit, now: noon, timeZone: toronto, locale: locale).replacingOccurrences(of: "\u{202F}", with: " ")
        }
        // 07:42 in Toronto.
        var weight = WatchSnapshot.LatestWeight(id: "w", kilograms: 72.4, timestamp: try! Date("2026-03-10T11:42:00Z", strategy: .iso8601), isEditable: true)
        #expect(lastText(weight, unit: .kilograms) == "Last: 72.4 kg · Today 7:42 AM")
        // 72.4 kg is 159.6 lb.
        #expect(lastText(weight, unit: .pounds) == "Last: 159.6 lb · Today 7:42 AM")
        // 23:30 the evening before.
        weight.timestamp = try! Date("2026-03-10T03:30:00Z", strategy: .iso8601)
        #expect(lastText(weight, unit: .kilograms) == "Last: 72.4 kg · Mar 9")
    }

    private func tenths(_ value: Double) -> Int {
        Int((value * 10).rounded())
    }
}

private func meal(_ id: String, _ type: MealType, minutes: Double, entries count: Int, kilocalories: Double = 100) -> WatchSnapshot.Meal {
    WatchSnapshot.Meal(
        id: id,
        mealType: type,
        time: noon.addingTimeInterval(minutes * 60),
        kilocalories: kilocalories * Double(count),
        entries: (0..<count).map { WatchSnapshot.Entry(name: "\(id) food \($0)", kilocalories: kilocalories) }
    )
}

private func food(_ id: String, name: String, brand: String? = nil) -> WatchSnapshot.Food {
    WatchSnapshot.Food(id: id, name: name, brand: brand, amount: .grams(100), amountText: "100 g", isFavorite: false)
}

struct WatchMealListTests {
    @Test func mealsAreInTimeOrderWithoutEmptyOnes() {
        let meals = WatchMealList.build([
            meal("lunch", .lunch, minutes: 0, entries: 2),
            meal("empty", .snack, minutes: -60, entries: 0),
            meal("breakfast", .breakfast, minutes: -240, entries: 1),
            // Same type and time as lunch: kept apart.
            meal("lunch2", .lunch, minutes: 0, entries: 1),
        ])
        #expect(meals.map(\.id) == ["breakfast", "lunch", "lunch2"])
        #expect(meals.allSatisfy { $0.omittedEntryCount == 0 })
    }

    @Test func entriesAreTrimmedAcrossTheDayKeepingEveryMeal() {
        let meals = WatchMealList.build([
            meal("breakfast", .breakfast, minutes: -240, entries: 20),
            meal("lunch", .lunch, minutes: 0, entries: 15),
            meal("dinner", .dinner, minutes: 360, entries: 4, kilocalories: 250),
        ])
        #expect(meals.map(\.entries.count) == [20, 10, 0])
        #expect(meals.map(\.omittedEntryCount) == [0, 5, 4])
        #expect(meals.flatMap(\.entries).count == WatchSnapshot.maximumMealEntries)
        // A meal's energy is the whole meal's, not just the entries shown.
        #expect(meals.last?.kilocalories == 1000)
    }

    @Test func aFullSnapshotStaysUnder16KB() throws {
        let longName = String(repeating: "Organic stone-ground whole wheat ", count: 3)
        let foods = (0..<WatchSnapshot.maximumFoods).map {
            WatchSnapshot.Food(id: "x-coredata://4F1C2B7A-0000-0000-0000-000000000000/Food/p\($0)", name: longName, brand: longName, amount: .servings(1.5, servingName: "1 slice (38 g)"), amountText: "1.5 × 1 slice (38 g)", isFavorite: $0 < 5)
        }
        let meals = WatchMealList.build((0..<6).map { index in
            WatchSnapshot.Meal(
                id: "x-coredata://4F1C2B7A-0000-0000-0000-000000000000/Meal/p\(index)",
                mealType: .snack,
                time: noon.addingTimeInterval(Double(index) * 600),
                kilocalories: 1234.5678,
                entries: (0..<10).map { _ in WatchSnapshot.Entry(name: longName, kilocalories: 123.4567) }
            )
        })
        var made = snapshot(foods: foods)
        made.meals = meals
        made.requestOutcomes = (0..<WatchRequestLedger.outcomeCapacity).map { _ in WatchLogOutcome(requestID: UUID(), failure: .foodNotFound) }
        let size = try made.encoded().count
        #expect(size < 16 * 1024, "A full snapshot is \(size) bytes")
        #expect(try WatchSnapshot.decode(made.encoded()) == made)
    }

    @Test func aVersion1SnapshotIsRejected() throws {
        var old = snapshot()
        old.formatVersion = 1
        #expect(throws: WatchMessageError.unsupportedVersion(1)) {
            try WatchSnapshot.decode(old.encoded())
        }
    }
}

struct WatchFoodSearchTests {
    @Test func searchMessagesRoundTripAndRejectOtherVersions() throws {
        let request = WatchSearchRequest(text: "crème")
        #expect(try WatchSearchRequest.decode(request.encoded()) == request)
        let reply = WatchSearchReply(requestID: request.id, foods: [food("a", name: "Crème fraîche")])
        #expect(try WatchSearchReply.decode(reply.encoded()) == reply)

        var newer = request
        newer.formatVersion += 1
        #expect(throws: WatchMessageError.unsupportedVersion(newer.formatVersion)) {
            try WatchSearchRequest.decode(newer.encoded())
        }
        var newerReply = reply
        newerReply.formatVersion += 1
        #expect(throws: WatchMessageError.unsupportedVersion(newerReply.formatVersion)) {
            try WatchSearchReply.decode(newerReply.encoded())
        }
    }

    @Test func theOfflineFilterMatchesNameOrBrandIgnoringCaseAndAccents() {
        let foods = [
            food("1", name: "Crème Brûlée"),
            food("2", name: "Greek yogurt", brand: "Oikos"),
            food("3", name: "Apple, raw, with skin"),
        ]
        #expect(WatchFoodSearch.filter(foods, text: "creme").map(\.id) == ["1"])
        #expect(WatchFoodSearch.filter(foods, text: "OIKOS").map(\.id) == ["2"])
        #expect(WatchFoodSearch.filter(foods, text: "raw apple").map(\.id) == ["3"])
        #expect(WatchFoodSearch.filter(foods, text: "  ").map(\.id) == ["1", "2", "3"])
        #expect(WatchFoodSearch.filter(foods, text: "kale").isEmpty)
    }

    @Test func resultsPutRecentFoodsFirstAndLeaveOutFoodsWithNoAmount() {
        let matches = [candidate("apple"), candidate("bagel"), candidate("cheese", amount: nil), candidate("dates"), candidate("eggs")]
        let ranked = WatchFoodSearch.ranked(matches, id: \.id, recentIDs: ["eggs", "cheese", "bagel"])
        #expect(ranked.map(\.id) == ["eggs", "cheese", "bagel", "apple", "dates"])
        let foods = WatchFoodSearch.results(ranked: ranked, favoriteIDs: ["dates"]) { _ in "" }
        #expect(foods.map(\.id) == ["eggs", "bagel", "apple", "dates"])
        #expect(foods.map(\.isFavorite) == [false, false, false, true])

        // A lazy sequence is read only as far as the capped list needs.
        var read = 0
        let capped = WatchFoodSearch.results(ranked: (0..<100).lazy.map { index in
            read += 1
            return candidate("f\(index)")
        }, favoriteIDs: []) { _ in "" }
        #expect(capped.count == WatchSnapshot.maximumFoods)
        #expect(read <= WatchSnapshot.maximumFoods + 1)
    }
}

struct WatchGlanceStateTests {
    @Test func todaysPageIsWaitingUntilTheSnapshotIsFromToday() {
        #expect(WatchGlanceState(snapshot: nil, now: noon, timeZone: toronto) == .noSnapshot)
        let made = snapshot()
        #expect(WatchGlanceState(snapshot: made, now: noon, timeZone: toronto) == .current)
        let justAfterMidnight = try! Date("2026-03-11T04:01:00Z", strategy: .iso8601)
        #expect(WatchGlanceState(snapshot: made, now: justAfterMidnight, timeZone: toronto) == .waitingForToday)

        #expect(WatchGlanceState.current.title == nil)
        #expect(WatchGlanceState.current.message == nil)
        #expect(WatchGlanceState.noSnapshot.title == "Waiting for Your iPhone")
        #expect(WatchGlanceState.noSnapshot.message == "Open HealthTracker on your iPhone to send your calories and foods to your watch.")
        #expect(WatchGlanceState.waitingForToday.title == "Waiting for Today’s Calories")
        #expect(WatchGlanceState.waitingForToday.message == "Open HealthTracker on your iPhone to update them. You can still log food and weight.")
    }
}
