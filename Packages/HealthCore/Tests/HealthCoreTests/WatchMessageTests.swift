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
        for request in [food, weight, update] {
            #expect(try WatchLogRequest.decode(request.encoded()) == request)
            #expect(request.validationFailure == nil)
        }
        // A new payload doesn't change the request's format version.
        #expect(update.formatVersion == 1)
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
        #expect(undo.formatVersion == 1)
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
