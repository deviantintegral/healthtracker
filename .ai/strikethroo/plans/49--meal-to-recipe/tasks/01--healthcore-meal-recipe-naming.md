---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# HealthCore: default name and name-suggestion rules for a meal's recipe

## Objective
Add the Foundation-only rules for naming a recipe made from a meal: the default name (the meal's note, else "Type, date") and the on-device name suggestion's input, clean-up, length limit, replacement rule and timeout, tested on Linux.

## Skills Required
Swift (Foundation only), Swift Testing.

## Acceptance Criteria
- [x] `MealRecipeName.defaultName(note:mealType:date:timeZone:now:locale:)` returns the trimmed note when it isn't blank, else `"<MealType.name>, <day month>"` (e.g. "Lunch, 6 Dec" in en_GB, "Lunch, Dec 6" in en_US), adding the year when `date` is not in `now`'s year (in `timeZone`).
- [x] `RecipeNameSuggestion.input(_:)` keeps names in order, trims them, drops blanks and case-insensitive duplicates, caps at `maxFoods` (12).
- [x] `RecipeNameSuggestion.clean(_:)` takes the first non-empty line, trims whitespace, strips surrounding straight or curly quotes and a trailing full stop, and returns `nil` for an empty result or one longer than `maxLength` (60) characters.
- [x] `RecipeNameSuggestion.replacement(for:current:defaultName:)` returns the cleaned suggestion only while `current == defaultName`, otherwise `nil`.
- [x] `RecipeNameSuggestion.timeout` is a `Duration` constant (5 seconds).
- [x] `cd Packages/HealthCore && swift test --filter MealRecipeName` passes, and the full `swift test` passes with no warnings.

## Technical Requirements
New file `Packages/HealthCore/Sources/HealthCore/Recipes/MealRecipeName.swift` (both enums may live there), tests in `Packages/HealthCore/Tests/HealthCoreTests/MealRecipeNameTests.swift` (Swift Testing, `import Testing`, `@testable import HealthCore`). Foundation only; no Apple-only frameworks. Package builds use `-warnings-as-errors`.

## Input Dependencies
None. `MealType` (with `name`) is in `Daily/DailyCalculations.swift`.

## Output Artifacts
`MealRecipeName` and `RecipeNameSuggestion`, public, used by LabelScanning (task 2) and the app (task 4).

## Implementation Notes
<details>
<summary>Details</summary>

- Plan: `.ai/strikethroo/plans/49--meal-to-recipe/plan-49--meal-to-recipe.md`, sections "Default Name (HealthCore)" and "Name Suggestion Rules (HealthCore)". Read CLAUDE.md first.
- Date format: `date.formatted(Date.FormatStyle(locale: locale, timeZone: timeZone).day().month(.abbreviated))`, adding `.year()` when the calendar year (Gregorian, in `timeZone`) differs from `now`'s. Exact output varies by locale; tests should use fixed locales (`en_GB`, `en_US`) and a fixed UTC time zone and assert the strings the formatter gives on Linux (run once and check they're sensible: "6 Dec" / "Dec 6"). If Linux Foundation output differs slightly (e.g. "6 Dec."), assert with `contains` on day and month rather than hard-coding punctuation, but do test the year is added only for another year.
- The joined name is `"\(mealType.name), \(formattedDate)"`.
- Signature suggestion:
  ```swift
  public enum MealRecipeName {
      public static func defaultName(note: String?, mealType: MealType, date: Date, timeZone: TimeZone, now: Date = .now, locale: Locale = .current) -> String
  }
  public enum RecipeNameSuggestion {
      public static let maxFoods = 12
      public static let maxLength = 60
      public static let timeout: Duration = .seconds(5)
      public static func input(_ foodNames: [String]) -> [String]
      public static func clean(_ answer: String?) -> String?
      public static func replacement(for answer: String?, current: String, defaultName: String) -> String?
  }
  ```
- Doc comments: short, explain why (e.g. the suggestion never overwrites the user's typing).
- Test philosophy: write a few tests, mostly integration. Test the custom logic (note vs blank note, two locales, other year; dedupe and cap; clean-up cases including quotes, trailing period, multi-line, too long, empty; replacement only while untouched). Don't test framework behaviour or trivial constants.
- Run `cd Packages/HealthCore && swift test` and report the result.
</details>
