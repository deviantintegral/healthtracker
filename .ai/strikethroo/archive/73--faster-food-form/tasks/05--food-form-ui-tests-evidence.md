---
id: 5
group: "tests"
dependencies: [2, 3, 4]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
  - ci-config
complexity_score: 5
execution_profile: "standard-implementation"
---
# FoodFormTests gate tests and accessibility-size evidence

## Objective
Cover the new form behaviour with a `FoodFormTests` gate class, add one accessibility-size evidence test for the food form, scan review and Check Label (B22), map the class for CI test selection, and fix form truncation the evidence shows.

## Skills Required
XCUITest; CI test-selection config.

## Acceptance Criteria
- [ ] New `HealthTrackerUITests/FoodFormTests.swift` gate tests, few launches: (iOS) Next from Name walks Brand, Notes, Serving Name, Serving Weight, Serving Volume, Energy and on; More Nutrients closed for a new food and opens to show `food-vitaminC`; Energy caution shows when empty and goes when filled; in New Food, typing a seeded food's name shows `new-food-duplicate`, and Show Food closes the form and selects the food with no new food saved; Edit Food of that food shows no duplicate row. A screen recording or step screenshots of Next walking the form are attached.
- [ ] One `testEvidence…` at `UICTContentSizeCategoryAccessibilityL`, one launch per seed, `setAppearance(_:in:)` for dark: New Food empty, New Food with More Nutrients open, scan review with a flag, Check Label; on iPhone and Mac.
- [ ] Food form truncation shown by the evidence is fixed (e.g. stacking label over field at accessibility sizes). Check Label issues needing more than a layout fix are listed in the PR for plan 74 or 81.
- [ ] `FoodFormTests` added at the front of `foods` and `scan` in `.github/scripts/ui-test-selection.sh`; lines added to `.github/scripts/ui-test-durations.txt` and `.github/scripts/ui-test-budget.txt` from the first run; `.github/scripts/ui-test-selection.sh --check` and `.github/scripts/test-ui-test-selection.sh` pass.
- [ ] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass (exit 75 = no VM; rely on CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCUITest helpers in `HealthTrackerUITests/UITestSupport.swift` (`launchApp`, `element`, `press`, `attachScreenshot`, `setAppearance`). Seeds: an existing food seed (see `DuplicateFoodTests`), the stubbed scan (`ScanFlowTests`), the seeded To Review correction (`BarcodeTests`, `barcode-check-label`).

## Input Dependencies
Tasks 2, 3, 4.

## Output Artifacts
Gate and evidence tests; screenshots and a video for the PR.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test critical user workflows and integration points; don't test framework behaviour or trivial functionality; combine related scenarios into one test per launch rather than one test per check.

- Prefer one gate test per seed that checks several things in stages (plan 65 time budget; `ui-test-budget.sh` warns on extra launches).
- Wrap iOS-only keyboard checks in `#if os(iOS)`.
- Budget line format: `Class macos_seconds macos_launches iphone_seconds iphone_launches` (seconds = measured + 15%, rounded up to 5 s). Durations line: `Class gate_seconds evidence_seconds`.
- Evidence tests run on CI only for changed UI test classes; add the `ui-evidence` label once code is final for iPad shots, then remove it.
- Accessibility identifiers from tasks 2–4: `keyboard-next`, `keyboard-previous`, `keyboard-done`, `food-more-nutrients`, `food-energy-caution`, `new-food-duplicate`, `duplicate-show-<name>`.
</details>
