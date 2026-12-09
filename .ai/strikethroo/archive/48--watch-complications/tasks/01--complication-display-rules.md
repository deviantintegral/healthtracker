---
id: 1
group: "healthcore-rules"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Complication display and push rules in HealthCore

## Objective
Add `WatchComplication` to HealthCore's `Watch/` folder: it turns a `WatchSnapshot?` into everything the complications draw (gauge fraction, main figure, label, inline text, rectangular lines, accessibility label), and decides whether two snapshots differ in the complication's figures, for the iPhone's push decision. Tested on Linux.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [x] `Packages/HealthCore/Sources/HealthCore/Watch/WatchComplication.swift` exists, imports Foundation only, and is public.
- [x] With a goal: main figure is what's left (e.g. "820 kcal"), label "Left"; over the goal: label "Over" and the excess; inline "820 kcal left" / "120 kcal over"; rectangular shows "Left 820 kcal" plus eaten and goal; gauge fraction = eaten / goal clamped to 0...1.
- [x] Without a goal: eaten only (label "Eaten", inline "1,850 kcal eaten"), gauge fraction `nil`.
- [x] kJ snapshots format in kJ via `WatchGlanceText`.
- [x] No snapshot: every text is "—" and the gauge fraction is nil.
- [x] An old day's snapshot is shown as is (no staleness hiding).
- [x] A push decision (e.g. `WatchComplication.Figures(snapshot)`, Equatable over eaten, goal, remaining, day and energy unit; `needsPush(_:lastPushed:)`): changed figures push, unchanged don't, a nil "last pushed" pushes.
- [x] `cd Packages/HealthCore && swift test --filter WatchComplication` passes, and the full `swift test` passes with no warnings in the new files.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Reuse `WatchGlanceText.energy` and `WatchGlanceText.remaining` (in `Watch/WatchWeightPicker.swift`) and `WatchSnapshot.remaining`, `eatenKilocalories`, `goalKilocalories`, `day`, `energyUnit`.
- Take an optional `locale: Locale = .current` parameter like `WatchGlanceText`, so tests pass `Locale(identifier: "en_US")`.
- UI text follows `docs/ui-text.md` (read its glossary for "left"/"over"/"eaten" wording).

## Input Dependencies
None.

## Output Artifacts
`WatchComplication` API used by task 3 (widget views) and task 5 (iPhone push decision).

## Implementation Notes
<details>
Suggested shape:

```swift
public struct WatchComplication: Equatable, Sendable {
    public var label: String          // "Left", "Over", "Eaten", or "—"
    public var value: String          // "820 kcal" or "—"
    public var shortValue: String     // number only for the circular/corner centre, e.g. "820"
    public var inline: String         // "820 kcal left" / "—"
    public var detail: String?        // rectangular second line, e.g. "1,180 eaten · 2,000 goal"
    public var gaugeFraction: Double? // eaten/goal in 0...1, nil without a goal or snapshot
    public var isOver: Bool
    public var accessibilityLabel: String
    public init(snapshot: WatchSnapshot?, locale: Locale = .current)

    /// The figures a complication push depends on.
    public struct Figures: Equatable, Sendable { eaten, goal, remaining, day, energyUnit }
    public static func needsPush(_ new: WatchSnapshot, lastPushed: Figures?) -> Bool
}
```

For `shortValue`, format the number in the snapshot's unit without the unit symbol (use `EnergyUnit.value(fromKilocalories:)` and a whole-number format with the locale); check it rounds the same way as `SiriAnswers.energy` so the two agree.

Add tests in a new `Packages/HealthCore/Tests/HealthCoreTests/WatchComplicationTests.swift` using Swift Testing (`import Testing`, `@Test`, `#expect`). Look at `WatchMessageTests.swift` for how snapshots are built in tests.

Test philosophy: write a few tests, mostly integration. Test custom business logic, edge cases and error conditions in core functionality; don't test framework functionality, trivial getters or static configuration. Combine related scenarios (left / over / no goal / kJ / no snapshot / old day / push decision) into a small number of tests.
</details>
