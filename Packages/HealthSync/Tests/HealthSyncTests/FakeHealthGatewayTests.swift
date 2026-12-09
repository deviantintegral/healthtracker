import Foundation
import HealthCore
import Testing
import HealthSync

private let day = Date(timeIntervalSince1970: 1_800_000_000)

private func weightSync(_ id: UUID, version: Int) -> HealthSyncMetadata {
    HealthSyncMetadata(identifier: HealthSyncIdentifier.make(kind: .weight, id: id), version: version)
}

private func food(_ id: UUID, version: Int, nutrients: [Nutrient: Double] = [.energy: 250, .protein: 10]) -> FoodCorrelationDescription {
    FoodCorrelationDescription(entry: AppFoodEntrySnapshot(
        id: id, version: version, lastWrittenVersion: nil, name: "Oats", mealTime: day, nutrients: NutrientValues(nutrients)
    ))
}

/// The fake has to behave like HealthKit where the engine depends on it:
/// sync identifier replacement, anchors, authorization and own-data reads.
struct FakeHealthGatewayTests {
    @Test func aHigherVersionReplacesTheSampleAndOthersAreIgnored() async throws {
        let health = FakeHealthGateway(authorized: true)
        let id = UUID()
        try await health.saveWeight(kilograms: 80, date: day, sync: weightSync(id, version: 1))
        let first = try await health.changes(for: .bodyMass, since: nil)
        let original = try #require(first.added.first)

        try await health.saveWeight(kilograms: 79, date: day, sync: weightSync(id, version: 2))
        try await health.saveWeight(kilograms: 78, date: day, sync: weightSync(id, version: 2))
        try await health.saveWeight(kilograms: 77, date: day, sync: weightSync(id, version: 1))

        let weights = await health.weights
        #expect(weights.count == 1)
        #expect(weights.first?.value == 79)
        #expect(weights.first?.syncVersion == 2)

        // The replacement shows up as a deletion of the old sample and an addition.
        let next = try await health.changes(for: .bodyMass, since: first.anchor)
        #expect(next.deletedSampleUUIDs == [original.sampleUUID])
        // Like HealthKit's deleted objects, it keeps its sync metadata.
        #expect(next.deleted == [HealthDeletedSample(
            sampleUUID: original.sampleUUID,
            syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: id),
            syncVersion: 1
        )])
        #expect(next.added.map(\.value) == [79])
        #expect(next.added.first?.isOwnSample == true)
    }

    @Test func anchoredChangesAreIncremental() async throws {
        let health = FakeHealthGateway(authorized: true)
        let scale = await health.addExternalWeight(kilograms: 81, date: day, sourceName: "Scale")
        let first = try await health.changes(for: .bodyMass, since: nil)
        #expect(first.added.map(\.sampleUUID) == [scale])
        #expect(first.added.first?.sourceName == "Scale")
        #expect(first.deletedSampleUUIDs.isEmpty)

        let unchanged = try await health.changes(for: .bodyMass, since: first.anchor)
        #expect(unchanged.added.isEmpty && unchanged.deletedSampleUUIDs.isEmpty)

        let later = await health.addExternalWeight(kilograms: 80, date: day.addingTimeInterval(86_400), sourceName: "Scale")
        await health.deleteSample(scale)
        let second = try await health.changes(for: .bodyMass, since: unchanged.anchor)
        #expect(second.added.map(\.sampleUUID) == [later])
        #expect(second.deletedSampleUUIDs == [scale])

        await #expect(throws: HealthGatewayError.invalidAnchor) {
            try await health.changes(for: .bodyMass, since: Data("nonsense".utf8))
        }
    }

    @Test func writesNeedWriteAuthorization() async throws {
        let health = FakeHealthGateway()
        #expect(await health.authorizationStatus(for: .bodyMass) == .notDetermined)
        await #expect(throws: HealthGatewayError.notAuthorized(HealthDataType.bodyMass.identifier)) {
            try await health.saveWeight(kilograms: 80, date: day, sync: weightSync(UUID(), version: 1))
        }

        // The user grants everything but protein.
        let protein = HealthDataType.dietary(try #require(Nutrient.protein.healthKitIdentifier))
        await health.setDeniedShareTypes([protein])
        try await health.requestAuthorization(toShare: HealthDataType.shareTypes, read: HealthDataType.readTypes)
        #expect(await health.authorizationStatus(for: .bodyMass) == .authorized)
        #expect(await health.authorizationStatus(for: protein) == .denied)

        // Like HealthKit, a correlation with any unauthorized sample type fails as a whole.
        await #expect(throws: HealthGatewayError.notAuthorized(protein.identifier)) {
            try await health.saveFood(food(UUID(), version: 1))
        }
        try await health.saveFood(food(UUID(), version: 1, nutrients: [.energy: 250]))
        #expect(await health.foods.count == 1)
    }

    @Test func unreadableTypesOnlyShowTheAppsOwnData() async throws {
        let health = FakeHealthGateway(authorized: true, unreadableTypes: [.bodyMass, .activeEnergy])
        _ = await health.addExternalWeight(kilograms: 81, date: day, sourceName: "Scale")
        try await health.saveWeight(kilograms: 80, date: day, sync: weightSync(UUID(), version: 1))
        await health.setActiveEnergy([DailyEnergy(date: day, kilocalories: 400)])

        let changes = try await health.changes(for: .bodyMass, since: nil)
        #expect(changes.added.map(\.value) == [80])
        #expect(try await health.dailyActiveEnergy(since: day, timeZone: .gmt).isEmpty)
    }

    @Test func foodIsStoredAndDeletedBySyncIdentifier() async throws {
        let health = FakeHealthGateway(authorized: true)
        let id = UUID()
        let description = food(id, version: 1)
        try await health.saveFood(description)
        try await health.saveFood(food(UUID(), version: 1))

        let changes = try await health.changes(for: .food, since: nil)
        let saved = try #require(changes.added.first { $0.syncIdentifier == description.syncIdentifier })
        #expect(saved.value == 250)
        #expect(saved.date == day)
        #expect(await health.foods.first?.food == description)

        try await health.deleteObjects(syncIdentifier: description.syncIdentifier, kind: .food)
        try await health.deleteObjects(syncIdentifier: description.syncIdentifier, kind: .food)
        #expect(await health.foods.map(\.syncIdentifier).contains(description.syncIdentifier) == false)
        #expect(await health.foods.count == 1)
    }

    @Test func failAfterWritesSimulatesAnInterruptedRun() async throws {
        let health = FakeHealthGateway(authorized: true)
        await health.failAfter(writes: 1)
        try await health.saveWeight(kilograms: 80, date: day, sync: weightSync(UUID(), version: 1))
        await #expect(throws: FakeHealthGateway.SimulatedFailure.self) {
            try await health.saveWeight(kilograms: 81, date: day, sync: weightSync(UUID(), version: 1))
        }
        #expect(await health.weights.count == 1)

        await health.failAfter(writes: nil)
        try await health.saveWeight(kilograms: 81, date: day, sync: weightSync(UUID(), version: 1))
        #expect(await health.weights.count == 2)
    }

    @Test func dailyActiveEnergyStartsAtTheStartOfTheDay() async throws {
        let health = FakeHealthGateway(authorized: true)
        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        let startOfDay = LoggedDay(date: day, timeZone: toronto).start(in: toronto)
        let yesterday = DailyEnergy(date: startOfDay.addingTimeInterval(-86_400), kilocalories: 300)
        let today = DailyEnergy(date: startOfDay, kilocalories: 400)
        await health.setActiveEnergy([today, yesterday])

        #expect(try await health.dailyActiveEnergy(since: day, timeZone: toronto) == [today])
        #expect(try await health.dailyActiveEnergy(since: yesterday.date, timeZone: toronto) == [yesterday, today])
    }

    @Test func unavailableHealthRejectsEveryCall() async throws {
        let health = FakeHealthGateway(available: false)
        #expect(await health.isAvailable() == false)
        await #expect(throws: HealthGatewayError.unavailable) {
            try await health.changes(for: .bodyMass, since: nil)
        }
        await #expect(throws: HealthGatewayError.unavailable) {
            try await health.requestAuthorization(toShare: HealthDataType.shareTypes, read: HealthDataType.readTypes)
        }
    }

    @Test func observerUpdatesWaitForCompletion() async throws {
        let health = FakeHealthGateway(authorized: true)
        try await health.enableBackgroundDelivery()
        #expect(await health.backgroundDeliveryEnabled)

        let stream = await health.observeChanges()
        let handler = Task {
            var handled: [HealthDataType] = []
            for await event in stream {
                handled.append(event.type)
                event.complete()
                event.complete()  // Extra calls are harmless.
                if handled.count == 2 { break }
            }
            return handled
        }
        await health.sendObserverUpdate(for: .bodyMass)
        await health.sendObserverUpdate(for: .activeEnergy)
        #expect(await handler.value == [.bodyMass, .activeEnergy])
    }

    @Test func theProfileReadsWhatHealthHasAndUnsetWhenUnreadable() async {
        let birthDate = Date(timeIntervalSince1970: 500_000_000)
        let health = FakeHealthGateway(authorized: true)
        let gateway: any HealthGateway = health
        // Nothing in Health yet.
        #expect(await gateway.readProfile() == BodyProfile())

        await health.setProfile(BodyProfile(birthDate: birthDate, sex: .female, heightCentimetres: 168))
        #expect(await gateway.readProfile() == BodyProfile(birthDate: birthDate, sex: .female, heightCentimetres: 168))

        // A type the user doesn't share reads as unset; the others still read.
        await health.setUnreadableTypes([.biologicalSex, .height])
        #expect(await gateway.readProfile() == BodyProfile(birthDate: birthDate))

        // No Health store (a Mac): nothing, and no error.
        let mac: any HealthGateway = FakeHealthGateway(available: false)
        #expect(await mac.readProfile() == BodyProfile())
    }

    @Test func connectingAsksToReadTheProfile() {
        #expect(HealthDataType.profileTypes.isSubset(of: HealthDataType.readTypes))
        #expect(HealthDataType.profileTypes.isDisjoint(with: HealthDataType.shareTypes))
    }
}
