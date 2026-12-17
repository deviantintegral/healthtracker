---
id: 4
group: "tests"
dependencies: [2, 3]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
  - swift-testing
complexity_score: 6
complexity_notes: "Many UI tests assume plan 60's grams default."
execution_profile: "standard-implementation"
---
# HealthStore, HealthIntents and UI tests

## Objective
Update package expectations for the new default and rewrite `AmountTests` for the picker and stepper, fixing UI tests that relied on a grams default; add evidence screenshots.

## Skills Required
XCUITest, Swift Testing.

## Acceptance Criteria
- [ ] HealthStore `QuickLoggingTests`, watch snapshot tests and HealthIntents `SiriActions` tests expect 1 × serving where applicable; `scripts/mac-vm/run.sh packages` passes.
- [ ] `UITestSupport.swift` preset helper replaced by a stepper helper; `AmountTests` covers 1.5 servings by stepper, last unit reopening, switching to grams (45), reference milk in ml, and the inspector's undo; evidence test `testEvidenceAmountScreens` shows the named unit with stepper and milk in ml, light and dark.
- [ ] Other UI tests asserting plan-60 gram defaults are updated; `ios --changed` and `macos --changed` pass on a VM (or CI).

## Technical Requirements
`Packages/HealthStore/Tests`, `Packages/HealthIntents/Tests`, `HealthTrackerUITests/*`, `HealthTracker/UITestSeed.swift`.

## Input Dependencies
Tasks 2 and 3.

## Output Artifacts
Passing tests and screenshots.

## Implementation Notes
<details>
Write a few tests, mostly integration; no tests for framework behaviour. Use `scroll(to:in:)`, `waitUntilSettled`, `waitForExistence`; never swipe or `XCTNSPredicateExpectation`. Evidence tests switch appearance with `setAppearance(_:in:)`.
</details>
