---
id: 2
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift
  - unit-testing
complexity_score: 5
---
# SpokenLogTarget and SiriAnswers in HealthCore

## Objective
Add the Foundation-only rules that pick the day, meal and timestamp for a spoken log, and that word Siri's answers to questions about today and trends, with Linux tests.

## Skills Required
Swift value types, date maths; Swift Testing.

## Acceptance Criteria
- [x] `SpokenLogTarget.make(meal:day:now:timeZone:existingMeals:)` returns the logged day, meal type (default `MealType.default(forHour:)`), timestamp and a `LogAgainTarget` (the latest existing meal of that type on that day, or a new meal).
- [x] Timestamps: today with no meal, or the meal the hour suggests, is `now`; another meal type uses that meal's usual time on that day, but never later than `now` on today; a past day with no meal uses the current time of day on that day.
- [x] `SiriAnswers` words: calories left or over, "no goal set" and "nothing logged" variants; a nutrient's total (marked "at least" when incomplete); a day's entries grouped by meal (optionally one meal); the latest weight; the weight trend's change over a range; and average calories over a range with days on budget. Numbers are rounded as the app shows them (energy 0 decimals in kcal or kJ, weight 1 decimal in kg or lb, nutrients 0–1 decimals).
- [x] `cd Packages/HealthCore && swift test` exits 0 with tests for midnight boundaries, a non-UTC time zone, joining an existing meal, a meal type later than now, and each answer variant including kJ and lb.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. Reuse `MealType`, `MealSlot`, `LogAgainTarget`, `LoggedDay`, `RemainingCalories`, `EnergyUnit`, `Nutrient`, `CalorieSummary`, `TrendRange`.

## Input Dependencies
None.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/Siri/SpokenLogTarget.swift`, `.../Siri/SiriAnswers.swift` and tests, used by HealthIntents' log and question intents.

## Implementation Notes
<details>

Public API (keep these names):

```swift
public struct SpokenLogTarget<MealID: Hashable & Sendable>: Hashable, Sendable {
    public let day: LoggedDay
    public let mealType: MealType
    public let timestamp: Date
    public let meal: LogAgainTarget<MealID>
    public static func make(meal: MealType?, day: LoggedDay?, now: Date, timeZone: TimeZone, existingMeals: [MealSlot<MealID>]) -> SpokenLogTarget
    /// Usual local time for a meal type: breakfast 08:00, lunch 12:30, dinner 18:30, snack 15:00.
    public static func usualTime(of mealType: MealType) -> (hour: Int, minute: Int)
}

public enum SiriAnswers {
    public enum WeightUnit: String, Sendable, CaseIterable { case kilograms, pounds }
    public struct Units: Hashable, Sendable {
        public var energy: EnergyUnit
        public var weight: WeightUnit
        public var locale: Locale
        public init(energy: EnergyUnit, weight: WeightUnit, locale: Locale)
    }
    public static func energy(_ kilocalories: Double, units: Units) -> String       // "1,850 kcal"
    public static func weight(_ kilograms: Double, units: Units) -> String          // "82.4 kg", "181.7 lb"
    public static func dayPhrase(_ day: LoggedDay, today: LoggedDay, formattedDate: String) -> String // "today", "yesterday", "on <formattedDate>"
    public static func caloriesLeft(dayPhrase: String, eatenKilocalories: Double, hasEntries: Bool, remaining: RemainingCalories, units: Units) -> String
    public static func nutrientTotal(_ nutrient: Nutrient, amount: Double?, incomplete: Bool, dayPhrase: String, units: Units) -> String
    public struct LoggedMeal: Hashable, Sendable { public var mealType: MealType; public var items: [String]; public init(mealType:items:) }
    public static func dayLog(_ meals: [LoggedMeal], meal: MealType?, dayPhrase: String) -> String
    public static func latestWeight(kilograms: Double?, datePhrase: String, units: Units) -> String
    public static func weightChange(_ kilograms: Double?, range: TrendRange, units: Units) -> String
    public static func averageCalories(_ summary: CalorieSummary, range: TrendRange, units: Units) -> String
    public static func rangePhrase(_ range: TrendRange) -> String // "the past week", "the past 30 days", "the past 6 months", "the past year"
}
```

Wording examples (English; one sentence or two, no trailing whitespace):
- Calories: "You have 1,250 kcal left today." / "You're 120 kcal over your goal today." / no goal: "You've eaten 1,480 kcal today. Set a calorie goal in Settings to see what's left." / nothing logged with a goal: "You haven't logged anything today. You have 2,000 kcal left."
- Nutrient: "You've had 54 g of protein today." / incomplete: "You've had at least 54 g of protein today. Some foods don't list it." / energy uses the energy unit / nil amount: "None of today's foods list fibre." (use `nutrient.name.lowercased()` except proper names such as "Vitamin C") / nothing logged: "You haven't logged anything today."
- Day log: "Yesterday you had Rolled oats, Greek yogurt and Banana for breakfast, and Whole wheat bread for lunch." With a meal filter and nothing in it: "You didn't log breakfast yesterday." Nothing at all: "You didn't log anything yesterday." (capitalise the day phrase at sentence start; meals in `MealType.allCases` order; join items with ", " and " and ").
- Weight: "Your latest weight is 82.4 kg, from today." / none: "You haven't logged a weight yet." Change: "Your weight trend is down 1.2 kg over the past week." / up / "steady" when |change| rounds to 0.0 / nil: "There aren't enough weigh-ins in the past week to show a trend."
- Average: "Over the past week you averaged 1,920 kcal a day, and stayed within your budget on 5 of 6 days." Without budget days, stop after the average. Nil average: "You haven't logged enough over the past week to show an average."
- Format numbers with `Double.formatted(.number.precision(.fractionLength(n)).locale(units.locale))` (grouping on); kJ via `EnergyUnit.value(fromKilocalories:)`; pounds = kg / 0.45359237. Check this formats "1,850" on Linux with `Locale(identifier: "en_CA")`; if FormatStyle isn't available on Linux, use `NumberFormatter` with the locale.
- Tests: test philosophy — "write a few tests, mostly integration". Test custom logic and edge cases; no tests for trivial getters or framework behaviour; combine related scenarios.
</details>
