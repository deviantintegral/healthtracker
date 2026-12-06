---
id: 6
group: "verification"
dependencies: [3, 5]
status: "completed"
created: 2026-12-06
skills:
  - xcuitest
complexity_score: 6
complexity_notes: "Quick Look is drawn by a system service; tests assert only that it opened and take screenshots."
execution_profile: "standard-implementation"
---
# UI tests and screenshots for the photo viewer

## Objective
iOS and macOS UI tests that open the preview from each entry point and attach screenshots for the PR, plus a unit test that a saved scan's stored JPEGs are 1024 px.

## Skills Required
XCUITest.

## Acceptance Criteria
- [ ] Save a food from the stub-camera scan flow (as `ScanFlowTests` does), open "Show Photos" from the Foods context menu, and capture the menu and the preview (numbered screenshots for a sequence), with a zoom (pinch on iOS, ⌘+ on macOS) if it works reliably.
- [ ] Seeded pending scans: open "Show Photos" on one and capture.
- [ ] Open a pending draft's Review, tap the panel photo, capture the preview.
- [ ] macOS: File > Quick Look Photo with a selection (assert enabled, capture the menu and panel) and disabled with no selection; Space on another selection opens it.
- [ ] One dark-mode screenshot of the open preview per platform in the existing dark-mode screenshot test, using `setAppearance(_:in:)`.
- [ ] Screenshot-only tests are named `testEvidence…`. Waits use `waitForExistence`/`waitForNonExistence`/`wait(for:toEqual:)` helpers; never `XCTNSPredicateExpectation`, `sleep`, `swipeUp/Down`.
- [ ] A test (HealthTrackerTests or HealthStore) checks a scan-saved food's thumbnail and panel are 1024 px on the longest side (e.g. `LabelImage.thumbnailJPEG` of a 3000 px image → 1024).
- [ ] Verification: `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerUITests/<Class>` and `ios -only-testing:…` pass (exit 75 → CI).

## Technical Requirements
Assert the preview opened (iOS: the QL navigation bar / a "Done" button; macOS: a new window/panel exists), and use `XCUIScreen.main.screenshot()` for full-screen captures. Close the preview before the next step.

## Input Dependencies
Tasks 3 and 5.

## Output Artifacts
UI tests, screenshots in CI `ui-media`.

## Implementation Notes
<details>
- Read `HealthTrackerUITests/UITestSupport.swift` for helpers (`scroll(to:in:)`, `waitUntilSettled`, `[showing:]`, screenshot attachment helpers) and an existing evidence test for the attachment naming used by `ui-media`.
- If a new class must run on iPad, add it to `.github/scripts/ui-test-selection.sh`.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases; do not test framework functionality, trivial getters/setters or obvious code. Combine related scenarios.
- Commit as `test(photos): …` with the brief's trailers.
</details>
