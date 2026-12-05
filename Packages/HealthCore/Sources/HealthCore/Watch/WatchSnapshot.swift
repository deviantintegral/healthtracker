import Foundation

/// What the iPhone tells the Apple Watch: today's calories, the display
/// units, the latest weight and the foods one tap can log. The watch keeps
/// no store of its own; it shows the last snapshot it received.
///
/// Both ends ship in one app bundle, so a snapshot with another format
/// version is rejected rather than migrated.
public struct WatchSnapshot: Codable, Hashable, Sendable {
    public static let currentFormatVersion = 1
    /// Keeps the application context small: no more foods than this.
    public static let maximumFoods = 20

    /// A food the watch can log with one tap.
    public struct Food: Codable, Hashable, Sendable, Identifiable {
        /// Opaque to the watch: the iPhone's identifier for the food.
        public var id: String
        public var name: String
        public var brand: String?
        /// What a tap logs.
        public var amount: EntryAmount
        /// How the amount reads, for example "1 × 1 slice" or "60 g".
        public var amountText: String
        public var isFavorite: Bool

        public init(id: String, name: String, brand: String?, amount: EntryAmount, amountText: String, isFavorite: Bool) {
            self.id = id
            self.name = name
            self.brand = brand
            self.amount = amount
            self.amountText = amountText
            self.isFavorite = isFavorite
        }
    }

    public var formatVersion: Int
    /// The day the totals describe, in the iPhone's time zone.
    public var day: LoggedDay
    public var eatenKilocalories: Double
    public var goalKilocalories: Double?
    /// `nil` when no goal is set.
    public var remainingKilocalories: Double?
    public var createdAt: Date
    public var energyUnit: EnergyUnit
    public var weightUnit: SiriAnswers.WeightUnit
    public var latestWeightKilograms: Double?
    public var foods: [Food]
    /// The outcomes of the latest requests (`WatchRequestLedger`), so the
    /// watch can update a request it queued.
    public var requestOutcomes: [WatchLogOutcome]

    public init(
        day: LoggedDay,
        eatenKilocalories: Double,
        goalKilocalories: Double?,
        remaining: RemainingCalories,
        createdAt: Date,
        energyUnit: EnergyUnit,
        weightUnit: SiriAnswers.WeightUnit,
        latestWeightKilograms: Double?,
        foods: [Food],
        requestOutcomes: [WatchLogOutcome] = []
    ) {
        formatVersion = Self.currentFormatVersion
        self.day = day
        self.eatenKilocalories = eatenKilocalories
        self.goalKilocalories = goalKilocalories
        switch remaining {
        case .noGoal: remainingKilocalories = nil
        case .kilocalories(let value): remainingKilocalories = value
        }
        self.createdAt = createdAt
        self.energyUnit = energyUnit
        self.weightUnit = weightUnit
        self.latestWeightKilograms = latestWeightKilograms
        self.foods = Array(foods.prefix(Self.maximumFoods))
        self.requestOutcomes = requestOutcomes
    }

    public var remaining: RemainingCalories {
        remainingKilocalories.map { .kilocalories($0) } ?? .noGoal
    }

    /// Whether the snapshot describes an earlier day than `now`'s, so its
    /// totals are yesterday's (or older) and mustn't be shown as today's.
    public func isStale(now: Date, timeZone: TimeZone) -> Bool {
        day < LoggedDay(date: now, timeZone: timeZone)
    }

    // MARK: Encoding

    public func encoded() throws -> Data {
        try WatchCoding.encoder.encode(self)
    }

    /// Decodes a snapshot, rejecting other format versions.
    public static func decode(_ data: Data) throws -> WatchSnapshot {
        try WatchCoding.checkVersion(of: data, current: currentFormatVersion)
        return try WatchCoding.decoder.decode(WatchSnapshot.self, from: data)
    }
}

/// A recent or favourite food, as the watch's food list sees it.
public struct WatchFoodCandidate: Hashable, Sendable {
    public var id: String
    public var name: String
    public var brand: String?
    /// The amount a tap would log, or `nil` when there's none to suggest.
    public var amount: EntryAmount?

    public init(id: String, name: String, brand: String?, amount: EntryAmount?) {
        self.id = id
        self.name = name
        self.brand = brand
        self.amount = amount
    }
}

public enum WatchFoodList {
    /// The watch's food list: favourites first (in the order given), then
    /// recents not already listed. A food with no amount to log is left
    /// out, and the list stops at `limit`.
    public static func build(
        favorites: [WatchFoodCandidate],
        recents: [WatchFoodCandidate],
        limit: Int = WatchSnapshot.maximumFoods,
        amountText: (EntryAmount) -> String
    ) -> [WatchSnapshot.Food] {
        var seen = Set<String>()
        var foods: [WatchSnapshot.Food] = []
        let favoriteIDs = Set(favorites.map(\.id))
        for candidate in favorites + recents {
            guard foods.count < limit else { break }
            guard let amount = candidate.amount, seen.insert(candidate.id).inserted else { continue }
            foods.append(WatchSnapshot.Food(
                id: candidate.id,
                name: candidate.name,
                brand: candidate.brand,
                amount: amount,
                amountText: amountText(amount),
                isFavorite: favoriteIDs.contains(candidate.id)
            ))
        }
        return foods
    }
}

/// The JSON coding both ends use: sorted keys, so the same value always
/// encodes to the same bytes.
enum WatchCoding {
    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }

    static var decoder: JSONDecoder { JSONDecoder() }

    private struct Header: Decodable {
        var formatVersion: Int
    }

    static func checkVersion(of data: Data, current: Int) throws {
        let header = try decoder.decode(Header.self, from: data)
        guard header.formatVersion == current else {
            throw WatchMessageError.unsupportedVersion(header.formatVersion)
        }
    }
}

public enum WatchMessageError: Error, Equatable, Sendable {
    /// The message was made by another version of the app.
    case unsupportedVersion(Int)
}
