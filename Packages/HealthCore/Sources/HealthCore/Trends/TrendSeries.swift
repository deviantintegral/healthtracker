import Foundation

/// What the trend series need to know about one day.
public struct TrendDayInput: Equatable, Sendable {
    public let day: LoggedDay
    /// The day's summed entries; `nil` when nothing was logged.
    public let nutrition: DailyNutritionTotal?
    /// The goal in effect that day, if any.
    public let goalKilocalories: Double?
    /// The day's Active Energy; `nil` when there's no activity data.
    public let activeKilocalories: Double?

    public init(day: LoggedDay, nutrition: DailyNutritionTotal?, goalKilocalories: Double?, activeKilocalories: Double?) {
        self.day = day
        self.nutrition = nutrition
        self.goalKilocalories = goalKilocalories
        self.activeKilocalories = activeKilocalories
    }

    public var isLogged: Bool { nutrition != nil }

    /// The day's energy; `nil` when nothing was logged or no entry listed
    /// energy, so an unknown day is never counted as 0 kcal.
    public var eatenKilocalories: Double? {
        nutrition?.totals[.energy]
    }

    /// The day's budget, as on Today: goal + Active Energy (0 when missing).
    /// `nil` without a goal.
    public var budgetKilocalories: Double? {
        goalKilocalories.map { $0 + (activeKilocalories ?? 0) }
    }

    /// Inputs for `days` from each day's entry nutrients, every goal record
    /// and each day's Active Energy.
    public static func make(
        days: [LoggedDay],
        entries: [LoggedDay: [NutrientValues]],
        goals: [GoalRecord],
        activity: [LoggedDay: Double]
    ) -> [TrendDayInput] {
        days.map { day in
            let dayEntries = entries[day] ?? []
            return TrendDayInput(
                day: day,
                nutrition: dayEntries.isEmpty ? nil : DailyNutrition.total(of: dayEntries),
                goalKilocalories: CalorieGoalSelector.goal(for: day, in: goals)?.kilocalories,
                activeKilocalories: activity[day]
            )
        }
    }
}

/// Today is still being logged: it is drawn, but a bucket spanning several
/// days, and every range summary, leave it out.
private func daysCounted(in bucket: TrendBucket, from index: [LoggedDay: TrendDayInput], today: LoggedDay) -> [TrendDayInput] {
    let days = bucket.days.compactMap { index[$0] }
    return bucket.isSingleDay ? days : days.filter { $0.day != today }
}

private func index(_ days: [TrendDayInput]) -> [LoggedDay: TrendDayInput] {
    Dictionary(days.map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })
}

// MARK: - Calories

/// Eaten energy against budget and goal for one bucket.
public struct CaloriePoint: Equatable, Sendable, Identifiable {
    public let bucket: TrendBucket
    /// Average over logged days; `nil` (a gap) when nothing was logged.
    public let eatenKilocalories: Double?
    /// Average over days with a goal; `nil` without one.
    public let budgetKilocalories: Double?
    public let goalKilocalories: Double?

    public var id: LoggedDay { bucket.id }
}

/// The two averages deliberately cover different days. Eaten averages only
/// days with known energy, because an unlogged day is a gap, not a fast. The
/// budget exists whether or not anything was logged, so it averages every
/// day with a goal. `daysOnBudget` compares the two on the same days.
public struct CalorieSummary: Equatable, Sendable {
    /// Average eaten per day with known energy.
    public let averageEatenKilocalories: Double?
    /// Average budget over days with a goal.
    public let averageBudgetKilocalories: Double?
    /// Days with known energy and a goal where eaten ≤ budget.
    public let daysOnBudget: Int
    /// Days with known energy and a goal.
    public let daysWithBudget: Int
}

public struct CalorieSeries: Equatable, Sendable {
    public let points: [CaloriePoint]
    public let summary: CalorieSummary

    /// Whether any bucket has a goal to compare against.
    public var hasGoal: Bool { points.contains { $0.goalKilocalories != nil } }

    public func point(containing day: LoggedDay) -> CaloriePoint? {
        points.first { $0.bucket.contains(day) }
    }

    public static func make(buckets: [TrendBucket], days: [TrendDayInput], today: LoggedDay) -> CalorieSeries {
        let byDay = index(days)
        let points = buckets.map { bucket in
            let counted = daysCounted(in: bucket, from: byDay, today: today)
            return CaloriePoint(
                bucket: bucket,
                eatenKilocalories: counted.compactMap(\.eatenKilocalories).mean,
                budgetKilocalories: counted.compactMap(\.budgetKilocalories).mean,
                goalKilocalories: counted.compactMap(\.goalKilocalories).mean
            )
        }
        let complete = buckets.flatMap(\.days).compactMap { byDay[$0] }.filter { $0.day != today }
        let judged = complete.filter { $0.eatenKilocalories != nil && $0.budgetKilocalories != nil }
        let summary = CalorieSummary(
            averageEatenKilocalories: complete.compactMap(\.eatenKilocalories).mean,
            averageBudgetKilocalories: complete.compactMap(\.budgetKilocalories).mean,
            daysOnBudget: judged.filter { $0.eatenKilocalories! <= $0.budgetKilocalories! }.count,
            daysWithBudget: judged.count
        )
        return CalorieSeries(points: points, summary: summary)
    }
}

// MARK: - Macros

/// The three energy-providing macronutrients the Trends chart shows.
public enum Macro: String, CaseIterable, Sendable, Identifiable {
    case protein
    case carbohydrate
    case fat

    public var id: Self { self }

    public var nutrient: Nutrient {
        switch self {
        case .protein: .protein
        case .carbohydrate: .totalCarbohydrate
        case .fat: .totalFat
        }
    }

    /// Atwater factors: 4 kcal/g for protein and carbohydrate, 9 for fat.
    public var kilocaloriesPerGram: Double {
        switch self {
        case .protein, .carbohydrate: 4
        case .fat: 9
        }
    }
}

/// Macro grams for one bucket.
public struct MacroPoint: Equatable, Sendable, Identifiable {
    public let bucket: TrendBucket
    /// Average grams over logged days; empty when nothing was logged.
    public let grams: [Macro: Double]
    /// Macros some included entry didn't list, so the value is a lower bound.
    public let incomplete: Set<Macro>

    public var id: LoggedDay { bucket.id }
    public var isLogged: Bool { !grams.isEmpty }
}

public struct MacroSeries: Equatable, Sendable {
    public let points: [MacroPoint]
    /// Each macro's share of the three macros' combined energy over the
    /// range (today left out). Shares add up to 1; empty without data.
    public let shares: [Macro: Double]

    public func point(containing day: LoggedDay) -> MacroPoint? {
        points.first { $0.bucket.contains(day) }
    }

    public static func make(buckets: [TrendBucket], days: [TrendDayInput], today: LoggedDay) -> MacroSeries {
        let byDay = index(days)
        let points = buckets.map { bucket in
            let logged = daysCounted(in: bucket, from: byDay, today: today).compactMap(\.nutrition)
            guard !logged.isEmpty else {
                return MacroPoint(bucket: bucket, grams: [:], incomplete: [])
            }
            var grams: [Macro: Double] = [:]
            var incomplete: Set<Macro> = []
            for macro in Macro.allCases {
                grams[macro] = logged.map { $0.totals[macro.nutrient] ?? 0 }.mean
                if logged.contains(where: { $0.totals[macro.nutrient] == nil || $0.incomplete.contains(macro.nutrient) }) {
                    incomplete.insert(macro)
                }
            }
            return MacroPoint(bucket: bucket, grams: grams, incomplete: incomplete)
        }

        let complete = buckets.flatMap(\.days).filter { $0 != today }.compactMap { byDay[$0]?.nutrition }
        var energy: [Macro: Double] = [:]
        for macro in Macro.allCases {
            energy[macro] = complete.reduce(0) { $0 + ($1.totals[macro.nutrient] ?? 0) } * macro.kilocaloriesPerGram
        }
        let total = energy.values.reduce(0, +)
        let shares = total > 0 ? energy.mapValues { $0 / total } : [:]
        return MacroSeries(points: points, shares: shares)
    }
}
