---
id: 18
group: "verification"
dependencies: [17]
status: "completed"
created: 2026-12-24
skills:
  - xcuitest
  - ci-configuration
complexity_score: 5
execution_profile: "standard-implementation"
---
# UI tests, evidence and test selection

## Objective
Add the gate UI test for the whole flow and the evidence tests that capture every new screen, and wire the new folder into CI's test selection.

## Skills Required
XCUITest on iOS and macOS following this project's gate/evidence conventions, and the CI test-selection scripts.

## Acceptance Criteria
- [x] `HealthTrackerUITests/RestaurantMenuTests.swift` has one gate flow, launched once in stub mode, with its stages labelled by `XCTContext.runActivity`: import the stub PDF link and Save Restaurant; import the stub page link, see the name match and Add to Menu; find a food under Restaurant Foods in Add Food, confirm it, log it and see it in the meal; choose it again and go straight to the amount form; Undo the log; open Restaurants from Foods, open the restaurant, delete it and undo the delete.
- [x] A second gate check in the same class (sharing the launch where the codebase's helpers allow) covers the failure state for a `no-menu` link and changing a column's role in the preview, asserting a food's value changes.
- [x] A launch seed (`-seed-restaurant-menu YES`, in `HealthTracker/App/UITestSeed*.swift`) saves the sample Juniper Lane Grill menu so evidence tests don't have to import first.
- [x] Evidence tests named `testEvidence…` capture, switching the colour scheme in place with `setAppearance(_:in:)` and with a larger-text variant on iPhone: the import sheet empty, failed and in preview (all recognised; a guessed column; a flagged food; a matching restaurant name); the Restaurants list and a restaurant's menu; the first-use confirmation (new and changed); Add Food and Foods search showing My Foods, Restaurant Foods and Reference Foods; the Foods add menu; and on the Mac the File menu with Import Restaurant Menu….
- [x] The flow is also captured as numbered screenshots (import, preview, Save Restaurant, search, confirm, amount, logged, Undo) for the PR's recording.
- [x] `.github/scripts/ui-test-selection.sh` maps `HealthTracker/RestaurantImport/` and the new Foods files to `RestaurantMenuTests`; the class has lines in `.github/scripts/ui-test-budget.txt` and the durations table; `scripts/check-ui-test-map.sh` passes.
- [x] Verification: `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed` pass, and `run.sh ios --evidence` (or the documented way to run one class's evidence tests) produces the screenshots (exit 75: say so and let CI run them). Each test stays inside the 5-minute allowance and the gate flow's parts within 180 s of iPhone time.
- [x] `unit_seconds` in `.github/scripts/ui-test-selection.sh` is raised to match the unit tests' measured time on the iPhone simulator now that the page loader's tests are in it (about 35 s when measured in phase 5; measure again), and `scripts/check-ui-test-map.sh` passes. The map entry `HealthTracker/RestaurantImport/ smoke` added in phase 4 is replaced with the classes that cover it.
- [x] Found in phase 8 and to be settled here first: on macOS, launching with `-stub-label-scanner YES -open-menu sample -ui-test-backups YES` never shows the import sheet (it does on iPhone). Find the cause. If the Mac's opened-PDF routing is at fault (`OpenedFile.nutritionPDF` → `RootView.route` → `openedMenu` → `FoodsView`), fix it, since a PDF opened from Finder would fail the same way; if only the launch argument's timing is at fault, fix that. Either way a gate check on the Mac opens the sample PDF through this route and sees the preview, and the report says which it was.
- [x] The gate flow also covers the Restaurants list built in phase 8 (reached by the Foods row; on the Mac also View > Show Restaurants ⌃⌘R): open the restaurant, add a food from its menu to My Foods, rename the restaurant and undo it, delete it with Delete Restaurant…, see the undo banner on iPhone (Edit > Undo on the Mac) bring it back with its foods. Screens are pushed onto Foods' navigation stack, not sheets.
- [x] Identifiers to use are listed in each earlier task's files (`restaurant-import-…`, `restaurant-preview…`, `restaurant-confirm…`, `entry-restaurant-<restaurant>-<item key>`, `restaurant-row-<restaurant>-<item key>`, `foods-restaurants`, `saved-restaurant-<name>`, `saved-menu-…`, `restaurant-actions`, `restaurant-rename…`, `restaurant-delete…`, `import-restaurant-menu`); read them from the code rather than guessing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Read README "UI test selection" and "UI test time budget", CLAUDE.md's UI test rules, `HealthTrackerUITests/UITestSupport.swift`, and `RecipeImportTests.swift` (the closest precedent: stub mode, pasted link, review, save).
- A gate test asserts behaviour; a test that only takes screenshots is an evidence test. Never relaunch only to change the colour scheme. Helper loops stop when done.
- XCUITest can't drive a system file picker or the share sheet reliably: the PDF path is tested through the stub `.pdf` link and, if task 14 added one, its opened-file launch argument.
- App and UI code can't be built on Linux; use the Mac VMs.

## Input Dependencies
Tasks 12 to 17: every screen, their accessibility identifiers (in those tasks' reports and in the code), the stub links and samples.

## Output Artifacts
`RestaurantMenuTests`, the seed, the map and budget entries; screenshots in the `ui-media` artifact for the PR.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Stub links: any https link renders the sample menu; one ending in `.pdf` goes through the PDF path; one containing `single` is the single-food page; one containing `no-menu` has no nutrition.
- The sample's "Roughage (g)" column is the guessed column; its flagged food is the one whose calories don't match.
- For the "changed" confirmation evidence: seed the menu, copy a food, then import the sample again with Replace Menu after changing a column role so that food's values differ, or add a second seed variant if that is simpler and cheaper in launches.
- Use realistic data only (the sample restaurant); no "Test 1".
- Add Food and Foods are changed screens whose own test classes may not change: note in your report that the PR needs the `ui-evidence` label once the code is final if their evidence didn't run.
- If a test is flaky on the VM, find the cause; don't add sleeps or retries.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
