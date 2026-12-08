---
id: 2
group: "scan-label-background"
dependencies: [1]
status: "completed"
created: 2026-12-08
skills:
  - xctest-ui-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Update Scan Label UI tests and add evidence tests

## Objective
Bring the XCUITests in line with Read Label queueing from Foods, add the plan's gate tests and evidence, and keep Add Food's read-now path covered.

## Skills Required
XCTest UI testing for iOS and macOS.

## Acceptance Criteria
- [ ] Every UI test that presses `capture-read` or `capture-use-sample` after Foods' `scan-label` (ScanFlowTests, DuplicateFoodTests' `scanSample` helper, and any others from `grep -rn 'capture-read\|capture-use-sample' HealthTrackerUITests`) now expects the sheet to close and a To Review row, opens the ready row (`pending-scan-Pineapple Passion Mango Cocktail`) as BarcodeTests does, and continues as before. Tests from Add Food (`entry-scan-label`) still expect the review right away.
- [ ] New test: search Foods for text that hides To Review, then Scan Label → Use Sample Photos; the search is cleared and the new scan's row exists and is hittable.
- [ ] New test: Read Label from Foods, then undo right away; the pending scan row disappears.
- [ ] New test: with `-stub-apple-intelligence-off YES`, Scan Label from Foods shows `capture-intelligence-notice`, Read Label queues, and the row reads "Fill in from the photos".
- [ ] Evidence tests named `testEvidence…` that switch appearance with `setAppearance(_:in:)`, light and dark: screenshots of To Review with the scan reading ("Reading the label…"), ready to review, and waiting with Apple Intelligence off; and a recording of Scan Label → Read Label → sheet closes → ready in To Review → Review Scan → Save if the suite has a recording mechanism (check `UITestSupport.swift` and other evidence tests), otherwise a screenshot of each step.
- [ ] The changed test classes pass on a Mac VM for macOS and iOS (`scripts/mac-vm/run.sh macos …` and `ios …` with `-only-testing:` for the changed classes), exit status 0. Exit status 75 (no VM) is reported, not treated as a failure.

## Technical Requirements
`HealthTrackerUITests/*.swift`, helpers in `UITestSupport.swift`, patterns in `BarcodeTests.swift` (`testUnknownBarcodeWaitsInToReviewUntilSaved`, `testAppleIntelligenceOffKeepsThePhotos`). Warning-free test code.

## Input Dependencies
Task 1's queue mode, the Foods reveal, and `capture-intelligence-notice`.

## Output Artifacts
Updated and new UI tests; evidence attachments for the PR.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic, critical user workflows, edge cases of core functionality and integration points. Do not test framework functionality, trivial CRUD, getters/setters or obvious behaviour. Combine related scenarios into one test; favour critical paths over per-method tests.

- Row identifiers are `pending-scan-<title>`. The title is "Scanned Label" while reading and the draft's name once read (`PendingScanStatus.title`). The stubbed runner may finish fast, so wait for the final name; to capture "Reading the label…", check whether a stub delay argument exists (grep `-stub-` in `HealthTracker/Scanning`), and add a small one only if needed.
- See how BarcodeTests opens a ready row, saves, then `waitUntilGone("pending-scans-header", in: app)`.
- For undo, follow how existing tests undo (grep `Undo` / `"z"` in HealthTrackerUITests).
- Read `docs/mac-vm.md` for the `scripts/mac-vm/run.sh` argument form, and README "UI test selection" for how evidence tests are selected.
</details>
