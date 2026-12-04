import Foundation

/// The words Siri speaks (and shows) in answer to questions about the log,
/// built from plain values. Numbers are rounded the way the app shows them:
/// energy to whole kcal or kJ, weight to one decimal in kg or lb, other
/// nutrients to at most one decimal.
///
/// Day phrases are "today", "yesterday" or "on <date>" (see `dayPhrase`).
/// Answers about a day other than today are worded in the past tense.
public enum SiriAnswers {
    public enum WeightUnit: String, Sendable, CaseIterable {
        case kilograms
        case pounds
    }

    public struct Units: Hashable, Sendable {
        public var energy: EnergyUnit
        public var weight: WeightUnit
        public var locale: Locale

        public init(energy: EnergyUnit, weight: WeightUnit, locale: Locale) {
            self.energy = energy
            self.weight = weight
            self.locale = locale
        }
    }

    // MARK: Numbers

    /// An energy in the user's unit, for example "1,850 kcal".
    public static func energy(_ kilocalories: Double, units: Units) -> String {
        "\(number(units.energy.value(fromKilocalories: kilocalories), fractionLength: 0...0, units: units)) \(units.energy.rawValue)"
    }

    /// A weight in the user's unit, for example "82.4 kg" or "181.7 lb".
    public static func weight(_ kilograms: Double, units: Units) -> String {
        "\(number(weightValue(kilograms, units: units), fractionLength: 1...1, units: units)) \(weightSymbol(units))"
    }

    // MARK: Phrases

    /// "today", "yesterday" or "on <formattedDate>".
    public static func dayPhrase(_ day: LoggedDay, today: LoggedDay, formattedDate: String) -> String {
        if day == today { return "today" }
        if day == today.adding(days: -1) { return "yesterday" }
        return "on \(formattedDate)"
    }

    public static func rangePhrase(_ range: TrendRange) -> String {
        switch range {
        case .week: "the past week"
        case .month: "the past 30 days"
        case .sixMonths: "the past 6 months"
        case .year: "the past year"
        }
    }

    // MARK: Today

    /// Calories left or over the goal, with "no goal set" and "nothing
    /// logged" wordings.
    public static func caloriesLeft(dayPhrase: String, eatenKilocalories: Double, hasEntries: Bool, remaining: RemainingCalories, units: Units) -> String {
        let today = isToday(dayPhrase)
        let setGoal = "Set a calorie goal in Settings to see what's left."
        switch remaining {
        case .noGoal:
            guard hasEntries else { return "\(nothingLogged(dayPhrase)) \(setGoal)" }
            return "\(today ? "You've eaten" : "You ate") \(energy(eatenKilocalories, units: units)) \(dayPhrase). \(setGoal)"
        case .kilocalories(let left):
            let isOver = roundedDisplayEnergy(left, units: units) < 0
            let amount = energy(abs(left), units: units)
            if !hasEntries {
                let rest = isOver
                    ? "\(today ? "You're" : "You were") \(amount) over your goal."
                    : "\(today ? "You have" : "You had") \(amount) left."
                return "\(nothingLogged(dayPhrase)) \(rest)"
            }
            return isOver
                ? "\(today ? "You're" : "You were") \(amount) over your goal \(dayPhrase)."
                : "\(today ? "You have" : "You had") \(amount) left \(dayPhrase)."
        }
    }

    /// A nutrient's total for a day. `amount` is `nil` when none of the
    /// day's foods list the nutrient; `hasEntries` is false when nothing was
    /// logged at all. An incomplete total is a lower bound ("at least").
    public static func nutrientTotal(_ nutrient: Nutrient, amount: Double?, incomplete: Bool, hasEntries: Bool = true, dayPhrase: String, units: Units) -> String {
        guard hasEntries else { return nothingLogged(dayPhrase) }
        let name = spokenName(nutrient)
        guard let amount else {
            let foods = dayPhrase.hasPrefix("on ") ? "the foods \(dayPhrase)" : "\(dayPhrase)'s foods"
            return "None of \(foods) list \(name)."
        }
        let value = nutrient == .energy
            ? energy(amount, units: units)
            : "\(number(amount, fractionLength: 0...1, units: units)) \(nutrient.unit.rawValue)"
        let had = isToday(dayPhrase) ? "You've had" : "You had"
        guard incomplete else { return "\(had) \(value) of \(name) \(dayPhrase)." }
        return "\(had) at least \(value) of \(name) \(dayPhrase). Some foods don't list it."
    }

    /// One meal's entries, by name.
    public struct LoggedMeal: Hashable, Sendable {
        public var mealType: MealType
        public var items: [String]

        public init(mealType: MealType, items: [String]) {
            self.mealType = mealType
            self.items = items
        }
    }

    /// A day's entries grouped by meal, in `MealType.allCases` order, or
    /// only `meal`'s when given. Several meals of one type are combined.
    public static func dayLog(_ meals: [LoggedMeal], meal: MealType?, dayPhrase: String) -> String {
        let clauses: [String] = MealType.allCases.compactMap { type in
            guard meal == nil || meal == type else { return nil }
            let items = meals.filter { $0.mealType == type }.flatMap(\.items)
            guard !items.isEmpty else { return nil }
            return "\(list(items)) \(type == .snack ? "as a snack" : "for \(type.name.lowercased())")"
        }
        guard !clauses.isEmpty else {
            let what = switch meal {
            case nil: "anything"
            case .snack: "a snack"
            case let meal?: meal.name.lowercased()
            }
            return "You didn't log \(what) \(dayPhrase)."
        }
        let joined = clauses.count == 1
            ? clauses[0]
            : clauses.dropLast().joined(separator: ", ") + ", and " + clauses.last!
        return "\(capitalized(dayPhrase)) you had \(joined)."
    }

    // MARK: Weight

    /// The latest weight, for example "Your latest weight is 82.4 kg, from today."
    public static func latestWeight(kilograms: Double?, datePhrase: String, units: Units) -> String {
        guard let kilograms else { return "You haven't logged a weight yet." }
        return "Your latest weight is \(weight(kilograms, units: units)), from \(datePhrase)."
    }

    /// The weight trend's change over a range, "steady" when it rounds to
    /// zero in the user's unit.
    public static func weightChange(_ kilograms: Double?, range: TrendRange, units: Units) -> String {
        let over = rangePhrase(range)
        guard let kilograms else { return "There aren't enough weigh-ins in \(over) to show a trend." }
        let rounded = (weightValue(kilograms, units: units) * 10).rounded() / 10
        guard rounded != 0 else { return "Your weight trend is steady over \(over)." }
        return "Your weight trend is \(rounded < 0 ? "down" : "up") \(weight(abs(kilograms), units: units)) over \(over)."
    }

    // MARK: Trends

    /// Average calories a day over a range, with the days on budget when
    /// any day had a goal.
    public static func averageCalories(_ summary: CalorieSummary, range: TrendRange, units: Units) -> String {
        let over = rangePhrase(range)
        guard let average = summary.averageEatenKilocalories else {
            return "You haven't logged enough over \(over) to show an average."
        }
        let head = "Over \(over) you averaged \(energy(average, units: units)) a day"
        guard summary.daysWithBudget > 0 else { return head + "." }
        let days = summary.daysWithBudget == 1 ? "day" : "days"
        return head + ", and stayed within your budget on \(summary.daysOnBudget) of \(summary.daysWithBudget) \(days)."
    }

    // MARK: Helpers

    private static let poundsPerKilogram = 1 / 0.45359237

    private static func weightValue(_ kilograms: Double, units: Units) -> Double {
        switch units.weight {
        case .kilograms: kilograms
        case .pounds: kilograms * poundsPerKilogram
        }
    }

    private static func weightSymbol(_ units: Units) -> String {
        switch units.weight {
        case .kilograms: "kg"
        case .pounds: "lb"
        }
    }

    private static func roundedDisplayEnergy(_ kilocalories: Double, units: Units) -> Double {
        units.energy.value(fromKilocalories: kilocalories).rounded()
    }

    private static func number(_ value: Double, fractionLength: ClosedRange<Int>, units: Units) -> String {
        // Negative zero would format as "-0".
        let value = value == 0 ? 0 : value
        return value.formatted(.number.precision(.fractionLength(fractionLength)).locale(units.locale))
    }

    private static func isToday(_ dayPhrase: String) -> Bool {
        dayPhrase == "today"
    }

    private static func nothingLogged(_ dayPhrase: String) -> String {
        isToday(dayPhrase) ? "You haven't logged anything today." : "You didn't log anything \(dayPhrase)."
    }

    /// Lower-cased, except names that keep their capitals ("Vitamin C").
    private static func spokenName(_ nutrient: Nutrient) -> String {
        switch nutrient {
        case .vitaminA, .vitaminC, .vitaminD: nutrient.name
        default: nutrient.name.lowercased()
        }
    }

    /// "A", "A and B", "A, B and C".
    private static func list(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items.last!
    }

    private static func capitalized(_ phrase: String) -> String {
        phrase.prefix(1).uppercased() + phrase.dropFirst()
    }
}
