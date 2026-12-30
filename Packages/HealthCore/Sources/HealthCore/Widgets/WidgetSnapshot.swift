import Foundation

/// What the app tells its Calories widget: one day's calories and macros,
/// and nothing else (no foods, meals or weights), since the file it is kept
/// in is shared with the widget's process.
///
/// The app and the widget ship in one bundle, so a file with another format
/// version is ignored rather than migrated: the app replaces it at launch.
public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public static let currentFormatVersion = 1

    /// A macro's total for the day.
    public struct MacroTotal: Codable, Equatable, Sendable {
        /// `nil` when no logged food lists the macro.
        public var grams: Double?
        /// Whether some foods don't list it, so there is at least this much.
        public var isLowerBound: Bool

        public init(grams: Double?, isLowerBound: Bool) {
            self.grams = grams
            self.isLowerBound = isLowerBound
        }
    }

    public let formatVersion: Int
    /// The day the totals describe, in the device's time zone.
    public let day: LoggedDay
    public let eatenKilocalories: Double
    public let goalKilocalories: Double?
    /// Includes Active Energy, as the app last knew it. `nil` without a goal.
    public let remainingKilocalories: Double?
    public let protein: MacroTotal
    public let carbohydrate: MacroTotal
    public let fat: MacroTotal
    public let energyUnit: EnergyUnit
    public let createdAt: Date

    /// `hasEntries` tells a day with nothing logged (0 g) from one whose
    /// foods don't list a macro.
    public init(
        day: LoggedDay,
        eatenKilocalories: Double,
        goalKilocalories: Double?,
        remaining: RemainingCalories,
        nutrition: DailyNutritionTotal,
        hasEntries: Bool,
        energyUnit: EnergyUnit,
        createdAt: Date
    ) {
        func total(_ macro: Macro) -> MacroTotal {
            MacroTotal(
                grams: nutrition.totals[macro.nutrient] ?? (hasEntries ? nil : 0),
                isLowerBound: nutrition.incomplete.contains(macro.nutrient)
            )
        }
        formatVersion = Self.currentFormatVersion
        self.day = day
        self.eatenKilocalories = eatenKilocalories
        self.goalKilocalories = goalKilocalories
        remainingKilocalories = if case .kilocalories(let value) = remaining { value } else { nil }
        protein = total(.protein)
        carbohydrate = total(.carbohydrate)
        fat = total(.fat)
        self.energyUnit = energyUnit
        self.createdAt = createdAt
    }

    public func total(of macro: Macro) -> MacroTotal {
        switch macro {
        case .protein: protein
        case .carbohydrate: carbohydrate
        case .fat: fat
        }
    }

    /// Whether the app should write this in place of `last` and reload the
    /// widget: something it shows has changed, or `last` is over an hour old
    /// (or from the future, after the clock was set back), so its "As of"
    /// time moves on. Other changes would only spend WidgetKit's daily
    /// reload budget.
    public func replaces(_ last: WidgetSnapshot?) -> Bool {
        guard let last, last.day == day, last.energyUnit == energyUnit else { return true }
        return abs(createdAt.timeIntervalSince(last.createdAt)) > 3600
            || WatchComplication(self).accessibilityLabel != WatchComplication(last).accessibilityLabel
            || WidgetCalories.macroLines(self) != WidgetCalories.macroLines(last)
    }

    // MARK: Encoding

    public func encoded() throws -> Data {
        try WatchCoding.encoder.encode(self)
    }

    /// Decodes a snapshot, rejecting other format versions.
    public static func decode(_ data: Data) throws -> WidgetSnapshot {
        try WatchCoding.checkVersion(of: data, current: currentFormatVersion)
        return try WatchCoding.decoder.decode(WidgetSnapshot.self, from: data)
    }
}

extension WatchComplication {
    /// The day's figures, worded as on the watch face.
    init(_ snapshot: WidgetSnapshot, locale: Locale = .current) {
        self.init(
            eatenKilocalories: snapshot.eatenKilocalories,
            goalKilocalories: snapshot.goalKilocalories,
            remaining: snapshot.remainingKilocalories.map { .kilocalories($0) } ?? .noGoal,
            energyUnit: snapshot.energyUnit,
            locale: locale
        )
    }
}

extension WidgetSnapshot {
    /// Invented figures for the widget gallery and previews.
    public static func sample(now: Date, timeZone: TimeZone, energyUnit: EnergyUnit = .kilocalories) -> WidgetSnapshot {
        let nutrients = NutrientValues([.protein: 62, .totalCarbohydrate: 134, .totalFat: 41])
        return WidgetSnapshot(
            day: LoggedDay(date: now, timeZone: timeZone),
            eatenKilocalories: 1180,
            goalKilocalories: 2000,
            remaining: .compute(goal: 2000, eaten: 1180, active: nil),
            nutrition: DailyNutrition.total(of: [nutrients]),
            hasEntries: true,
            energyUnit: energyUnit,
            createdAt: now
        )
    }
}
