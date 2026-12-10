---
id: 2
group: "healthcore-rules"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swift
  - swift-testing
complexity_score: 6
complexity_notes: "One HealthCore rule set with several edge cases (both g and ml, no-weight servings, Siri's fallback), plus HealthStore and HealthIntents test expectations that only run on a Mac VM. Kept together because the default rule and its callers must change in one step."
execution_profile: "standard-implementation"
---
# Add amount units, presets, g/ml conversion, same-amount and the new default in HealthCore

## Objective
Put every rule the amount screen needs into HealthCore, tested on Linux. Make `AmountPrefill.initialAmount` return the new "most likely" default, and make Siri's default, when no amount is said, use it.

## Skills Required
Swift and Swift Testing: HealthCore on Linux, HealthStore and HealthIntents tests on a Mac VM.

## Acceptance Criteria
- [ ] A new HealthCore type, `AmountRules` in `Sources/HealthCore/Nutrition/AmountRules.swift`, provides these for a `basis: LabelBasis` and `servings: [ServingSize]`:
  - `units`: an array of `AmountUnit` (`.grams`, `.milliliters` or `.serving(name)`). Include grams if `ServingScaler.canScale(.grams(1), …)`, and millilitres if `.milliliters(1)` scales. Then add every serving from `ServingScaler.allServings` that has neither grams nor millilitres (both nil or ≤ 0) and scales as `.servings(1, name)`.
  - `presets`: an array of `AmountPreset`, each with a `kind` (`.serving`, `.package` or `.other(name)`) and an `amount` (`EntryAmount`, `.grams` or `.milliliters`).
    - There is one preset per named size from `allServings` that has a positive weight (grams, if grams scale) or else a positive volume (millilitres, if millilitres scale).
    - The basis serving (`LabelBasis.serving`) is always kind `.serving`. Other sizes use their stored kind, and `nil` becomes `.other(name)`.
    - Order: the serving first, then the package, then the others in stored order. Drop a preset whose amount equals an earlier one.
  - `converted(_ amount: EntryAmount) -> EntryAmount` turns `.servings(n, name)` into `.grams(n × grams)` when that size has a positive weight and grams scale. Otherwise it gives `.milliliters(n × ml)` when the size has a volume and millilitres scale. Otherwise the amount is unchanged. `.grams` and `.milliliters` amounts are unchanged.
  - `isSameAmount(_ a: EntryAmount, _ b: EntryAmount) -> Bool` is true when the two amounts are equal after `converted`.
  - `defaultAmount(lastAmount: EntryAmount?) -> EntryAmount?` returns the first of these that applies:
    1. `converted(lastAmount)`, if it scales.
    2. The label serving, in grams (preferred) or millilitres, if it has a weight or volume that scales. The label serving is the basis serving, else the first size whose `kind` is `.serving`.
    3. `.grams(100)` if grams scale, else `.milliliters(100)` if millilitres scale.
    4. `.servings(1, …)` of the first no-weight serving.
    5. Otherwise `nil`.
- [ ] `AmountPrefill.initialAmount(lastAmount:basis:servingSizes:)` returns `defaultAmount`, so `Food.suggestedAmount`, the watch snapshot and Siri use it. Update its doc comment.
- [ ] When nothing is said, `SpokenFoodMatcher.amount` returns only `AmountPrefill.initialAmount(...)`. Remove its own `servings.first` fallback, which the new rule covers.
- [ ] HealthCore tests (`QuickLoggingTests`, `SpokenFoodMatcherTests` and a new `AmountRulesTests`) cover:
  - a per-serving label with a 30 g serving and a 500 g package: units are `[.grams]`, the presets are Serving · 30 g and Package · 500 g, and the default is 30 g;
  - a last amount of "2 × 1 cup (30 g)": the default is 60 g;
  - per 100 g with no sizes: 100 g. Per 100 ml: 100 ml;
  - a per-serving label whose "1 slice" serving has no weight: units are `[.serving("1 slice")]` and the default is 1 slice;
  - a serving with both g and ml: the units are g and ml, and the default is in grams;
  - a recipe without a cooked weight: the servings fallback;
  - duplicate presets dropped;
  - `isSameAmount(.servings(2, "1 cup (30 g)"), .grams(60))` is true.
- [ ] `cd Packages/HealthCore && swift test` passes.
- [ ] HealthStore and HealthIntents tests expect the new default: HealthStore's `QuickLoggingTests` (`suggestedAmount`) and `WatchLogging` tests, and HealthIntents' `SiriActions` test for no amount. `scripts/mac-vm/run.sh packages` passes. If it exits 75, say so and leave these unverified for CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- HealthCore only, with no Apple frameworks. Existing code: `Nutrition/Serving.swift` (`ServingScaler`), `QuickLogging/QuickLogging.swift` (`AmountPrefill`) and `Siri/SpokenFoodMatcher.swift` (about line 84, `amount(_:basis:servingSizes:lastAmount:)`).
- HealthStore: `Packages/HealthStore/Sources/HealthStore/QuickLogging.swift` (`suggestedAmount`), with tests in `Packages/HealthStore/Tests/HealthStoreTests/`. HealthIntents tests are in `Packages/HealthIntents/Tests/`.
- Grep for every caller of `AmountPrefill.initialAmount` and `suggestedAmount`. Check that the new non-nil default doesn't change a behaviour their tests or docs rely on. For example, check `WatchLogging.swift`'s filter that leaves never-logged foods off the watch. If it relies on `suggestedAmount == nil` for those foods, keep that behaviour by checking `lastLoggedAmount` there instead, and say so in your report.

## Input Dependencies
Task 1 (`ServingSize.kind`).

## Output Artifacts
`AmountRules` (units, presets, `converted`, `isSameAmount`, `defaultAmount`), used by the app's amount UI in task 3.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Make it a small value type or a caseless enum with static functions, in the same style as `ServingScaler`. Make `AmountUnit` and `AmountPreset` `Hashable` and `Sendable` so SwiftUI can use them as tags and IDs.
- Add `AmountUnit.amount(_ quantity: Double) -> EntryAmount` and `static func values(for: EntryAmount) -> (AmountUnit, Double)` here too, so the app's `AmountChoice` can be replaced.
- Watch: the README says "Foods you've never logged, or whose last amount no longer fits the label, aren't listed or found." Keep that true: the watch must still list only foods with a usable last amount. If `WatchLogging` uses `suggestedAmount` for this, make it also require `lastLoggedAmount != nil`. Its amount becomes the converted last amount.
- Test philosophy: write a few tests, mostly integration. Test custom logic, critical paths and edge cases. Don't test framework behaviour, trivial getters and setters, or static configuration. Combine related scenarios.
- Follow PRE_TASK_EXECUTION (RED → GREEN → REFACTOR).
- CLAUDE.md: CI fails on any build warning, so write warning-free code. Don't commit: the orchestrator commits each phase.
</details>
