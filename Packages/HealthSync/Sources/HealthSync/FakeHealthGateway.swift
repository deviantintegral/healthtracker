import Foundation
import HealthCore

/// An in-memory `HealthGateway` for tests and previews. It mirrors the
/// HealthKit behaviour the sync engine relies on:
///
/// - a save replaces the sample with the same sync identifier only when its
///   version is higher; otherwise the save is silently discarded;
/// - anchors are incremental: a replaced or deleted sample is reported as a
///   deletion, with the sync metadata it carried, to anyone holding an
///   anchor taken after it was added;
/// - writes need write authorization, and a food correlation fails as a whole
///   if any of its sample types isn't authorized;
/// - a food correlation's nutrient samples are kept by their own sync
///   identifiers, so a sample of a type left out of a later version stays;
///   deleting a food deletes its nutrient samples only of the types the app
///   may still write, and deleting one type's sample needs write access;
/// - unreadable types look empty except for the app's own samples, and an
///   unreadable profile type reads as unset.
public actor FakeHealthGateway: HealthGateway {
    /// The source name of samples the app saves through the gateway.
    public static let appSourceName = "HealthTracker"

    /// A sample in the fake store.
    public struct Sample: Sendable, Equatable {
        public let uuid: UUID
        public let syncIdentifier: String?
        public let syncVersion: Int?
        public let date: Date
        /// Kilograms for weight; the correlation's energy in kcal for food.
        public let value: Double
        public let sourceName: String
        /// The written correlation, for food samples.
        public let food: FoodCorrelationDescription?

        var snapshot: HealthSampleSnapshot {
            HealthSampleSnapshot(
                sampleUUID: uuid, syncIdentifier: syncIdentifier, syncVersion: syncVersion,
                date: date, value: value, sourceName: sourceName
            )
        }
    }

    /// One dietary sample inside a food correlation, kept by its own sync
    /// identifier as HealthKit keeps it.
    public struct NutrientSample: Sendable, Equatable {
        /// `FoodSampleSyncIdentifier.make(correlation:healthKitIdentifier:)`.
        public let syncIdentifier: String
        /// The food correlation's sync identifier.
        public let correlation: String
        public let healthKitIdentifier: String
        public let syncVersion: Int
        public let amount: Double
    }

    /// Thrown by writes once the `failAfter(writes:)` budget is used up.
    public struct SimulatedFailure: Error, Equatable {}

    private struct Stored {
        var sample: Sample
        var addedAt: Int
    }

    private struct Deletion {
        var uuid: UUID
        var syncIdentifier: String?
        var syncVersion: Int?
        var addedAt: Int
        var deletedAt: Int
    }

    private let available: Bool
    private var deniedShareTypes: Set<HealthDataType>
    private var unreadableTypes: Set<HealthDataType>
    private var shareStatus: [HealthDataType: HealthWriteAuthorization] = [:]
    private var authorizeEverything: Bool

    private var sequence = 0
    private var stored: [HealthAnchoredType: [Stored]] = [:]
    private var storedNutrientSamples: [NutrientSample] = []
    private var deletions: [HealthAnchoredType: [Deletion]] = [:]
    private var activeEnergy: [DailyEnergy] = []
    private var profile = BodyProfile()

    private var writeBudget: Int?
    private var failingDeletions: Set<String> = []
    /// Successful writes (saves and deletions) so far.
    public private(set) var writeCount = 0
    public private(set) var backgroundDeliveryEnabled = false
    private var observers: [UUID: AsyncStream<HealthObserverEvent>.Continuation] = [:]

    /// - Parameters:
    ///   - available: whether the device has Health data (false on a Mac).
    ///   - authorized: start as if the user had already granted every share
    ///     type except `deniedShareTypes`, without calling `requestAuthorization`.
    ///   - deniedShareTypes: share types the user turns off.
    ///   - unreadableTypes: read types the user turns off.
    public init(
        available: Bool = true,
        authorized: Bool = false,
        deniedShareTypes: Set<HealthDataType> = [],
        unreadableTypes: Set<HealthDataType> = []
    ) {
        self.available = available
        self.authorizeEverything = authorized
        self.deniedShareTypes = deniedShareTypes
        self.unreadableTypes = unreadableTypes
    }

    // MARK: Test controls

    /// Weight samples currently in the store, in insertion order.
    public var weights: [Sample] { stored[.bodyMass, default: []].map(\.sample) }

    /// Food correlations currently in the store, in insertion order.
    public var foods: [Sample] { stored[.food, default: []].map(\.sample) }

    /// The dietary samples of food correlations currently in the store, in
    /// insertion order. A sample can outlive its correlation.
    public var nutrientSamples: [NutrientSample] { storedNutrientSamples }

    /// Sets the share types the user turns off on the next authorization request.
    public func setDeniedShareTypes(_ types: Set<HealthDataType>) {
        deniedShareTypes = types
    }

    /// Changes whether the app may write a type, as the user does later in
    /// the Health app's settings.
    public func setWriteAccess(_ status: HealthWriteAuthorization, for type: HealthDataType) {
        shareStatus[type] = status
    }

    /// Replaces the read types the user turns off.
    public func setUnreadableTypes(_ types: Set<HealthDataType>) {
        unreadableTypes = types
    }

    /// Makes writes throw `SimulatedFailure` after `writes` more successful
    /// writes; `nil` lifts the limit.
    public func failAfter(writes: Int?) {
        writeBudget = writes
    }

    /// Makes `deleteObjects` (by record sync identifier) and
    /// `deleteFoodSample` (by the sample's own sync identifier) throw
    /// `SimulatedFailure` for these identifiers (as HealthKit does when a
    /// sample's type can't be deleted); an empty set lifts it.
    public func failDeletions(of syncIdentifiers: Set<String>) {
        failingDeletions = syncIdentifiers
    }

    /// Adds a weight written by another source, such as a smart scale.
    @discardableResult
    public func addExternalWeight(kilograms: Double, date: Date, sourceName: String, syncIdentifier: String? = nil, syncVersion: Int? = nil) -> UUID {
        let sample = Sample(
            uuid: UUID(), syncIdentifier: syncIdentifier, syncVersion: syncVersion,
            date: date, value: kilograms, sourceName: sourceName, food: nil
        )
        insert(sample, into: .bodyMass)
        return sample.uuid
    }

    /// Deletes a sample as the user would in the Health app.
    public func deleteSample(_ uuid: UUID) {
        for type in HealthAnchoredType.allCases {
            remove(where: { $0.uuid == uuid }, from: type)
        }
    }

    /// Replaces the Active Energy daily totals.
    public func setActiveEnergy(_ days: [DailyEnergy]) {
        activeEnergy = days.sorted { $0.date < $1.date }
    }

    /// Replaces the date of birth, sex and height in the store. A sex the
    /// app has no value for ("other" in Health) is `.notSet`, as
    /// `HealthKitGateway` maps it.
    public func setProfile(_ profile: BodyProfile) {
        self.profile = profile
    }

    /// Delivers a background update to every observer and waits until each
    /// one calls `complete()`. Call `observeChanges()` first, and keep
    /// consuming the stream, or this never returns.
    public func sendObserverUpdate(for type: HealthDataType) async {
        let continuations = Array(observers.values)
        for continuation in continuations {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                continuation.yield(HealthObserverEvent(type: type) { done.resume() })
            }
        }
    }

    // MARK: HealthGateway

    public func isAvailable() -> Bool { available }

    public func requestAuthorization(toShare: Set<HealthDataType>, read: Set<HealthDataType>) throws {
        try requireAvailable()
        for type in toShare where shareStatus[type] == nil {
            shareStatus[type] = deniedShareTypes.contains(type) ? .denied : .authorized
        }
    }

    public func authorizationStatus(for type: HealthDataType) -> HealthWriteAuthorization {
        if let status = shareStatus[type] { return status }
        if authorizeEverything, HealthDataType.shareTypes.contains(type) {
            return deniedShareTypes.contains(type) ? .denied : .authorized
        }
        return .notDetermined
    }

    public func changes(for type: HealthAnchoredType, since anchor: Data?) throws -> HealthChanges {
        try requireAvailable()
        let since = try anchor.map(Self.decodeAnchor) ?? 0
        let readable = isReadable(type)
        let added = stored[type, default: []]
            .filter { $0.addedAt > since && (readable || $0.sample.sourceName == Self.appSourceName) }
            .map(\.sample.snapshot)
        // A sample added and deleted since the anchor was never seen: skip it.
        let deleted = deletions[type, default: []]
            .filter { $0.deletedAt > since && $0.addedAt <= since }
            .map { HealthDeletedSample(sampleUUID: $0.uuid, syncIdentifier: $0.syncIdentifier, syncVersion: $0.syncVersion) }
        return HealthChanges(added: added, deleted: deleted, anchor: Self.encodeAnchor(sequence))
    }

    public func dailyActiveEnergy(since start: Date, timeZone: TimeZone) throws -> [DailyEnergy] {
        try requireAvailable()
        guard !unreadableTypes.contains(.activeEnergy) else { return [] }
        let startOfDay = LoggedDay(date: start, timeZone: timeZone).start(in: timeZone)
        return activeEnergy.filter { $0.date >= startOfDay }
    }

    public func saveWeight(kilograms: Double, date: Date, sync: HealthSyncMetadata) throws {
        try requireAvailable()
        try requireWriteAuthorization(.bodyMass)
        try spendWrite()
        save(Sample(
            uuid: UUID(), syncIdentifier: sync.identifier, syncVersion: sync.version,
            date: date, value: kilograms, sourceName: Self.appSourceName, food: nil
        ), into: .bodyMass)
    }

    public func saveFood(_ food: FoodCorrelationDescription) throws {
        try requireAvailable()
        guard !food.samples.isEmpty else { return }
        for sample in food.samples {
            try requireWriteAuthorization(.dietary(sample.healthKitIdentifier))
        }
        try spendWrite()
        let energy = food.samples.first { $0.healthKitIdentifier == Nutrient.energy.healthKitIdentifier }?.amount ?? 0
        save(Sample(
            uuid: UUID(), syncIdentifier: food.syncIdentifier, syncVersion: food.version,
            date: food.date, value: energy, sourceName: Self.appSourceName, food: food
        ), into: .food)
        // Each nutrient sample follows the same rule by its own identifier,
        // so a type left out of this version keeps its older sample.
        for sample in food.samples {
            saveNutrient(NutrientSample(
                syncIdentifier: FoodSampleSyncIdentifier.make(correlation: food.syncIdentifier, healthKitIdentifier: sample.healthKitIdentifier),
                correlation: food.syncIdentifier,
                healthKitIdentifier: sample.healthKitIdentifier,
                syncVersion: food.version,
                amount: sample.amount
            ))
        }
    }

    public func deleteObjects(syncIdentifier: String, kind: HealthSyncKind) throws {
        try requireAvailable()
        guard !failingDeletions.contains(syncIdentifier) else { throw SimulatedFailure() }
        try spendWrite()
        let type: HealthAnchoredType = switch kind {
        case .weight: .bodyMass
        case .food: .food
        }
        // HealthKit only lets an app delete its own samples.
        remove(where: { $0.syncIdentifier == syncIdentifier && $0.sourceName == Self.appSourceName }, from: type)
        if kind == .food {
            // As `HealthKitGateway` does: the nutrient samples of types the
            // app may no longer write stay in Health.
            storedNutrientSamples.removeAll {
                $0.correlation == syncIdentifier && authorizationStatus(for: .dietary($0.healthKitIdentifier)) == .authorized
            }
        }
    }

    public func deleteFoodSample(_ deletion: FoodSampleDeletion) throws {
        try requireAvailable()
        guard !failingDeletions.contains(deletion.sampleSyncIdentifier) else { throw SimulatedFailure() }
        try requireWriteAuthorization(.dietary(deletion.healthKitIdentifier))
        try spendWrite()
        storedNutrientSamples.removeAll { $0.syncIdentifier == deletion.sampleSyncIdentifier }
    }

    public func enableBackgroundDelivery() throws {
        try requireAvailable()
        backgroundDeliveryEnabled = true
    }

    public func observeChanges() -> AsyncStream<HealthObserverEvent> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<HealthObserverEvent>.makeStream()
        observers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeObserver(id) }
        }
        return stream
    }

    public func readProfile() -> BodyProfile {
        guard available else { return BodyProfile() }
        return BodyProfile(
            birthDate: unreadableTypes.contains(.dateOfBirth) ? nil : profile.birthDate,
            sex: unreadableTypes.contains(.biologicalSex) ? .notSet : profile.sex,
            heightCentimetres: unreadableTypes.contains(.height) ? nil : profile.heightCentimetres
        )
    }

    // MARK: Internals

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func requireAvailable() throws(HealthGatewayError) {
        guard available else { throw .unavailable }
    }

    private func requireWriteAuthorization(_ type: HealthDataType) throws(HealthGatewayError) {
        guard authorizationStatus(for: type) == .authorized else { throw .notAuthorized(type.identifier) }
    }

    private func spendWrite() throws(SimulatedFailure) {
        if let budget = writeBudget {
            guard budget > 0 else { throw SimulatedFailure() }
            writeBudget = budget - 1
        }
        writeCount += 1
    }

    private func isReadable(_ type: HealthAnchoredType) -> Bool {
        switch type {
        case .bodyMass: !unreadableTypes.contains(.bodyMass)
        // The app never asks to read dietary types, so it sees only its own food.
        case .food: false
        }
    }

    /// Saves with HealthKit's sync identifier rules: replace a lower version,
    /// discard the save otherwise.
    private func save(_ sample: Sample, into type: HealthAnchoredType) {
        if let identifier = sample.syncIdentifier,
           let existing = stored[type, default: []].first(where: { $0.sample.syncIdentifier == identifier }) {
            guard (sample.syncVersion ?? 0) > (existing.sample.syncVersion ?? 0) else { return }
            remove(where: { $0.uuid == existing.sample.uuid }, from: type)
        }
        insert(sample, into: type)
    }

    /// Saves a nutrient sample with the same sync identifier rules.
    private func saveNutrient(_ sample: NutrientSample) {
        if let index = storedNutrientSamples.firstIndex(where: { $0.syncIdentifier == sample.syncIdentifier }) {
            guard sample.syncVersion > storedNutrientSamples[index].syncVersion else { return }
            storedNutrientSamples.remove(at: index)
        }
        storedNutrientSamples.append(sample)
    }

    private func insert(_ sample: Sample, into type: HealthAnchoredType) {
        sequence += 1
        stored[type, default: []].append(Stored(sample: sample, addedAt: sequence))
    }

    private func remove(where matches: (Sample) -> Bool, from type: HealthAnchoredType) {
        let removed = stored[type, default: []].filter { matches($0.sample) }
        guard !removed.isEmpty else { return }
        stored[type, default: []].removeAll { matches($0.sample) }
        for entry in removed {
            sequence += 1
            deletions[type, default: []].append(Deletion(
                uuid: entry.sample.uuid,
                syncIdentifier: entry.sample.syncIdentifier,
                syncVersion: entry.sample.syncVersion,
                addedAt: entry.addedAt,
                deletedAt: sequence
            ))
        }
    }

    private static func encodeAnchor(_ sequence: Int) -> Data {
        Data("fake-anchor:\(sequence)".utf8)
    }

    private static func decodeAnchor(_ data: Data) throws(HealthGatewayError) -> Int {
        let text = String(decoding: data, as: UTF8.self)
        guard text.hasPrefix("fake-anchor:"), let value = Int(text.dropFirst("fake-anchor:".count)) else {
            throw .invalidAnchor
        }
        return value
    }
}
