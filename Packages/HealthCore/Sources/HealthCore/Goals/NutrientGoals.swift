import Foundation

/// What a nutrient goal asks of a day's total.
public enum NutrientGoalKind: Sendable {
    /// An amount to reach.
    case target
    /// An amount to stay under.
    case limit
}

/// Which nutrients can have a goal. The kind follows from the nutrient, so
/// it is never stored or guessed from an amount.
public enum NutrientGoalRule {
    /// The nutrients My Goals offers, in the order it lists them.
    public static let nutrients: [Nutrient] = [.protein, .sodium]

    /// `nil` when the nutrient can't have a goal. Energy never does: it has
    /// the Daily Goal.
    public static func kind(for nutrient: Nutrient) -> NutrientGoalKind? {
        switch nutrient {
        case .protein: .target
        case .sodium: .limit
        default: nil
        }
    }

    /// A day's nutrient rows, in label order: those some food lists, plus
    /// those with a goal once anything is logged, so a limit doesn't vanish
    /// on the days it can't be checked.
    public static func shownNutrients(total: DailyNutritionTotal, goals: Set<Nutrient>, hasEntries: Bool) -> [Nutrient] {
        Nutrient.allCases.filter { total.totals[$0] != nil || (hasEntries && goals.contains($0)) }
    }
}

/// A nutrient goal as stored: it applies from its day until a later one.
public struct NutrientGoalRecord: Equatable, Sendable {
    /// The `Nutrient` raw value. One this version doesn't know is kept, and
    /// ignored by screens.
    public var nutrientRaw: String
    /// In the nutrient's unit. `nil` means no goal from this day.
    public var amount: Double?
    public var effectiveFrom: LoggedDay
    public var createdAt: Date
    public var updatedAt: Date

    public init(nutrientRaw: String, amount: Double?, effectiveFrom: LoggedDay, createdAt: Date, updatedAt: Date) {
        self.nutrientRaw = nutrientRaw
        self.amount = amount
        self.effectiveFrom = effectiveFrom
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var nutrient: Nutrient? { Nutrient(rawValue: nutrientRaw) }
}

public enum NutrientGoalSelector {
    /// The record in force for a nutrient on `day`: the latest effective day
    /// on or before it, then the latest written. It may be a cleared one.
    public static func winner(nutrientRaw: String, on day: LoggedDay, in records: [NutrientGoalRecord]) -> NutrientGoalRecord? {
        records
            .filter { $0.nutrientRaw == nutrientRaw && $0.effectiveFrom <= day }
            .max(by: precedes)
    }

    /// The goals in force on `day`. Past days keep the goal they had.
    public static func goals(on day: LoggedDay, in records: [NutrientGoalRecord]) -> [Nutrient: NutrientGoalRecord] {
        var goals: [Nutrient: NutrientGoalRecord] = [:]
        for nutrient in NutrientGoalRule.nutrients {
            let record = winner(nutrientRaw: nutrient.rawValue, on: day, in: records)
            if let record, record.amount != nil { goals[nutrient] = record }
        }
        return goals
    }

    /// What My Goals lists: newest day first, one record per nutrient and
    /// day. A clear is left out when there was no goal for it to clear.
    public static func history(of records: [NutrientGoalRecord]) -> [NutrientGoalRecord] {
        let rows = NutrientGoalRule.nutrients.flatMap { nutrient in
            let own = records.filter { $0.nutrientRaw == nutrient.rawValue }
            let daily = Dictionary(grouping: own, by: \.effectiveFrom)
                .compactMap { $0.value.max(by: precedes) }
                .sorted { $0.effectiveFrom < $1.effectiveFrom }
            return daily.indices
                .filter { daily[$0].amount != nil || ($0 > 0 && daily[$0 - 1].amount != nil) }
                .map { daily[$0] }
        }
        // `sorted` is stable, so a day's rows keep the nutrients' order.
        return rows.sorted { $0.effectiveFrom > $1.effectiveFrom }
    }

    /// A full order, so two devices holding the same records always agree.
    private static func precedes(_ lhs: NutrientGoalRecord, _ rhs: NutrientGoalRecord) -> Bool {
        // A clear sorts below any amount.
        (lhs.effectiveFrom, lhs.updatedAt, lhs.createdAt, lhs.amount ?? -.infinity)
            < (rhs.effectiveFrom, rhs.updatedAt, rhs.createdAt, rhs.amount ?? -.infinity)
    }
}

/// Where a day's total of a nutrient stands against its goal.
public struct NutrientGoalProgress: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        /// The amount still to reach a target.
        case underGoal(Double)
        case goalReached
        /// The amount left before a limit. Never for an incomplete total.
        case underLimit(Double)
        case atLimit
        /// The amount past a limit; `atLeast` when the total is incomplete.
        case overLimit(Double, atLeast: Bool)
        /// Incomplete, and neither past a limit nor at a target: the foods
        /// that don't list the nutrient could change the answer.
        case unsettled
        /// No food lists the nutrient.
        case notListed
    }

    public let nutrient: Nutrient
    public let kind: NutrientGoalKind
    public let goal: Double
    /// `nil` when no food lists the nutrient.
    public let total: Double?
    public let isIncomplete: Bool
    public let state: State
    /// The bar, 0…1 of the goal; `nil` when the nutrient isn't listed. A goal
    /// of zero or less is full once anything is eaten, as in `CalorieBudget`.
    public let share: Double?

    /// Whether the total says where the day stands.
    public var isSettled: Bool { state != .unsettled && state != .notListed }

    public init(nutrient: Nutrient, kind: NutrientGoalKind, goal: Double, total: Double?, isIncomplete: Bool) {
        self.nutrient = nutrient
        self.kind = kind
        self.goal = goal
        self.total = total
        self.isIncomplete = isIncomplete

        guard let total else {
            state = .notListed
            share = nil
            return
        }
        // Compared as shown, so "120 g of 120 g" is always reached.
        let shownTotal = Self.rounded(total)
        let shownGoal = Self.rounded(goal)
        share = shownGoal <= 0
            ? (shownTotal > 0 ? 1 : 0)
            : min(max(shownTotal / shownGoal, 0), 1)
        // From the shown amounts, so the row's three numbers add up.
        let difference = Self.rounded(abs(shownGoal - shownTotal))
        state = switch kind {
        case .target where shownTotal >= shownGoal: .goalReached
        case .limit where shownTotal > shownGoal: .overLimit(difference, atLeast: isIncomplete)
        case _ where isIncomplete: .unsettled
        case .target: .underGoal(difference)
        case .limit where shownTotal == shownGoal: .atLimit
        case .limit: .underLimit(difference)
        }
    }

    /// To one decimal, as `Nutrient.format` shows amounts.
    static func rounded(_ amount: Double) -> Double {
        (amount * 10).rounded() / 10
    }
}
