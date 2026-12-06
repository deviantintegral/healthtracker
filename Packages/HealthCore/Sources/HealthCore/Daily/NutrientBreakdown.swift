import Foundation

/// One logged entry as the Today inspector sees it: what was eaten, in which
/// meal, and the nutrients it contributes (already scaled to the amount).
public struct DayEntry: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let brand: String?
    public let mealType: MealType
    /// The timestamp of the meal the entry belongs to.
    public let mealTime: Date
    public let amount: EntryAmount
    public let nutrition: LoggedNutrition

    public init(
        id: UUID, name: String, brand: String?, mealType: MealType, mealTime: Date,
        amount: EntryAmount, nutrition: LoggedNutrition
    ) {
        self.id = id
        self.name = name
        self.brand = brand
        self.mealType = mealType
        self.mealTime = mealTime
        self.amount = amount
        self.nutrition = nutrition
    }
}

/// Where one nutrient's daily total came from: the entries that list it
/// (largest first), the same contributions grouped by meal, and the entries
/// that don't list it, which is why the total can be a lower bound.
///
/// Computed, never stored. The total and the incomplete flag follow
/// `DailyNutrition` exactly, so the inspector can't disagree with the summary.
public struct NutrientBreakdown: Equatable, Sendable {
    public struct Contribution: Equatable, Sendable {
        public let entry: DayEntry
        /// The entry's amount of the nutrient.
        public let amount: Double
        /// `amount / total`, or `nil` when the total is 0.
        public let share: Double?
        /// The entry lists the nutrient but knows it is a partial sum (a
        /// recipe portion whose ingredients didn't all state it).
        public let isIncomplete: Bool
    }

    /// The contributions of one meal: entries sharing a meal type and time.
    public struct MealGroup: Equatable, Sendable {
        public let mealType: MealType
        public let mealTime: Date
        /// Largest first, with the same tie rule as the breakdown.
        public let contributions: [Contribution]
        /// The group's sum of the nutrient.
        public let amount: Double
    }

    public let nutrient: Nutrient
    public let total: Double
    /// Entries that list the nutrient, largest amount first. Ties break by
    /// meal time, then name, then id, so the order is deterministic.
    public let contributions: [Contribution]
    /// The contributions grouped by meal, ordered by meal time, then meal type.
    public let meals: [MealGroup]
    /// Entries with no value for the nutrient, in meal-time order.
    public let notListed: [DayEntry]

    /// True when some entry lists the nutrient. When none does, there's no
    /// total to show, only the entries that don't list it.
    public var isListed: Bool { !contributions.isEmpty }

    /// True when the total is a lower bound: some entry lists the nutrient,
    /// and another doesn't or a contribution is itself incomplete. As in
    /// `DailyNutrition`, a nutrient no entry lists isn't a lower bound.
    public var isIncomplete: Bool {
        isListed && (!notListed.isEmpty || contributions.contains(where: \.isIncomplete))
    }

    /// The breakdown of `entries`, or of only those in meals of `mealType`
    /// when given (a Today meal-type row).
    public static func compute(_ nutrient: Nutrient, entries allEntries: [DayEntry], mealType: MealType? = nil) -> NutrientBreakdown {
        let entries = mealType.map { type in allEntries.filter { $0.mealType == type } } ?? allEntries
        let total = DailyNutrition.total(logged: entries.map(\.nutrition)).totals[nutrient] ?? 0

        func contribution(_ entry: DayEntry) -> Contribution? {
            guard let amount = entry.nutrition.nutrients[nutrient] else { return nil }
            return Contribution(
                entry: entry,
                amount: amount,
                share: total == 0 ? nil : amount / total,
                isIncomplete: entry.nutrition.incomplete.contains(nutrient))
        }

        let contributions = entries.compactMap(contribution).sorted(by: largestFirst)
        let notListed = entries
            .filter { $0.nutrition.nutrients[nutrient] == nil }
            .sorted { ($0.mealTime, $0.name, $0.id.uuidString) < ($1.mealTime, $1.name, $1.id.uuidString) }

        struct MealKey: Hashable {
            let mealType: MealType
            let mealTime: Date
        }
        let grouped = Dictionary(grouping: contributions) {
            MealKey(mealType: $0.entry.mealType, mealTime: $0.entry.mealTime)
        }
        let meals = grouped
            .map { key, members in
                MealGroup(
                    mealType: key.mealType, mealTime: key.mealTime, contributions: members,
                    amount: members.map(\.amount).reduce(0, +))
            }
            .sorted { lhs, rhs in
                if lhs.mealTime != rhs.mealTime { return lhs.mealTime < rhs.mealTime }
                return order(lhs.mealType) < order(rhs.mealType)
            }

        return NutrientBreakdown(
            nutrient: nutrient, total: total, contributions: contributions, meals: meals,
            notListed: notListed)
    }

    private static func order(_ mealType: MealType) -> Int {
        MealType.allCases.firstIndex(of: mealType) ?? MealType.allCases.count
    }

    private static func largestFirst(_ lhs: Contribution, _ rhs: Contribution) -> Bool {
        if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
        if lhs.entry.mealTime != rhs.entry.mealTime { return lhs.entry.mealTime < rhs.entry.mealTime }
        if lhs.entry.name != rhs.entry.name { return lhs.entry.name < rhs.entry.name }
        return lhs.entry.id.uuidString < rhs.entry.id.uuidString
    }
}
