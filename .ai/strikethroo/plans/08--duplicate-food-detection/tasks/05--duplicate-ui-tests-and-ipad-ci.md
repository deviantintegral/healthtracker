---
id: 5
group: "verification"
dependencies: [3, 4]
status: "completed"
created: 2026-12-04
skills:
  - xcuitest
  - github-actions
complexity_score: 5
---
# UI tests, screenshots in light and dark, and the iPad screenshot step

## Objective
Prove the duplicate review and merge flows on iOS Simulator and macOS with XCUITest, producing realistic light and dark screenshots, and run them on an iPad simulator in CI.

## Skills Required
xcuitest, github-actions.

## Acceptance Criteria
- [ ] A launch-time seed (`-seed-duplicate-foods YES`, honoured only with `-ui-testing`) inserts realistic Foods: "Cheerios" by General Mills per ⅔ cup (29 g), "Plain Greek Yogurt" and "Greek yogurt, plain 0%", each logged once today, plus a Food matching the stub scan.
- [ ] `-ui-appearance dark|light` forces the colour scheme for screenshots.
- [ ] `DuplicateFoodTests`: a stubbed scan shows the Possible Duplicate section with the seeded match first; Use Existing, Update Existing and Save as New are each exercised. A merge test merges the two yogurts, asserts one Food remains, the Log still shows both entries with unchanged calories, then undoes and asserts both Foods are back. On macOS it drives Edit > Merge Foods… and ⇧⌘M.
- [ ] Screenshots of the Possible Duplicate section, the Update Existing confirmation, the Foods list in Edit mode (iOS), the Merge Foods sheet and the Mac menu command, in light and dark.
- [ ] CI: an iPad screenshot step runs `DuplicateFoodTests` on the first available iPad simulator, only when the macOS job runs (app changes), and its attachments join `ui-media`. `actionlint .github/workflows/ci.yml` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XCTest UI testing, `HealthTrackerUITests/UITestSupport.swift` helpers, GitHub Actions.

## Input Dependencies
Tasks 3 and 4 (identifiers and flows).

## Output Artifacts
`HealthTrackerUITests/DuplicateFoodTests.swift`, `HealthTracker/App/UITestSeed.swift`, CI step; screenshots in `ui-media`.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration": test custom logic, critical transformations and edge cases; skip trivial getters and framework behaviour; combine related scenarios.

- Plan 06 (`feature/06--quick-logging`, in parallel) adds a `UITestSeed` with the same appearance key and an identical iPad CI step. Mirror its shape (same names, same step) so whichever merges second reconciles easily.
- The stub scan reads "Pineapple Passion Mango Cocktail" by Dole, per can (340 mL), 150 kcal. Seed a hand-typed "Dole Pineapple Passion Mango Cocktail" (no brand) with the same nutrients to match it.
- Dark screenshots: relaunch with `-ui-appearance dark` for a short screenshot pass rather than doubling every step.
- No video: XCTest has no screen recording for `xcodebuild test` (see `ScanFlowTests`); say so in the PR.
- App code can't be built in the Linux VM; only CI verifies it.
</details>
