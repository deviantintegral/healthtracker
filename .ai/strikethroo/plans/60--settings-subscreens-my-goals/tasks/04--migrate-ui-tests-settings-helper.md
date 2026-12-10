---
id: 4
group: "ui-tests"
dependencies: [1, 2, 3]
status: "completed"
created: 2026-12-09
skills:
  - xcuitest
complexity_score: 5
execution_profile: "standard-implementation"
---
# Shared Settings helper and existing UI tests on the new panes

## Objective
Add one `UITestSupport` helper that opens Settings at a pane on iOS and macOS, and move every existing UI test that opens Settings onto it, so all gate tests pass with the new navigation.

## Skills Required
XCUITest on iOS, iPad and macOS.

## Acceptance Criteria
- [x] `UITestSupport.swift` has `openSettings(_ pane: String, in app:)`. On iOS it presses `open-settings`, then the `settings-pane-<pane>` row. On the Mac it presses ⌘, and clicks the tab by title. Matching `closeSettings(in:)`: Done on iOS (from any depth), ⌘W on the Mac.
- [x] The private `openSettings`/`showGeneralSettings`/`closeSettings` copies in `AboutVersionTests`, `WeightGoalTests`, `LoggingFlowTests`, `TodayTests` and `DeveloperSettingsUITests`, and the Settings navigation in `BackupUITests`, `BarcodeTests`, `HealthUITests`, `ReferenceFoodsTests` and `ReminderTests`, use the helper with the right pane. Tests that scroll `settings-form` still work, because each pane's Form keeps that identifier.
- [x] Expectations that named old titles change: tab "General" becomes "My Goals"/"About", "Data" becomes "Backup & Restore", the Food Data tab is gone (`ReferenceFoodsTests` reaches Food Data Sources through About), and Sync/iCloud expectations are removed or moved to About's `settings-icloud-off`.
- [ ] Verification: `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed` pass (exit 75 = no VM: push, mark ready, and rely on CI).

## Technical Requirements
Follow README "UI test selection": gate tests assert behaviour. Keep the 5-minute per-test allowance.

## Input Dependencies
Tasks 1–3: pane identifiers (`settings-pane-*`), titles, `settings-form` per pane, `settings-icloud-off`, the About Food Data Sources control, and the Set a Goal links.

## Output Artifacts
The shared helper (used by task 5) and the migrated tests.

## Implementation Notes
<details>
<summary>Details</summary>

Testing rules (from the generator): write a few tests, mostly integration. Test critical workflows and integration points; don't test framework behaviour, trivial getters or static configuration; combine related scenarios; no per-CRUD tests.

- Find every place that opens Settings: `grep -rn "open-settings\|typeKey(\",\"\|settings-form\|\"General\"\|\"Data\"\|Food Data" HealthTrackerUITests`.
- Mac tab buttons: `app.toolbars.buttons["My Goals"].firstMatch` (existing tests use `app.toolbars.buttons["General"]`). Pane titles are "My Goals", "Units", "Apple Health", "Backup & Restore", "About".
- The Mac Settings window no longer remembers its tab across launches (it starts on My Goals), but always click the tab anyway.
- On iOS the Done button is on the root; from a pushed pane, press Back first, or keep Done reachable. Check where task 1 put it, and make `closeSettings` handle both cases.
- Tests that open Settings from Today's Set a Goal (`TodayTests.testSetGoalFromTheGoalRow`) should now expect `goal-value` straight away, without choosing a pane.
- `WeightGoalTests.reveal` scrolls `settings-form`. It keeps working inside the My Goals pane.
- Don't add new behaviour tests here (that's task 5). Only migrate.
</details>
