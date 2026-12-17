---
id: 7
group: "tests"
dependencies: [3, 4, 6]
status: "completed"
created: 2026-12-16
skills:
  - xcuitest
  - bash
complexity_score: 6
complexity_notes: "One test class plus small fixes to existing tests and a map entry; kept together because the map and durations entries name the new class and must land with it."
execution_profile: "standard-implementation"
---
# UndoTests, existing test fixes and the selection map

## Objective
Cover the banner, the food-in-use confirmation and the discard guard with gate and evidence UI tests, fix existing tests the new dialogs affect, and map the new class in CI's test selection.

## Skills Required
XCUITest; bash (the selection script).

## Acceptance Criteria
- [ ] New `HealthTrackerUITests/UndoTests.swift`, one launch per seed:
  - iOS gate: delete a meal (after its dialog) → banner "Deleted Breakfast" → Undo → meal back; delete a weight → Undo; delete an unused food (no dialog) → Undo; delete a used food → dialog names recipes and log; Cancel keeps it; "Delete Food" deletes; after a delete, favouriting another food hides the banner.
  - iOS gate: New Food with a typed name → swipe down (sheet stays) → Cancel → Keep Editing (text kept) → Cancel → Discard Changes (closed, no food saved); untouched New Food closes on Cancel; the same once in the recipe editor.
  - macOS gate: ⌫ on a used food → dialog → Delete Food → Edit > Undo Delete Food restores it; Escape in a dirty food form shows the discard dialog.
  - `testEvidenceUndoAndDiscard`: banner on Log, Foods, Weight; the food-in-use dialog; the discard dialog; light and dark via `setAppearance(_:in:)`; one AccessibilityXXXL launch (`-UIPreferredContentSizeCategoryName`).
- [ ] One assertion added to `ScanFlowTests` (Cancel on Add Food's scan review asks) and one to `RecipeImportTests` (Cancel after entering a link asks), in existing tests where their seeds are.
- [ ] Existing tests that delete a used food or Cancel an edited guarded form answer the dialog (for example `RecipeSharingTests.delete`); no rule is weakened to make them pass.
- [ ] `.github/scripts/ui-test-selection.sh`: `UndoTests` added to the lines for `HealthTracker/Log/`, `HealthTracker/Foods/`, `HealthTracker/Weight/`, `HealthTracker/Settings/`; file entries before `HealthTracker/Shared/ core` for the moved banner file, `UndoBanner.swift` and `UnsavedChanges.swift` naming `UndoTests` and the classes of the screens using them (for the banner file, also plan 70's Log and Add Food classes). `ui-test-durations.txt` lists `UndoTests` (about 120 s until measured).
- [ ] `.github/scripts/ui-test-selection.sh --check` is clean, and `ui-test-selection.sh ios` with the shared banner file's path includes `UndoTests`.
- [ ] Mac VM: `ios --changed` and `macos --changed` pass (75 = no VM: push, mark ready, rely on CI).

## Technical Requirements
- Follow README "UI test selection" and plan 65's gate time rules: several flows per test, no relaunch only for colour scheme.
- Use the existing seed (`HealthTracker/App/UITestSeed.swift`); add a used food only if none exists (prefer an existing one in a recipe and logged).

## Input Dependencies
Tasks 3, 4, 6.

## Output Artifacts
`UndoTests`, map and durations entries.

## Implementation Notes
<details>
Test philosophy (copied): write a few tests, mostly integration. Test critical user workflows and edge cases; don't test framework behaviour or trivial code; combine scenarios in one test.

- Helpers live in `HealthTrackerUITests/UITestSupport.swift` (`launchApp`, `chooseFromContextMenu`, `element`, `waitForCount`, `attachScreenshot`, `setAppearance`). Changing `UITestSupport.swift` selects every test, so avoid editing it unless needed.
- Don't duplicate plan 70's logged-food delete test. Banner identifiers: `undo-banner`, `undo-banner-undo`, `undo-banner-dismiss`. Dialog: `discard-changes`, `keep-editing`.
- Swipe-down on iOS: `app.navigationBars.firstMatch.swipeDown(velocity: .fast)` or drag from the sheet's grabber; assert the form is still there.
- The map's variable lines (`$log`, `$foods`, `$scan`, …) near line 229; the path table near 268.
- For PR evidence, add the `ui-evidence` label once code is final, re-run, remove it after.
</details>
