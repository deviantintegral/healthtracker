---
id: 6
group: "today"
dependencies: [2]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 5
complexity_notes: "Blocked until plan 69 (Today shows today's log) has merged to main; starts by re-reading Today's summary as 69 left it."
execution_profile: "standard-implementation"
---
# Today: calorie bar and the full Goal, Food, Active Energy, Remaining sum

## Objective
Give Today's calories a picture and a visible sum (C4): a single-colour bar of eaten share under Calories Remaining, and a Calories section reading Goal, Food (−), Active Energy (+), Remaining/Over, applied to the calorie summary plan 69 lands.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [ ] Precondition: plan 69 is merged on `origin/main`; rebase onto it and re-read `HealthTracker/Today/` (figures and the split Calories section) before editing.
- [ ] A slim linear bar (`today-calorie-bar`) under the Calories Remaining / Calories Over figure in both figure layouts, filled to task 2's eaten share; hidden without a goal; one tint in every state (Calories Over stays neutral). The figure's accessibility value adds "882 of 2,616 kcal eaten"; the bar isn't a separate element.
- [ ] The Calories section rows, in order: Goal, Food (signed minus, e.g. "−882 kcal"), Active Energy (signed plus; omitted without activity data; `today-row-active-energy`), Remaining or Over (omitted without a goal; `today-row-remaining`). `today-row-goal` and `today-food` unchanged. Signed values use a signed variant of `EnergyUnit.format(kilocalories:)` added in `HealthTracker/Shared/Units.swift` (kJ users see kJ).
- [ ] Where rows are selectable (Mac, iPad inspector), the new rows tag the existing `.activeEnergy` and `.remaining` cases (or 69's equivalent) so the inspector explains them. The Trends inspector's day details show the same rows through the shared section with its own identifier prefix.
- [ ] `TodayTests`: a gate check that the bar exists with a goal and not without, and that the Active Energy and Remaining rows show the seeded values; evidence of Today under budget, over budget and with no goal (light, dark, larger text). `TodayInspectorTests`/`TrendsTests` assertions updated if they count Calories rows.
- [ ] `scripts/mac-vm/run.sh build` warning-free; `ios --changed` and `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Calorie maths only from HealthCore (`RemainingCalories`, task 2's share type) via `DaySummary`; no arithmetic in the view beyond reading them.
- Follow `docs/ui-text.md`: "Calories Remaining", "Calories Over", "Active Energy" (never "Calories Burned").

## Input Dependencies
Task 2 (calorie share). Plan 69 merged.

## Output Artifacts
Today's bar and sum, updated Today tests.

## Implementation Notes
<details>
<summary>Guidance</summary>

- The figures are built twice by `ViewThatFits`; put the bar inside the Calories Remaining figure view so both copies get it, and keep the screen tip on the outer figures only.
- Signed format: prefix "−" (U+2212) or "+" to the formatted absolute value through a localised format, not string concatenation of fragments; check kJ output.
- If plan 69 is not merged when the rest of plan 77 is ready, ship tasks 1–5 and 7 first and do this task as a follow-up PR under plan 77.
- Test philosophy: write a few tests, mostly integration. Test critical user workflows; don't test framework behaviour.
</details>
