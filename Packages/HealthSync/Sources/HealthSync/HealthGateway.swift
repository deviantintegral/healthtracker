import Foundation
import HealthCore
import Synchronization

/// A Health data type the app reads or writes.
public enum HealthDataType: Hashable, Sendable {
    /// Weight: read (imports) and write (app entries).
    case bodyMass
    /// Active Energy: read only.
    case activeEnergy
    /// A dietary quantity type, by its HealthKit identifier (see
    /// `Nutrient.healthKitIdentifier`): write only.
    case dietary(String)
    /// Height: read only, for the profile.
    case height
    /// Date of birth, a characteristic: read only, for the profile.
    case dateOfBirth
    /// Biological sex, a characteristic: read only, for the profile.
    case biologicalSex

    /// The HealthKit type identifier.
    public var identifier: String {
        switch self {
        case .bodyMass: "HKQuantityTypeIdentifierBodyMass"
        case .activeEnergy: "HKQuantityTypeIdentifierActiveEnergyBurned"
        case .dietary(let identifier): identifier
        case .height: "HKQuantityTypeIdentifierHeight"
        case .dateOfBirth: "HKCharacteristicTypeIdentifierDateOfBirth"
        case .biologicalSex: "HKCharacteristicTypeIdentifierBiologicalSex"
        }
    }

    /// Whether HealthKit keeps this type as a characteristic (one value per
    /// person, not samples).
    public var isCharacteristic: Bool {
        switch self {
        case .dateOfBirth, .biologicalSex: true
        case .bodyMass, .activeEnergy, .dietary, .height: false
        }
    }

    /// One dietary type per catalogue nutrient that HealthKit has a type for.
    public static var dietaryTypes: [HealthDataType] {
        Nutrient.allCases.compactMap(\.healthKitIdentifier).map(HealthDataType.dietary)
    }

    /// The types the app asks to write: body mass and the dietary types.
    public static var shareTypes: Set<HealthDataType> {
        Set([.bodyMass] + dietaryTypes)
    }

    /// The types the profile reads: date of birth, biological sex and height.
    public static var profileTypes: Set<HealthDataType> {
        [.dateOfBirth, .biologicalSex, .height]
    }

    /// The types the app asks to read: body mass, Active Energy and the
    /// profile types.
    public static var readTypes: Set<HealthDataType> {
        Set([.bodyMass, .activeEnergy]).union(profileTypes)
    }
}

/// The sample types read incrementally with an anchored query. The raw value
/// is the HealthKit type identifier, which is also the key the anchor is
/// stored under in `HealthSyncState`.
public enum HealthAnchoredType: String, CaseIterable, Sendable {
    case bodyMass = "HKQuantityTypeIdentifierBodyMass"
    case food = "HKCorrelationTypeIdentifierFood"
}

/// Whether the app may write a type. HealthKit hides read authorization
/// (unreadable data just looks absent), so there is no read status.
public enum HealthWriteAuthorization: Sendable, Equatable {
    case notDetermined
    case denied
    case authorized
}

/// The changes to one anchored type since an anchor.
public struct HealthChanges: Sendable, Equatable {
    /// Samples added since the anchor. For food, `value` is the
    /// correlation's energy in kilocalories (0 if it has none).
    public var added: [HealthSampleSnapshot]
    /// Samples deleted since the anchor, with the sync identifier and
    /// version they carried (if their writer set them). HealthKit reports a
    /// sample replaced by a higher sync version as deleted, too.
    public var deleted: [HealthDeletedSample]
    /// The opaque anchor to pass next time; persist it in `HealthSyncState`.
    public var anchor: Data

    /// UUIDs of samples deleted since the anchor.
    public var deletedSampleUUIDs: [UUID] { deleted.map(\.sampleUUID) }

    public init(added: [HealthSampleSnapshot], deleted: [HealthDeletedSample], anchor: Data) {
        self.added = added
        self.deleted = deleted
        self.anchor = anchor
    }

    /// Changes whose deletions carry no sync metadata.
    public init(added: [HealthSampleSnapshot], deletedSampleUUIDs: [UUID], anchor: Data) {
        self.init(added: added, deleted: deletedSampleUUIDs.map { HealthDeletedSample(sampleUUID: $0) }, anchor: anchor)
    }
}

/// One day's Active Energy total. `date` is the start of the day's bucket.
public struct DailyEnergy: Sendable, Equatable {
    public var date: Date
    public var kilocalories: Double

    public init(date: Date, kilocalories: Double) {
        self.date = date
        self.kilocalories = kilocalories
    }
}

/// A background update for an observed type. Call `complete()` once the
/// resulting sync run has finished, so HealthKit stops waking the app for it.
public struct HealthObserverEvent: Sendable {
    public let type: HealthDataType
    private let completion: Once

    public init(type: HealthDataType, completion: @escaping @Sendable () -> Void) {
        self.type = type
        self.completion = Once(completion)
    }

    /// Tells HealthKit the update was handled. Extra calls do nothing.
    public func complete() {
        completion.run()
    }

    private final class Once: Sendable {
        private let action: Mutex<(@Sendable () -> Void)?>

        init(_ action: @escaping @Sendable () -> Void) {
            self.action = Mutex(action)
        }

        func run() {
            action.withLock { action in
                let pending = action
                action = nil
                return pending
            }?()
        }
    }
}

public enum HealthGatewayError: Error, Equatable, Sendable {
    /// Health data isn't available on this device (for example on a Mac).
    case unavailable
    /// The app may not write this type (HealthKit type identifier).
    case notAuthorized(String)
    /// A stored anchor couldn't be decoded; query from scratch instead.
    case invalidAnchor
    /// HealthKit has no type with this identifier.
    case unknownType(String)
}

/// The HealthKit calls the sync engine makes. `HealthKitGateway` is the real
/// implementation; `FakeHealthGateway` keeps samples in memory for tests.
///
/// Every save carries a sync identifier and version: Health keeps one sample
/// per identifier, replacing it only when a save has a higher version, so
/// retries and writes from several devices collapse to one sample.
public protocol HealthGateway: Sendable {
    /// Whether this device has a Health store. False on a Mac.
    func isAvailable() async -> Bool

    /// Shows the Health permission sheet for any types not yet asked about.
    func requestAuthorization(toShare: Set<HealthDataType>, read: Set<HealthDataType>) async throws

    /// Whether the app may write `type`.
    func authorizationStatus(for type: HealthDataType) async -> HealthWriteAuthorization

    /// Samples added and deleted since `anchor`, or all current samples when
    /// `anchor` is `nil`. Unreadable data looks absent, except the app's own.
    func changes(for type: HealthAnchoredType, since anchor: Data?) async throws -> HealthChanges

    /// Daily Active Energy totals from the start of `start`'s day in
    /// `timeZone`, one per day that has data, in day order.
    func dailyActiveEnergy(since start: Date, timeZone: TimeZone) async throws -> [DailyEnergy]

    /// Saves a body mass sample, replacing an older version of it.
    func saveWeight(kilograms: Double, date: Date, sync: HealthSyncMetadata) async throws

    /// Saves a food correlation and its samples, replacing an older version.
    /// A description with no samples writes nothing.
    func saveFood(_ food: FoodCorrelationDescription) async throws

    /// Deletes the app's samples with this sync identifier (for food, the
    /// correlation and its nutrient samples of the types the app may still
    /// write). Deleting nothing is not an error.
    func deleteObjects(syncIdentifier: String, kind: HealthSyncKind) async throws

    /// Deletes the app's sample of one dietary type inside a food
    /// correlation, by the sample's own sync identifier. Throws if the app
    /// may not write that type. Deleting nothing is not an error.
    func deleteFoodSample(_ deletion: FoodSampleDeletion) async throws

    /// Asks HealthKit to wake the app for new body mass (immediately) and
    /// Active Energy (hourly) data.
    func enableBackgroundDelivery() async throws

    /// Background updates for body mass and Active Energy, until the stream
    /// is cancelled.
    func observeChanges() async -> AsyncStream<HealthObserverEvent>

    /// The date of birth, biological sex and latest height in Health. Never
    /// throws: anything unreadable or unset (including no Health store, and
    /// a sex other than female or male) comes back as `nil` or `.notSet`.
    func readProfile() async -> BodyProfile
}
