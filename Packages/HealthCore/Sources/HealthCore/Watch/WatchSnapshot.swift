import Foundation

/// What the iPhone tells the Apple Watch: today's calories and meals, the
/// display units, the latest weight and the foods one tap can log. The watch keeps
/// no store of its own; it shows the last snapshot it received.
///
/// Both ends ship in one app bundle, so a snapshot with another format
/// version is rejected rather than migrated.
public struct WatchSnapshot: Codable, Hashable, Sendable {
    public static let currentFormatVersion = 2
    /// Keeps the application context small: no more foods than this.
    public static let maximumFoods = 20
    /// Keeps the application context small: no more of today's entries
    /// than this, across all meals (`WatchMealList.build`).
    public static let maximumMealEntries = 30

    /// A food the watch can log with one tap.
    public struct Food: Codable, Hashable, Sendable, Identifiable {
        /// Opaque to the watch: the iPhone's identifier for the food.
        public var id: String
        public var name: String
        public var brand: String?
        /// What a tap logs.
        public var amount: EntryAmount
        /// How the amount reads, for example "2 slices" or "60 g".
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

    /// One of today's saved meals, as Today lists it.
    public struct Meal: Codable, Hashable, Sendable, Identifiable {
        /// Opaque to the watch: the iPhone's identifier for the meal.
        public var id: String
        public var mealType: MealType
        public var time: Date
        /// The whole meal's energy, including entries left out.
        public var kilocalories: Double
        /// The meal's entries in the order they were logged, possibly cut
        /// short to keep the snapshot small.
        public var entries: [Entry]
        /// How many entries were left out ("and N more").
        public var omittedEntryCount: Int

        public init(id: String, mealType: MealType, time: Date, kilocalories: Double, entries: [Entry], omittedEntryCount: Int = 0) {
            self.id = id
            self.mealType = mealType
            self.time = time
            self.kilocalories = kilocalories
            self.entries = entries
            self.omittedEntryCount = omittedEntryCount
        }
    }

    /// A food logged in one of today's meals.
    public struct Entry: Codable, Hashable, Sendable {
        public var name: String
        public var kilocalories: Double

        public init(name: String, kilocalories: Double) {
            self.name = name
            self.kilocalories = kilocalories
        }
    }

    /// The latest weight, of any origin (`WeightEntry.newestFirst`).
    public struct LatestWeight: Codable, Hashable, Sendable, Identifiable {
        /// Opaque to the watch: the iPhone's identifier for the weight,
        /// which an edit request names.
        public var id: String
        public var kilograms: Double
        public var timestamp: Date
        /// Whether the watch may change it: only weights entered in
        /// HealthTracker. Weights from Apple Health are read-only.
        public var isEditable: Bool

        public init(id: String, kilograms: Double, timestamp: Date, isEditable: Bool) {
            self.id = id
            self.kilograms = kilograms
            self.timestamp = timestamp
            self.isEditable = isEditable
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
    public var latestWeight: LatestWeight?
    /// Today's meals in time order (`WatchMealList.build`).
    public var meals: [Meal]
    public var foods: [Food]
    /// The outcomes of the latest requests (`WatchRequestLedger`), so the
    /// watch can update a request it queued.
    public var requestOutcomes: [WatchLogOutcome]
    /// The weight goal in kg; `nil` when there's none. Optional, so a snapshot
    /// from before weight goals still decodes.
    public var goalKilograms: Double?
    /// Kilograms from the trend to the goal; `nil` without a goal or a trend weight.
    public var weightToGoKilograms: Double?
    /// The target day, else the projected one (`WeightGoalSummary.date`).
    public var goalDate: LoggedDay?
    /// Whether the goal is reached; `nil` when there's no goal.
    public var goalReached: Bool?
    /// Whether `goalDate` is the target day (true) or a projected one (false);
    /// `nil` without a date. Optional, for snapshots from before this field.
    public var goalDateIsTarget: Bool?
    /// Why there's no date: `"notMovingTowardsGoal"` or `"moreThanTwoYears"`;
    /// `nil` otherwise. Optional, for snapshots from before this field.
    public var goalUnreachableReason: String?
    /// The trend weight the goal's progress is measured from, so the watch's
    /// goal line names it as the iPhone's does; `nil` without a goal or a
    /// trend. Optional, for snapshots from before this field.
    public var trendKilograms: Double?

    /// `goalDate` as the goal text takes it.
    public var goalDisplayDate: WeightGoalSummary.DisplayDate? {
        guard let goalDate else { return nil }
        return goalDateIsTarget == true ? .target(goalDate) : .projected(goalDate)
    }

    /// `goalUnreachableReason` as the goal text takes it.
    public var goalUnreachable: WeightGoalSummary.Unreachable? {
        switch goalUnreachableReason {
        case "notMovingTowardsGoal": .notMovingTowardsGoal
        case "moreThanTwoYears": .moreThanTwoYears
        default: nil
        }
    }

    public init(
        day: LoggedDay,
        eatenKilocalories: Double,
        goalKilocalories: Double?,
        remaining: RemainingCalories,
        createdAt: Date,
        energyUnit: EnergyUnit,
        weightUnit: SiriAnswers.WeightUnit,
        latestWeight: LatestWeight?,
        meals: [Meal] = [],
        foods: [Food],
        requestOutcomes: [WatchLogOutcome] = [],
        weightGoal: WeightGoalSummary? = nil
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
        self.latestWeight = latestWeight
        self.meals = meals
        self.foods = Array(foods.prefix(Self.maximumFoods))
        self.requestOutcomes = requestOutcomes
        goalKilograms = weightGoal?.goalKilograms
        weightToGoKilograms = weightGoal?.weightToGoKilograms
        goalDate = weightGoal?.date?.day
        goalReached = weightGoal?.isReached
        goalDateIsTarget = weightGoal?.date.map { if case .target = $0 { true } else { false } }
        trendKilograms = weightGoal?.trendKilograms
        goalUnreachableReason = weightGoal?.unreachable.map {
            switch $0 {
            case .notMovingTowardsGoal: "notMovingTowardsGoal"
            case .moreThanTwoYears: "moreThanTwoYears"
            }
        }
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
        list(favorites + recents, favoriteIDs: Set(favorites.map(\.id)), limit: limit, amountText: amountText)
    }

    /// `candidates` in order, without duplicates or foods with no amount
    /// to log, up to `limit`.
    static func list(
        _ candidates: some Sequence<WatchFoodCandidate>,
        favoriteIDs: Set<String>,
        limit: Int,
        amountText: (EntryAmount) -> String
    ) -> [WatchSnapshot.Food] {
        var seen = Set<String>()
        var foods: [WatchSnapshot.Food] = []
        for candidate in candidates {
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

/// Today's meals as the watch's Today page lists them.
public enum WatchMealList {
    /// `meals` in time order, leaving out meals with no entries (the
    /// iPhone's Log keeps empty meals as UI state only). Entries are kept
    /// in order across the day until `limit`; each meal past it keeps its
    /// type, time and energy and counts what was left out.
    public static func build(_ meals: [WatchSnapshot.Meal], limit: Int = WatchSnapshot.maximumMealEntries) -> [WatchSnapshot.Meal] {
        var remaining = max(limit, 0)
        return meals
            .filter { !$0.entries.isEmpty }
            .enumerated()
            // Meals at the same time keep the order given.
            .sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }
            .map { _, meal in
                var trimmed = meal
                let kept = min(remaining, meal.entries.count)
                trimmed.entries = Array(meal.entries.prefix(kept))
                trimmed.omittedEntryCount = meal.omittedEntryCount + meal.entries.count - kept
                remaining -= kept
                return trimmed
            }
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
        try checkVersion(of: data, supported: current...current)
    }

    /// For a message whose earlier versions are still read.
    static func checkVersion(of data: Data, supported: ClosedRange<Int>) throws {
        let header = try decoder.decode(Header.self, from: data)
        guard supported.contains(header.formatVersion) else {
            throw WatchMessageError.unsupportedVersion(header.formatVersion)
        }
    }
}

public enum WatchMessageError: Error, Equatable, Sendable {
    /// The message was made by another version of the app.
    case unsupportedVersion(Int)
}
