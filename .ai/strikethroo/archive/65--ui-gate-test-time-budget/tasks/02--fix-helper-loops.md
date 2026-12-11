---
id: 2
group: "test-code"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Fix the helper loops

## Objective
Every "for … where not done" retry loop in `HealthTrackerUITests/` stops at the first try on which it is done, so it no longer re-evaluates its condition (element reads) for every remaining try.

## Skills Required
Swift XCUITest.

## Acceptance Criteria
- [ ] `grep -nE '^\s*for .* where ' HealthTrackerUITests/*.swift` prints nothing.
- [ ] Each rewritten loop keeps its try count, scroll/click step and any final settle wait; only the early exit changes.
- [ ] No other change to test logic; nothing under `HealthTracker/` or `Packages/` changes.
- [ ] Mac VM: `scripts/mac-vm/run.sh build` passes (exit 75 = no VM; report it and move on).

## Technical Requirements
In Swift, `for _ in 0..<n where !done() { step() }` evaluates `done()` on every one of the `n` iterations even after it turns true. Rewrite as:

```swift
for _ in 0..<n {
    if done() { break }
    step()
}
```

Loops at the time of planning (re-grep; line numbers drift): `UITestSupport.swift` (~148 `reveal`, ~195, ~328, ~399 `scroll(to:in:)`), `MealRecipeTests.swift` ~244, `BarcodeTests.swift` ~222, `RecipeImportTests.swift` ~80, `AmountTests.swift` ~196/220/223, `DeveloperSettingsUITests.swift` ~183, `ReminderTests.swift` ~146, `RecipeTests.swift` ~464/512/533, `WeightGoalTests.swift` ~429/513, `TrendsTests.swift` ~269. Two are collection filters, not retries (`LogDragTests.swift` ~175 `for candidate in [saved, empty] where candidate.exists`, `TrendsTests.swift` ~81 `for range in ranges where …`): rewrite them as `for x in xs { guard cond else { continue } … }` or `.filter`, behaviour unchanged, so the grep check stays simple.

## Input Dependencies
None.

## Output Artifacts
Edited test files. Task 8 measures the effect.

## Implementation Notes
<details>
- Read each loop with its surrounding helper before editing. Watch for `where !x.waitToExist(timeout: 2)` (UITestSupport ~328): there the condition itself waits, so the rewrite must call it once per try exactly as before, then break when true.
- Keep comments; adjust any comment that describes the loop's form.
- If a loop's body relied on the trailing extra reads as a pause, do NOT add `sleep`; the plan's rule is to add a wait on element state using existing helpers (`waitToExist`, `waitForCount`, etc.) only if a VM run shows a failure.
- PR #278 (open) edits a doc comment in `UITestSupport.swift` around `pressToolbarButton`; don't touch that comment.
- Do not commit; the coordinator commits. Do not edit `scripts/mac-vm/`.
- App/UI test code can't be built on Linux. Run `scripts/mac-vm/run.sh build` once; report its result (pass, fail with the error, or 75).
</details>
