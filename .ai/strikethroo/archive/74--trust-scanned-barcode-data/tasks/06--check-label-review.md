---
id: 6
group: "review"
dependencies: [1]
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Check Label: clear outcomes, large-change flags, VoiceOver

## Objective
B8: Close stays in the toolbar; Apply Scanned Label and Keep Saved Values become full-width buttons at the bottom; differences over 20 % say "Check the photo"; each difference row reads as a sentence to VoiceOver. Apply stays all or nothing.

## Skills Required
SwiftUI and XCUITest.

## Acceptance Criteria
- [ ] Toolbar: Close and Show/Hide Photos only. A last section has **Apply Scanned Label** (`correction-apply`, default action, disabled unless `canApply`, still confirms) and **Keep Saved Values** (`correction-dismiss`, deletes the scan in an undoable edit).
- [ ] A difference with `isLargeChange` shows an orange triangle icon and "Check the photo" in secondary text; others don't. The footer says briefly that a large change is more often a misread.
- [ ] Each difference row has an accessibility label like "Energy: saved 600, scanned 781 kilocalories", built from the formatters as whole localised sentences (and one for a value the food didn't state).
- [ ] `BarcodeTests.testCorrectionAppliesAndUndoes` (and its helpers) assert the bottom buttons, the "Check the photo" flag on the seeded energy row and its accessibility label; evidence captures Check Label light and dark.
- [ ] `build`, `ios --changed`, `macos --changed` pass (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Scanning/PendingScansSection.swift` (`CorrectionReview`, lines ~244-416). Keep `.observes(confirmingApply)` (issue #34).

## Input Dependencies
Task 1 (`isLargeChange`).

## Output Artifacts
The updated Check Label sheet.

## Implementation Notes
<details>
- Don't give Keep Saved Values `role: .destructive` (it keeps the food's values); use a plain bordered full-width button, and `.borderedProminent` for Apply. `.frame(maxWidth: .infinity)` on the label.
- On the Mac keep `.keyboardShortcut(.defaultAction)` on Apply; check the sheet's min size still shows both buttons for the seeded scan.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality; do not test framework behaviour, trivial getters/setters or static configuration. Combine related scenarios into one test where it reads well.
</details>
