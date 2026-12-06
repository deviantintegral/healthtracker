---
id: 23
summary: "Make picking a food the Add Food dialog's main job: Scan Label stops being the default button and moves to where a search comes up empty"
created: 2026-12-04
---

# Plan: Add Food Dialog Actions

## Original Work Order

> **Issue #86: Add food dialog has an interesting idea of a primary action**
>
> <img width="1223" height="1301" alt="image" src="https://github.com/user-attachments/assets/64535645-2f4f-4fab-9801-353be72eac9d" />
>
> In what world is "scan label" the primary action, when the rest of the dialog is a search and a table view. We need to rethink this.

The screenshot (downloaded and viewed while writing this plan) is the macOS Add Food sheet in dark mode: a "Search Foods" field at the top right, the "Add Food" title, Favourites, Recent and All Foods sections (one food each, "Apple, Gala, raw, with skin", each with a star), and a bottom bar with a grey **Cancel** button and a blue, default-styled **Scan Label** button.

## Plan Clarifications

The user was not available. These were resolved autonomously, as the batch brief allows. Rows marked **Open — needs user** are product or UX decisions the plan follows with a recommended default. The approval gate was skipped. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| Why is Scan Label drawn as the dialog's default button? | Auto-resolved from `HealthTracker/Log/EntryForm.swift`: the toolbar puts `Button("Scan Label", systemImage: "text.viewfinder")` in `ToolbarItem(placement: .primaryAction)` next to Cancel in `.cancellationAction`. In a macOS sheet, SwiftUI draws those as the sheet's bottom bar, with the primary action as the prominent default button. On iOS the same item is a trailing navigation bar icon. |
| What is the dialog's main action? | Auto-resolved from `EntryForm`: choosing a food. Tapping a row (`chosenFood` / `chosenReference`) pushes `AmountForm`, whose Save (`.confirmationAction`, `entry-save`) is the real commit. The list step has no commit of its own, so it should have no default button. |
| Where does Scan Label go? | **User** (2026-12-04): chose the recommended default: two places. (1) It stays in the toolbar as an ordinary, non-prominent button: on macOS it is no longer the default button, and on iOS it stays a trailing icon. (2) It is offered as an action where the list has nothing to pick: the "No Foods" state and the no-results state of a search. That is the moment a scan is the natural next step. |
| Should Add Food also offer New Food (typing a label by hand)? | **User** (2026-12-04): chose the recommended default: no. The issue asks only about the primary action. New Food stays in Foods, as today. The empty state's text points there, as it does now. |
| Should Return in the search field pick the first result? | Assumption: no. That would be a new keyboard feature the issue didn't ask for. The plan only makes sure Return no longer starts a scan. |
| Does Return in the search field start a scan today? (refinement) | Assumption: likely, because macOS sends Return to a sheet's default button. It can't be checked in the Linux VM. The plan adds a macOS UI test that presses Return in the search field and checks the scan sheet stays closed, so the result is verified either way. |
| Does the Foods screen's Scan Label need the same change? | Auto-resolved: no. In `FoodsView` it's one of several `.primaryAction` buttons in the main window's toolbar, not a sheet, so it isn't drawn as a default button. |
| Is backwards compatibility needed? | Auto-resolved: nothing is stored. No SwiftData model, backup format, Health sync or HealthCore change. The existing accessibility identifier `entry-scan-label` is kept so `ScanFlowTests` and `DuplicateFoodTests` keep working. |
| Does any HealthCore logic change? | Auto-resolved: no. This is placement and presentation in one SwiftUI view. There is no rule to test on Linux. |
| How is the new layout checked, given the VM can't build the app? | Auto-resolved from CLAUDE.md and the existing UI tests: XCUITest screenshots on iOS and macOS in CI, plus a UI test for each new path. An early look on the `utm-mac-1` Mac VM is optional while CI queues. |

## Executive Summary

The Add Food sheet (`EntryForm`) exists to find a food and pick it. Most of the sheet is a search field and a list. On the Mac, though, the only prominent button is a blue **Scan Label** in the bottom bar. It looks like the thing you're expected to do, and as the sheet's default button it's also what Return triggers. On iOS the same button is a plain icon in the navigation bar, so the problem shows mostly on macOS.

This plan takes Scan Label out of the primary slot. The list step gets no default button, because picking a row is the action, and the Save in the amount step is the commit. Scan Label stays available as an ordinary toolbar button. It is also offered where it helps most: when the user has no foods yet, and when a search finds nothing in their foods or the reference foods. In those states the sheet has a clear next step instead of a dead end.

The change is limited to `EntryForm`'s toolbar and empty-state overlays. Nothing is stored differently, and HealthCore doesn't change. UI tests cover the new paths, and screenshots on iOS and macOS show the result.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| On macOS, Scan Label is the sheet's blue default button beside Cancel. | Scan Label is an ordinary, non-prominent button. The list step has no default button. | The sheet's main job is search and pick, not scan (issue #86). |
| On macOS, Return can start a scan (the default button). | Return in the search field never starts a scan. | Typing a search and pressing Return shouldn't open the camera or file picker. |
| A search with no matches shows the system "No Results" view with no next step. | The no-results view also offers Scan Label. | A failed search is when a scan is the natural next step. Demo Readiness asks every empty state to have a next step. |
| With no foods at all, "No Foods" says to add foods in the Foods section or search, with no button. | "No Foods" also offers Scan Label. | Same reason. A new user can add their first food without leaving the sheet. |
| On iOS, Scan Label is a trailing navigation bar icon. | Unchanged, unless iOS 27 draws `.primaryAction` prominently, in which case it gets the same fix as macOS. | It's already secondary on iOS. Only change what's wrong. |

### Background

- `EntryForm` (`HealthTracker/Log/EntryForm.swift`) is shown by `LogView` through `LogSheet.addEntry(Meal)` and `LogSheet.addToEmptyMeal(EmptyMeal)`. It lists Favourites, Recent and All Foods, or search results from the user's foods plus `ReferenceFoodsSection`. Picking a row pushes `AmountForm`.
- The scan runs in `CaptureSheet(undoManager:onChoose:)`, presented from `EntryForm` with `.sheet(isPresented: $scanning)` and `.observes(scanning)` (the macOS re-render workaround from issue #34, in `View+Observes.swift`). Its `onChoose` sets `chosenFood`, so a scanned (or Use Existing) food goes straight to its amount. The new entry points reuse this exactly.
- The no-results check is already careful: it waits for `referenceResults.isCurrent(for: searchText)` before saying nothing matched. The new action must follow the same condition so it doesn't flash during a search.
- `RecipeEditor`'s Add Ingredient picker already uses this pattern: a `ContentUnavailableView` with an `actions:` button (`New Food`, `ingredient-new-food`). The new empty states follow it.
- UI tests reach the scan from Add Food with `press("entry-scan-label", …)` in `ScanFlowTests.testCameraCapturesBothPhotosWithoutClosingSheets` (iOS) and `DuplicateFoodTests.testUseExistingFromAddFoodGoesToTheAmount`. `UITestSupport` has a `pressToolbarButton` helper for buttons that can overflow into a More menu on iPad.
- Plan 05 (label scanning) put Scan Label "in Foods and in the Log's food picker". It didn't discuss its prominence.

## Architectural Approach

```mermaid
flowchart TD
    A[Add Food sheet] --> S{Search text?}
    S -- no --> L[Favourites / Recent / All Foods]
    S -- yes --> R[My foods + reference foods]
    L -- no foods --> E1[No Foods + Scan Label action]
    R -- nothing matched, reference search current --> E2[No Results + Scan Label action]
    L --> P[Pick a row]
    R --> P
    P --> AF[AmountForm, Save is the commit]
    T[Toolbar: Cancel, Scan Label - not default] --> C[CaptureSheet]
    E1 --> C
    E2 --> C
    C -- onChoose --> AF
```

### Toolbar without a default button

**Objective**: The list step has no prominent or default button. Scan Label stays reachable but doesn't look like the main action.

- Move Scan Label out of `.primaryAction` into a placement that macOS doesn't draw as the default button. Cancel stays in `.cancellationAction`, so Escape still closes the sheet. The implementer picks the placement that gives this result on macOS 27 and checks it with the screenshot. If a placement alone doesn't remove the prominence, a macOS-only button style may be used. The target is "an ordinary bordered button", not a specific API.
- Return in the search field must not start a scan.
- Keep the label "Scan Label", the `text.viewfinder` icon and the `entry-scan-label` identifier.
- On iOS and iPad, keep the trailing icon unless the iOS screenshot shows it drawn prominently.

### Scan Label in the empty states

**Objective**: When there's nothing to pick, the sheet offers the next step.

- "No Foods" (no foods and no search) gets a Scan Label action. Its description keeps saying the user can search for common foods, and that foods can also be added in Foods.
- No results (search text, none of the user's foods match, no reference foods, and the reference search is current) replaces `ContentUnavailableView.search(text:)` with an equivalent view that keeps the system's "No Results for …" wording and adds a Scan Label action.
- Both actions set the same `scanning` state as the toolbar button, so `CaptureSheet` and its `onChoose` → amount flow are reused unchanged. They get their own identifiers (for example `entry-empty-scan-label` and `entry-no-results-scan-label`) so tests can tell them apart.
- Wording is kept short and follows the existing text. Plan 24 (UI text review) may adjust it later.

### Tests and evidence

**Objective**: Prove the new layout and paths on both platforms.

- A UI test on iOS and macOS opens Add Food with realistic seeded foods (`-seed-quick-logging YES`) and attaches a screenshot of the sheet.
- A UI test searches for something with no match (in either the user's foods or the reference foods), checks the no-results Scan Label is there, presses it, and checks the capture sheet opens. With the stubbed scanner (`-stub-label-scanner YES`) it continues to the amount and saves, so the entry appears in the meal.
- A UI test on macOS types a search and presses Return, then checks that the capture sheet did not open.
- The existing `entry-scan-label` tests keep passing.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **macOS toolbar placement in sheets is opaque**: which placements SwiftUI draws as the default button in a sheet's bottom bar isn't documented and has changed between releases.
    - **Mitigation**: Judge by the macOS screenshot from CI (or `utm-mac-1` early), not by the API name. The Return-key UI test catches a placement that's still the default button.
- **The macOS sheet re-render bug (issue #34)**: a new button that sets presentation state might not present the sheet on macOS.
    - **Mitigation**: All three buttons set the same `scanning` value that `.observes(scanning)` already watches. The new UI test presses the no-results button on macOS.
- **The no-results action flashes while the reference search runs**.
    - **Mitigation**: Use the existing `referenceResults.isCurrent(for:)` condition unchanged.
</details>

<details>
<summary>Implementation Risks</summary>

- **iPad toolbar overflow**: a changed placement may push Scan Label into the More menu on iPad.
    - **Mitigation**: Tests that press `entry-scan-label` use `pressToolbarButton`, which already looks in More.
- **Overlap with other plans editing `EntryForm`**: plan 12 (PR #67) and plan 22 present Add Food from new places, and plan 24 rewrites UI text.
    - **Mitigation**: This plan only touches `EntryForm`'s toolbar and overlay. Whichever lands second rebases. See Notes.
</details>

## Success Criteria

### Primary Success Criteria

1. On macOS, the Add Food sheet has no blue default button. Scan Label is an ordinary button, and Cancel is still there.
2. On macOS, pressing Return in the Add Food search field doesn't open the scan sheet (UI test).
3. A search with no matches shows "No Results" with a Scan Label action that opens the scan, and a scanned food goes on to its amount and is logged (UI test, iOS and macOS).
4. The "No Foods" state offers Scan Label.
5. The existing scan-from-Add-Food tests (`ScanFlowTests`, `DuplicateFoodTests`) pass unchanged or with only selector updates.
6. Screenshots of the Add Food sheet (with foods, and no results) on iOS and macOS, in the PR, meeting the Demo Readiness checklist in `POST_EXECUTION.md`.
7. `swift test` in `Packages/HealthCore` still passes (nothing changes there).

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm it passes.
2. Push and wait for CI. Download the `ui-media` artifact with `gh run download <run-id> -n ui-media`.
3. Look at the macOS Add Food screenshot. Confirm the bottom bar has no blue (prominent) button and that Scan Label reads as a secondary action. Compare with the issue's screenshot.
4. Look at the iOS Add Food screenshot. Confirm Scan Label isn't prominent there either.
5. Look at the no-results screenshots on both platforms. Confirm "No Results for …" and the Scan Label action, with no clipped or overlapping text.
6. Confirm in the test log that the macOS Return-key test and the no-results scan test passed.
7. Check the Demo Readiness list for both screens: light and dark (at least one screenshot in each), a larger Dynamic Type size on iOS, VoiceOver labels on the new buttons. Anything CI can't show (iPad, a real Mac's keyboard focus) is listed as unverified in the PR.
8. Embed the screenshots in the PR per "Pull Request UI Evidence" in `POST_EXECUTION.md` and check every image URL returns HTTP 200.

## Documentation

- No README or CLAUDE.md change. No new command, setting or convention.
- Doc comments in `EntryForm` explain why the list step has no default button and where Scan Label is offered, so a later change doesn't put it back in `.primaryAction`.

## Resource Requirements

### Development Skills

- SwiftUI toolbars and sheets on macOS and iOS, including how placements are drawn in a sheet.
- XCUITest on iOS and macOS, with the project's `UITestSupport` helpers and seeds.

### Technical Infrastructure

- CI (`.github/workflows/ci.yml`) for the iOS and macOS builds, UI tests and `ui-media` screenshots. The Linux VM can't build the app.
- Optional: the `utm-mac-1` Mac VM for a quick look before CI finishes.

## Integration Strategy

The change stays inside `EntryForm`. Every place that presents Add Food (the Log today, plus reminders from plan 12 and the Today screen from plan 22 later) gets the new layout without changes of its own.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
- **No required order (whichever lands second rebases):**
  - plan 22 (Today summary and logging): Both use `EntryForm`; Today's Add Food inherits plan 23's layout.
  - plan 31 (Foods and Weight inspectors): How foods are added and listed.
- **Plan 12 (logging reminders, PR #67, in progress):** no required order; it also opens Add Food from a new place.

- **Overlap with plan 12 (PR #67, logging reminders)**: it opens Add Food from a reminder and adds a pending-meal mode to `EntryForm`. Plan 14 already added an `EmptyMeal` destination, so the two touch different parts of the file. Whichever merges second rebases.
- **Overlap with plan 22 (today-summary-logging, #84)**: logging from Today will probably present `EntryForm` too. No ordering dependency. It inherits this layout.
- **Overlap with plan 24 (ui-text-review, #82)**: plan 24 reviews all UI text, including this sheet's "No Foods" description and the new actions. Run plan 24 after this one, or have it re-check `EntryForm` if this lands later.
- **Plan 21 (inspector-pane)** changes how selected items are edited in the main window. It doesn't touch the Add Food sheet.
- Out of scope: New Food in Add Food, Return-to-pick-first-result, and the duplicate rows shown when a food is a favourite, recent and in All Foods (visible in the issue's screenshot but not raised).

### Change Log

- 2026-12-04: Plan created from issue #86 with autonomous clarification (user not available; approval gate skipped). Two rows are **Open — needs user**: where Scan Label goes, and whether Add Food offers New Food.
- 2026-12-04: Refined autonomously. Added the Return-key check (macOS default buttons respond to Return), kept the existing `entry-scan-label` identifier for current tests, tied the no-results action to the existing `isCurrent(for:)` guard, noted iPad toolbar overflow, and recorded overlaps with plans 12, 21, 22 and 24.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: Add Food actions in EntryForm] --> 002[Task 002: Add Food UI tests]
```

### ✅ Phase 1: Add Food actions
**Parallel Tasks:**
- ✔️ Task 001: Take Scan Label out of the primary slot and offer it in the empty states

### ✅ Phase 2: Tests and evidence
**Parallel Tasks:**
- ✔️ Task 002: UI tests and screenshots for the Add Food actions (depends on: 001)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 2

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results

- `EntryForm` (Add Food): on macOS, Scan Label moved from `.primaryAction` to `.automatic`, so the sheet's bottom bar shows an ordinary bordered Scan Label on the left and Cancel on the right, with no blue default button. iOS keeps `.primaryAction` (a plain trailing icon). Doc comments say why.
- "No Foods" and the no-results state now use `ContentUnavailableView` with a Scan Label action (`entry-empty-scan-label`, `entry-no-results-scan-label`). Both set the same `scanning` state as the toolbar button. The no-results condition (`referenceResults.isCurrent(for:)`) is unchanged.
- New `AddFoodTests` (iOS and macOS): the sheet with seeded foods, Return in the search field on macOS doesn't open the scan, the no-results action opens the scan, "No Foods" opens the scan, and a scan from no results goes to the amount and is logged. Light and dark, XL Dynamic Type on iOS.
- The `search(_:in:)` UI test helper moved from `ReferenceFoodsTests` into `UITestSupport` so both files share it.
- Verified on the `utm-mac-1` Mac VM: `AddFoodTests`, `DuplicateFoodTests/testUseExistingFromAddFoodGoesToTheAmount` (macOS and iOS) and `ScanFlowTests/testCameraCapturesBothPhotosWithoutClosingSheets` (iOS) passed, and the build had no warnings. `swift test` in HealthCore passed (209 tests). No HealthCore, schema or backup change.

### Noteworthy Events

- Tasks were small and tightly coupled, so the orchestrator ran them itself instead of dispatching sub-agents (routing was disabled).
- The first gate call used the wrong harness identifier (`claude-code`) and returned a usage error; it was re-run once with `claude`. Review gate result, verbatim:

```
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code asks for approval before a shell command writes a file in this workspace, so the write was held and nothing was created.\n\nIf you approve it, I'll run the command below, which writes the exact content with a trailing newline:\n\n```bash\nprintf 'strikethroo-readiness:6c035506-1b2f-42f7-b173-7936dec71ca2\\n' > strikethroo-readiness.txt\n```\n\nTo stop this prompt from coming back, you can also add a permission rule for writes in this directory. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code asks for approval before a shell command writes a file in this workspace, so the write was held and nothing was created. If you approve it, I'll run the command below, which writes the exact content with a trailing newline: ```bash printf 'strikethroo-readiness:6c035506-1b2f-42f7-b173-7936dec71ca2\\n' > strikethroo-readiness.txt ``` To stop this prompt from coming back, you can also add a permission rule for writes in this directory. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- Independent review (a fresh general-purpose sub-agent over `git diff origin/main...HEAD`) found no correctness bugs or CLAUDE.md violations. Findings:
  - **Fixed:** the `search(_:in:)` helper duplicated `ReferenceFoodsTests`'; it now lives in `UITestSupport`.
  - **Ignored, with evidence:** the keyboard could cover the no-results button on iPhone. The iOS VM screenshots (light, and dark at XL) show the empty state laid out above the keyboard, and the tests passed.
  - **Ignored:** `Qzxjv` relying on reference search not matching fuzzily. It matched nothing on both platforms.

### Necessary follow-ups

- Plan 24 (UI text review) should look at the new no-results description ("Check the spelling or try a new search, or scan the food's label.").
- iPad and a real Mac's keyboard focus are not covered by these tests.
