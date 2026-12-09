#if canImport(HealthKit)
import Foundation
import HealthCore
import HealthKit

/// The `HealthGateway` backed by the device's HealthKit store.
///
/// On a Mac, HealthKit imports but `HKHealthStore.isHealthDataAvailable()` is
/// false, so `isAvailable()` is false and every other call throws
/// `HealthGatewayError.unavailable`.
///
/// `@unchecked Sendable`: the only state is an `HKHealthStore`, which is
/// documented as thread-safe.
public final class HealthKitGateway: HealthGateway, @unchecked Sendable {
    private let store: HKHealthStore

    public init(store: HKHealthStore = HKHealthStore()) {
        self.store = store
    }

    public func isAvailable() -> Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    public func requestAuthorization(toShare: Set<HealthDataType>, read: Set<HealthDataType>) async throws {
        try requireAvailable()
        let share = Set(try toShare.map { try Self.quantityType($0) as HKSampleType })
        let read = Set(try read.map { try Self.objectType($0) })
        try await store.requestAuthorization(toShare: share, read: read)
    }

    public func authorizationStatus(for type: HealthDataType) -> HealthWriteAuthorization {
        guard isAvailable(), let objectType = try? Self.quantityType(type) else { return .notDetermined }
        switch store.authorizationStatus(for: objectType) {
        case .notDetermined: return .notDetermined
        case .sharingAuthorized: return .authorized
        case .sharingDenied: return .denied
        @unknown default: return .denied
        }
    }

    // MARK: Reading

    public func changes(for type: HealthAnchoredType, since anchor: Data?) async throws -> HealthChanges {
        try requireAvailable()
        let queryAnchor = try anchor.map(Self.unarchiveAnchor)
        switch type {
        case .bodyMass:
            let descriptor = HKAnchoredObjectQueryDescriptor(
                predicates: [.quantitySample(type: HKQuantityType(.bodyMass))],
                anchor: queryAnchor
            )
            let result = try await descriptor.result(for: store)
            return try HealthChanges(
                added: result.addedSamples.map { sample in
                    Self.snapshot(of: sample, value: sample.quantity.doubleValue(for: .gramUnit(with: .kilo)))
                },
                deleted: result.deletedObjects.map { Self.deletedSnapshot(of: $0) },
                anchor: Self.archive(result.newAnchor)
            )
        case .food:
            let descriptor = HKAnchoredObjectQueryDescriptor(
                predicates: [.correlation(type: HKCorrelationType(.food))],
                anchor: queryAnchor
            )
            let result = try await descriptor.result(for: store)
            let energyType = HKQuantityType(.dietaryEnergyConsumed)
            return try HealthChanges(
                added: result.addedSamples.map { correlation in
                    let energy = correlation.objects(for: energyType)
                        .compactMap { $0 as? HKQuantitySample }
                        .reduce(0) { $0 + $1.quantity.doubleValue(for: .kilocalorie()) }
                    return Self.snapshot(of: correlation, value: energy)
                },
                deleted: result.deletedObjects.map { Self.deletedSnapshot(of: $0) },
                anchor: Self.archive(result.newAnchor)
            )
        }
    }

    public func dailyActiveEnergy(since start: Date, timeZone: TimeZone) async throws -> [DailyEnergy] {
        try requireAvailable()
        var calendar = Calendar.current
        calendar.timeZone = timeZone
        let anchorDate = calendar.startOfDay(for: start)
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(
                type: HKQuantityType(.activeEnergyBurned),
                predicate: HKQuery.predicateForSamples(withStart: anchorDate, end: nil)
            ),
            options: .cumulativeSum,
            anchorDate: anchorDate,
            intervalComponents: DateComponents(day: 1)
        )
        let collection = try await descriptor.result(for: store)
        return collection.statistics()
            .compactMap { statistics in
                statistics.sumQuantity().map {
                    DailyEnergy(date: statistics.startDate, kilocalories: $0.doubleValue(for: .kilocalorie()))
                }
            }
            .sorted { $0.date < $1.date }
    }

    public func readProfile() async -> BodyProfile {
        guard isAvailable() else { return BodyProfile() }
        // Each read fails on its own (unset, or not allowed) without
        // losing the others.
        let birthDate = (try? store.dateOfBirthComponents()).flatMap { Self.birthDate(from: $0) }
        let sex = (try? store.biologicalSex()).map { Self.bodySex($0.biologicalSex) } ?? .notSet
        let height = try? await latestHeightCentimetres()
        return BodyProfile(birthDate: birthDate, sex: sex, heightCentimetres: height)
    }

    /// The most recent height sample, in centimetres.
    private func latestHeightCentimetres() async throws -> Double? {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.height))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        return try await descriptor.result(for: store).first?.quantity.doubleValue(for: .meterUnit(with: .centi))
    }

    // MARK: Writing

    public func saveWeight(kilograms: Double, date: Date, sync: HealthSyncMetadata) async throws {
        try requireAvailable()
        let sample = HKQuantitySample(
            type: HKQuantityType(.bodyMass),
            quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kilograms),
            start: date,
            end: date,
            metadata: Self.syncMetadata(identifier: sync.identifier, version: sync.version)
        )
        try await store.save(sample)
    }

    public func saveFood(_ food: FoodCorrelationDescription) async throws {
        try requireAvailable()
        guard !food.samples.isEmpty else { return }
        let samples: [HKSample] = try food.samples.map { nutrient in
            HKQuantitySample(
                type: try Self.quantityType(.dietary(nutrient.healthKitIdentifier)),
                quantity: HKQuantity(unit: Self.unit(for: nutrient.unit), doubleValue: nutrient.amount),
                start: food.date,
                end: food.date,
                metadata: Self.syncMetadata(
                    identifier: FoodSampleSyncIdentifier.make(
                        correlation: food.syncIdentifier,
                        healthKitIdentifier: nutrient.healthKitIdentifier
                    ),
                    version: food.version
                )
            )
        }
        var metadata = Self.syncMetadata(identifier: food.syncIdentifier, version: food.version)
        metadata[HKMetadataKeyFoodType] = food.foodName
        let correlation = HKCorrelation(
            type: HKCorrelationType(.food),
            start: food.date,
            end: food.date,
            objects: Set(samples),
            metadata: metadata
        )
        try await store.save(correlation)
    }

    public func deleteObjects(syncIdentifier: String, kind: HealthSyncKind) async throws {
        try requireAvailable()
        switch kind {
        case .weight:
            _ = try await store.deleteObjects(
                of: HKQuantityType(.bodyMass),
                predicate: Self.predicate(syncIdentifier: syncIdentifier)
            )
        case .food:
            // Delete the correlation on its own: one delete call that also
            // held a nutrient sample of a type the user stopped sharing
            // would fail as a whole, on every pass.
            let query = HKSampleQueryDescriptor(
                predicates: [.correlation(
                    type: HKCorrelationType(.food),
                    predicate: Self.predicate(syncIdentifier: syncIdentifier)
                )],
                sortDescriptors: []
            )
            let correlations = try await query.result(for: store).map { $0 as HKObject }
            if !correlations.isEmpty {
                try await store.delete(correlations)
            }
            // Deleting a correlation doesn't delete its samples, so delete
            // them by their own sync identifiers, one type at a time. This
            // also sweeps up samples left by an earlier, interrupted
            // deletion. Types the user stopped sharing can't be deleted and
            // are skipped; their samples stay in Health until the engine
            // deletes them as leftovers once access returns.
            for type in HealthDataType.dietaryTypes where authorizationStatus(for: type) == .authorized {
                try await deleteFoodSample(FoodSampleDeletion(syncIdentifier: syncIdentifier, healthKitIdentifier: type.identifier))
            }
        }
    }

    public func deleteFoodSample(_ deletion: FoodSampleDeletion) async throws {
        try requireAvailable()
        _ = try await store.deleteObjects(
            of: try Self.quantityType(.dietary(deletion.healthKitIdentifier)),
            predicate: Self.predicate(syncIdentifier: deletion.sampleSyncIdentifier)
        )
    }

    // MARK: Background delivery

    public func enableBackgroundDelivery() async throws {
        try requireAvailable()
        #if os(iOS) || os(watchOS) || os(visionOS)
        try await store.enableBackgroundDelivery(for: HKQuantityType(.bodyMass), frequency: .immediate)
        try await store.enableBackgroundDelivery(for: HKQuantityType(.activeEnergyBurned), frequency: .hourly)
        #endif
    }

    public func observeChanges() -> AsyncStream<HealthObserverEvent> {
        let (stream, continuation) = AsyncStream<HealthObserverEvent>.makeStream()
        guard isAvailable() else {
            continuation.finish()
            return stream
        }
        let observed: [(HealthDataType, HKQuantityType)] = [
            (.bodyMass, HKQuantityType(.bodyMass)),
            (.activeEnergy, HKQuantityType(.activeEnergyBurned)),
        ]
        let queries = observed.map { type, sampleType in
            HKObserverQuery(sampleType: sampleType, predicate: nil) { _, completionHandler, error in
                let handler = UncheckedSendable(completionHandler)
                guard error == nil else {
                    // Nothing to sync; let HealthKit know the update was seen.
                    handler.value()
                    return
                }
                continuation.yield(HealthObserverEvent(type: type) { handler.value() })
            }
        }
        for query in queries {
            store.execute(query)
        }
        let running = UncheckedSendable((store, queries))
        continuation.onTermination = { _ in
            let (store, queries) = running.value
            for query in queries {
                store.stop(query)
            }
        }
        return stream
    }

    // MARK: Mapping

    private func requireAvailable() throws(HealthGatewayError) {
        guard isAvailable() else { throw .unavailable }
    }

    static func quantityType(_ type: HealthDataType) throws(HealthGatewayError) -> HKQuantityType {
        let identifier = HKQuantityTypeIdentifier(rawValue: type.identifier)
        guard let quantityType = HKObjectType.quantityType(forIdentifier: identifier) else {
            throw .unknownType(type.identifier)
        }
        return quantityType
    }

    /// The type to ask read access for: a characteristic type for date of
    /// birth and biological sex, otherwise a quantity type.
    static func objectType(_ type: HealthDataType) throws(HealthGatewayError) -> HKObjectType {
        guard type.isCharacteristic else { return try quantityType(type) }
        let identifier = HKCharacteristicTypeIdentifier(rawValue: type.identifier)
        guard let characteristicType = HKObjectType.characteristicType(forIdentifier: identifier) else {
            throw .unknownType(type.identifier)
        }
        return characteristicType
    }

    /// Health's biological sex as the profile's. "Other" and not set are
    /// both `.notSet`: the formula has no constant for "other".
    static func bodySex(_ sex: HKBiologicalSex) -> BodySex {
        switch sex {
        case .female: .female
        case .male: .male
        case .notSet, .other: .notSet
        @unknown default: .notSet
        }
    }

    /// Health's date of birth (Gregorian year, month and day) as the start
    /// of that day in the current time zone, or `nil` if it's incomplete.
    static func birthDate(from components: DateComponents) -> Date? {
        guard let year = components.year, let month = components.month, let day = components.day else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    static func unit(for unit: NutrientUnit) -> HKUnit {
        switch unit {
        case .kilocalories: .kilocalorie()
        case .grams: .gram()
        case .milligrams: .gramUnit(with: .milli)
        case .micrograms: .gramUnit(with: .micro)
        }
    }

    static func syncMetadata(identifier: String, version: Int) -> [String: Any] {
        [
            HKMetadataKeySyncIdentifier: identifier,
            HKMetadataKeySyncVersion: NSNumber(value: version),
        ]
    }

    private static func predicate(syncIdentifier: String) -> NSPredicate {
        HKQuery.predicateForObjects(withMetadataKey: HKMetadataKeySyncIdentifier, allowedValues: [syncIdentifier])
    }

    private static func snapshot(of sample: HKSample, value: Double) -> HealthSampleSnapshot {
        HealthSampleSnapshot(
            sampleUUID: sample.uuid,
            syncIdentifier: sample.metadata?[HKMetadataKeySyncIdentifier] as? String,
            syncVersion: (sample.metadata?[HKMetadataKeySyncVersion] as? NSNumber)?.intValue,
            date: sample.startDate,
            value: value,
            sourceName: sample.sourceRevision.source.name
        )
    }

    /// A deleted object with the sync metadata it was saved with.
    private static func deletedSnapshot(of object: HKDeletedObject) -> HealthDeletedSample {
        HealthDeletedSample(
            sampleUUID: object.uuid,
            syncIdentifier: object.metadata?[HKMetadataKeySyncIdentifier] as? String,
            syncVersion: (object.metadata?[HKMetadataKeySyncVersion] as? NSNumber)?.intValue
        )
    }

    static func archive(_ anchor: HKQueryAnchor) throws -> Data {
        try NSKeyedArchiver.archivedData(withRootObject: anchor, requiringSecureCoding: true)
    }

    static func unarchiveAnchor(_ data: Data) throws(HealthGatewayError) -> HKQueryAnchor {
        guard let anchor = try? NSKeyedUnarchiver.unarchivedObject(ofClass: HKQueryAnchor.self, from: data) else {
            throw .invalidAnchor
        }
        return anchor
    }
}

/// Carries a HealthKit value that isn't marked `Sendable` across a
/// concurrency boundary. Only used for values HealthKit itself calls from
/// arbitrary threads (completion handlers, the store and its queries).
private struct UncheckedSendable<Value>: @unchecked Sendable {
    let value: Value

    init(_ value: Value) {
        self.value = value
    }
}
#endif
