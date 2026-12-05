---
id: 14
summary: "Show an unsaved empty meal for each meal type in the Log, so foods can be added straight away; a meal is saved only with its first food"
created: 2026-12-04
---

# Plan: Empty Meals in the Log

## Original Work Order

> improve the meal logging UI. Currently you have to press + to create a meal entry, and then you separately have to add foods to the meal. What if instead by default the log list showed entries for all meals. Their time would always be the current minute, until a first food is added. Users could still hit plus to add an additional meal if needed. Meals with no foods logged aren't in the database - it's just UI.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which empty meals does the Log show for a day? | User: one per missing type. Breakfast, Lunch, Dinner and Snack each get an empty meal only when the day has no saved meal of that type. Once Lunch is logged, the real Lunch takes the empty one's place. |
| What time does an empty meal have on a day other than today? | User: the type's typical time on that day: Breakfast 8:00, Lunch 12:00, Snack 15:00, Dinner 18:00. Today it is the current minute, as the work order says. |
| What do + and File > New Meal (⌘N) do? | User: they still open the Meal form (time, type, note), but Save adds an unsaved empty meal to the list. It is saved when its first food is added, and dropped if the user leaves the day without adding one. A time set in the form stays fixed. |
| What happens to a saved meal with no foods (deleted last food, older data, sync)? | User: leave it alone. Nothing is deleted or cleaned up. A saved empty meal still shows, and counts as that type being logged. |
| Is backwards compatibility needed? | No data-model change, so nothing to keep compatible. Existing meals, backups and Health sync are untouched. |
| Scope approval | User approved: one unsaved empty meal per missing type; live current-minute time today, typical times on other days; saved only on first food (Add Food or a scan); + adds an unsaved meal; an empty meal's menu has only Edit Meal…, and it isn't selectable; unsaved meals are dropped on day change or window close; Log Again, Paste and saved empty meals stay as they are; placeholder rules live in HealthCore with Linux tests; UI tests and screenshots on iOS and macOS. |
| Does an unsaved meal added with + also hide that type's default empty meal? | Assumption, made while writing the plan from the approved "one per missing type" rule: yes. An unsaved Lunch added with + fills the Lunch slot, so the day never shows two empty Lunches. A saved meal of the same type doesn't remove an unsaved one the user added. |
| How is the "video" of the first-food flow produced? (refinement) | Auto-resolved: XCTest has no screen recording under `xcodebuild test` (`QuickLoggingTests`, `ScanFlowTests` and `DuplicateFoodTests` say so). As in plan 06, the flow is shown by numbered screenshots in order, and the PR's video is made from them. |
| What do + and ⌘N default to on another day? (refinement) | Auto-resolved: unchanged. `MealForm(day:)` keeps noon, which is Lunch's typical time anyway. The HealthCore typical time is used only to prefill Edit Meal… on a default empty meal (for example 8:00 for an empty Breakfast yesterday). |
| How do empty meals with the same time sort on today? (refinement) | Auto-resolved: by `MealType` order, then time, using the sort `DayMealsList` already applies. All four share the current minute, so they show as Breakfast, Lunch, Dinner, Snack. |
| Does this clash with the open recipes PR (#53, plan 10)? (refinement) | Auto-resolved: #53 changes only a detail-line helper in `EntryForm.swift` and adds `RecipeTests`, which may use the old + flow. Whichever merges second rebases. If #53 merges first, its UI tests move to the new flow too. |
| Is the Today view affected? (refinement) | Auto-resolved: no. It queries saved meals and entries only, and has no add-meal entry point. |

## Executive Summary

Logging a meal takes two steps today: + creates and saves an empty meal, then Add Food in that meal picks the food. This plan removes the first step. Each day in the Log shows an empty Breakfast, Lunch, Dinner and Snack, one for each type the day hasn't logged yet. Each has Add Food, so logging lunch is one tap on Lunch's Add Food. The meal is written to the database, with the food, only when that first food is added. Until then it exists only in the view.

An empty meal on today shows the current minute and keeps up with the clock, so the saved meal gets the time the food was logged. On other days it uses the type's typical time. + and ⌘N still open the Meal form for an extra meal (a second snack, or one at a set time), but Save now adds an unsaved meal that follows the same rule.

The rules (which types need an empty meal, what time it has, and the typical times) go in HealthCore, so they are tested on Linux. The app's Log view only holds unsaved meals in state and draws them. No model, schema, backup or Health sync code changes, because nothing new is stored.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A day with no meals shows "No Meals: Add a meal to start logging this day." | The day shows four empty meals (Breakfast, Lunch, Dinner, Snack), each with Add Food. | Logging starts with the food, not with making a meal. |
| + opens the Meal form, and Save writes an empty `Meal` to the store. | + opens the Meal form, and Save adds an unsaved meal to the Log. It's written only with its first food. | Empty meals aren't stored, as the work order asks. |
| A meal's time is fixed when the meal is created, before anything is eaten. | Today, an empty meal shows the current minute, and the saved meal takes the time its first food is added. | The meal time matches when the food was logged. |
| Adding the first food inserts an entry into an existing meal. | Adding the first food to an unsaved meal inserts the meal and the entry together, as one undo step. | One action, one undo, and no empty meal left behind. |
| Empty saved meals are possible. | Still possible (last food deleted, older data, sync), and still shown. No clean-up. | User choice: no surprise deletes. |

### Background

- The Log is `HealthTracker/Log/LogView.swift`. `DayMealsList` queries `Meal.candidates(for:)`, filters to the day and sorts by `MealType` order, then time. `MealSection` draws a meal's entries, an Add Food button, and a header menu (Edit Meal…, Log Meal Again Today, Copy Meal, Delete Meal…). `LogSheet` is the screen's one sheet, because nested sheets don't present reliably on macOS (see the comments there and CLAUDE.md's `.observes(sheet == nil)` rule, issue #34).
- `MealForm` creates or edits a saved `Meal`. A new meal's type follows its time (`MealType.default(forHour:)`) until the user picks one. On another day it defaults to noon.
- `EntryForm(meal:)` picks a food (search, Favourites, Recent, All Foods, or Scan Label through `CaptureSheet`), then an amount through `AmountForm`, and inserts the entry with `FoodEntry.make` inside `ModelContext.edit(undoManager:_:)`.
- `MealType` and `MealType.default(forHour:)` live in HealthCore's `Daily/DailyCalculations.swift`. Log Again and Paste rules live in HealthCore's `QuickLogging`, and they create meals through HealthStore (`FoodEntry.logAgain`, `Meal.logAgain`, `Meal.paste`). This plan doesn't change them. Log Again still puts an entry into today's latest saved meal of the type, or saves a new one. An unsaved meal on screen is not a target.
- The Today view counts only saved meals and entries, so it needs no change. An empty meal adds nothing to a day's totals.
- UI tests that start by tapping `add-meal` and `meal-save` (`LoggingFlowTests`, `QuickLoggingTests`, `SmokeTests`, `TrendsTests`) rely on + saving a meal straight away. They have to move to the new flow.

## Architectural Approach

```mermaid
flowchart TD
    Q["Saved meals for the day<br/>(Meal.candidates query)"] --> R
    D["Unsaved meals added with +<br/>(LogView @State, per window)"] --> R
    C["Clock: current minute<br/>(today only)"] --> R
    R["HealthCore: EmptyMeals rules<br/>which types need a placeholder,<br/>and each empty meal's time"] --> L["DayMealsList<br/>saved and empty meals in type order"]
    L -->|"Add Food on an empty meal"| E["EntryForm with a pending meal"]
    E -->|"first food chosen"| S["One edit: insert Meal (type, time, note) + FoodEntry<br/>ModelContext.edit(undoManager:)"]
    S --> Q
    S -->|"unsaved meal consumed"| D
```

### Placeholder Rules in HealthCore

**Objective**: Keep the decisions (which empty meals to show, and when they happen) in Foundation-only code with Linux tests, as CLAUDE.md asks for logic.

Add a small, pure type next to `MealType` in HealthCore's `Daily` folder (for example `EmptyMeals`). It provides:

- **Typical times**: Breakfast 8:00, Lunch 12:00, Snack 15:00, Dinner 18:00, as a local hour and minute per `MealType`.
- **Which types need an empty meal**: given the day's saved meal types and the types of unsaved meals added with +, return the `MealType` cases (in `MealType.allCases` order) that have neither.
- **An empty meal's time**: given the day, today, the current time, a calendar and time zone, and an optional time the user fixed: the fixed time if there is one; otherwise the current time truncated to the minute when the day is today; otherwise the type's typical time on that day in the given zone. Use the same `LoggedDay` and calendar handling as the rest of `Daily`, including days where the typical time falls in a daylight-saving gap.

Tests in `Packages/HealthCore/Tests` cover: an empty day (all four types), a day with some types logged, an unsaved + meal filling its type's slot, today against past and future days, minute truncation, a fixed time winning over both defaults, and a daylight-saving change. No schema, backup or HealthStore change is needed, since nothing new is stored.

### Unsaved Meals in the Log

**Objective**: Show empty meals without storing them, and save them only with their first food.

- **State**: `LogView` keeps an array of unsaved meals for the shown day in `@State`. Each holds a stable `UUID`, its `MealType`, an optional fixed time and an optional note. They are cleared when `day` changes (including the midnight roll-over that `onDayChange` already handles) and are lost when the window closes, so each window has its own. They are never written to SwiftData, `@AppStorage` or scene storage. The default empty meals aren't stored in state at all. They are worked out on each render from the saved meals and the HealthCore rules.
- **Clock**: on today, the list redraws each minute (a `TimelineView` with an every-minute schedule, or an equivalent), so empty meals show the current minute. Other days don't tick.
- **List**: `DayMealsList` merges saved meals with empty meals (default and unsaved) and sorts them by type order, then time. An empty meal's section has the same header (type · time, 0 energy), no entries, and the Add Food button. Its header menu has only Edit Meal…. It has no Log Meal Again Today, Copy Meal or Delete Meal…, and on macOS it has no selectable rows. The "No Meals" empty state is removed, because a day always shows at least the empty meals or saved ones.
- **Identifiers**: empty-meal sections get accessibility identifiers that UI tests can target by type (for example `empty-meal-Lunch` and its `add-entry` button). Header text uses the same formatting as saved meals. For VoiceOver, an empty meal's header reads as not yet logged (for example "Lunch, nothing logged, 12:41"), so it isn't told apart from a saved meal only by its 0 energy.

### Saving on First Food

**Objective**: Write the meal only when it gets a food, with the time the food was logged, in one undoable step.

- `LogSheet` gets cases for an empty meal: Add Food for an empty meal, and Edit Meal for an empty meal. Their sheet identity is the empty meal's `UUID`, or its type for a default one.
- `EntryForm` accepts either a saved `Meal` (as now) or a pending meal (type, optional fixed time, optional note, and the day). When the food and amount are chosen (from the list or a scan), its add step runs inside one `ModelContext.edit(undoManager:_:)`. It inserts a new `Meal` with the type, the time worked out by the HealthCore rule at that moment, `TimeZone.current` and the note. Then it inserts the entry with `FoodEntry.make` and attaches it. The `Meal` initialiser and `FoodEntry.make` are used as they are today, so no HealthStore helper changes. HealthKit sync picks up the new entry as for any entry.
- After the save, `LogView` removes the consumed unsaved meal from its state. The saved meal then fills that type's slot, so the default empty meal for that type goes away.
- Undo of that step removes both the meal and the entry. The default empty meal for the type comes back on its own, since it's computed. An unsaved meal added with + doesn't come back after undo; the default one for its type does, if no saved meal of that type remains.
- Cancelling Add Food saves nothing.

### New Meal and Edit Meal for Empty Meals

**Objective**: Keep + and ⌘N for extra meals without storing empty ones.

- `MealForm` gets a mode for an unsaved meal. In it, Save hands the time, type and note back to `LogView` instead of writing to the store. A new meal from + appends an unsaved meal. Edit Meal… on an empty meal updates that unsaved meal, or, for a default one, turns it into an unsaved meal with the chosen values. The form's existing defaults stay: now on today, and the type following the time until the user picks one. + keeps its noon default on other days. Edit Meal… on a default empty meal prefills the time that meal shows (the current minute today, the type's typical time otherwise). Saving the form fixes the meal's time to the form's value, so a meal edited on today stops following the clock.
- File > New Meal (⌘N) keeps its shortcut and goes through the same `onNewItem(.meal…)` path. This flow is UI state only, so there is nothing to undo, which keeps CLAUDE.md's undo rule: undo covers data changes, and the first-food save is undoable.
- Saved meals keep the current Edit Meal… path (`meal.setTimestamp`, which bumps Health sync versions).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **macOS sheet presentation (issue #34)**: new sheet cases could fail to appear on macOS if the view doesn't observe them.
    - **Mitigation**: keep one `.sheet(item:)` on `LogView` with the existing `.observes(sheet == nil)`, and route empty-meal sheets through the same `present` action. macOS UI tests open Add Food from an empty meal and from +.
- **A live clock redrawing the whole list**: a per-minute redraw could reset selection or scroll position, or cost battery.
    - **Mitigation**: tick only on today, at minute boundaries, and limit the timeline to what shows the time (the empty meals' headers) where possible. Selection uses persistent IDs, so it survives a redraw. Check it in the macOS UI test.
- **Sync adds a meal of the same type while Add Food is open**: the empty meal's slot is taken while its sheet is up.
    - **Mitigation**: the pending meal is passed to `EntryForm` by value, so the save still creates its own meal. The result is two saved meals of that type, which the Log already supports. No data is lost.
</details>

<details>
<summary>Implementation Risks</summary>

- **UI tests built on the old + flow**: several suites tap `add-meal` then `meal-save` and expect a saved meal.
    - **Mitigation**: update them to start from an empty meal's Add Food (or + then Add Food) and keep their assertions on saved meals and entries. Remove helpers that are left unused.
- **Overlap with in-flight work**: the open recipes PR (#53) touches `EntryForm.swift` and adds UI tests, and plans 12 and 13 are being written at the same time.
    - **Mitigation**: rebase on `main` before opening the PR. Move any newly merged UI test that taps `add-meal` then `meal-save` to the new flow.
- **Code paths that expect `EntryForm` to always have a saved meal**: scanning and favouriting inside the form could assume `meal` exists.
    - **Mitigation**: model the form's target as an enum (saved or pending) and resolve it to a `Meal` only inside the add step. The scan path goes through that same add step.
</details>

## Success Criteria

### Primary Success Criteria

1. A day with no saved meals shows empty Breakfast, Lunch, Dinner and Snack meals in that order, each with Add Food, and nothing is written to the store.
2. On today, an empty meal's header shows the current minute and changes when the minute does. On another day it shows the type's typical time (8:00, 12:00, 15:00, 18:00).
3. Adding a food (from the list, Recent, Favourites or a scan) to an empty meal saves one `Meal` and one `FoodEntry` together, with the meal's time equal to the minute the food was added (today) or the typical time (other days). One undo removes both.
4. A day with a saved meal of a type shows no empty meal for that type. A saved meal with no foods still shows and still counts as logged.
5. + and ⌘N open the Meal form, and Save adds an unsaved meal with the chosen type, time and note. It is saved only with its first food, and it's gone after a change of day.
6. An empty meal's menu offers only Edit Meal…. It can't be copied, logged again, deleted or selected.
7. `swift test` in `Packages/HealthCore` passes on Linux, including the new rule tests.
8. CI's iOS and macOS UI tests pass, with the updated logging flows. Screenshots show the Log on an empty day, today with empty and saved meals mixed, another day with typical times, and the Meal form for an unsaved meal, on iOS and macOS, in light and dark mode. Numbered screenshots in order show the flow from an empty Dinner's Add Food to a saved Dinner. XCTest can't record video under `xcodebuild test`, so the PR's flow video is made from them, as in plan 06.
9. The changed screens meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` and confirm it passes, including the new `EmptyMeals` tests.
2. Search the app code and confirm that nothing outside the first-food add step inserts a `Meal` for an empty meal: `MealForm`'s unsaved mode never calls `modelContext.insert`, and no unsaved-meal state is written to SwiftData, `@AppStorage` or scene storage.
3. Add or extend XCUITests (iOS and macOS) that:
    - launch with an empty store and screenshot the Log, asserting the four empty meals exist in type order;
    - seed realistic data (for example "Greek Yogurt, 175 g" at Breakfast and "Chicken Caesar Salad, 1 bowl" at Lunch today) and screenshot today with saved and empty meals mixed, asserting no empty Breakfast or Lunch;
    - move to the previous day and screenshot it, asserting the typical times in the headers;
    - capture numbered screenshots while tapping the empty Dinner's Add Food, picking a food and an amount, then assert a saved Dinner meal with that entry exists, and that Undo (⌘Z on macOS) restores the empty Dinner;
    - tap +, set Snack at a fixed time with a note, Save, screenshot, then change day and come back, asserting the unsaved Snack is gone.
4. Push and let CI run. Download the `ui-media` artifact (`gh run download <run-id> -n ui-media`), look at every screenshot, and confirm they show the expected screens with realistic data in light and dark mode.
5. Check each changed screen against the Demo Readiness checklist (VoiceOver labels on empty-meal headers and Add Food, a larger Dynamic Type size on iOS, locale time formatting, ⌘N and undo on macOS). List anything CI can't check (iPad, a real Mac, Dynamic Type if not captured) as unverified in the PR description.
6. Embed the screenshots and video in the PR description as `POST_EXECUTION.md` describes, and verify every attachment URL returns HTTP 200.

## Documentation

- `README.md`: update the logging description (the "Repeat meals" area, and the cross-device check step "add a meal for today and log one serving") to say the Log shows an empty meal per type, a meal is saved with its first food, and + adds an extra meal.
- `CLAUDE.md`: add one convention line saying empty meals in the Log are UI state only (rules in HealthCore's `EmptyMeals`), and a `Meal` is inserted only with its first entry from the Log. Future changes then won't reintroduce stored empty meals.
- No change to `docs/backup-format.md`, because nothing new is stored.

## Resource Requirements

### Development Skills

- SwiftUI on iOS and macOS (lists, sheets, `TimelineView`, focused values and menu commands), SwiftData editing through the project's `ModelContext.edit` undo helper, and Swift Testing for HealthCore.
- XCUITest with screenshot and video attachments for CI evidence.

### Technical Infrastructure

- Linux VM for HealthCore (`swift test`). App and UI code can't be built there. It is verified only by CI on macOS runners, and the PR must say so.
- No new dependencies.

## Integration Strategy

The change is limited to the Log screen (`LogView`, `MealForm`, `EntryForm`), one new HealthCore rule type with tests, UI tests, and docs. Log Again, Paste Meal, Today, Trends, backups and Health sync read and write saved meals exactly as before. An empty meal is invisible to them until it becomes a saved meal through the ordinary insert path.

## Notes

- No barcode, network or AI features are involved.
- The typical times (8:00, 12:00, 15:00, 18:00) aren't user settings. Adding a setting was not requested.
- The plan ID is 14 because IDs 12 and 13 are reserved by plans being written at the same time (logging reminders, Siri conversational logging).

### Change Log

- 2026-12-04: Refinement (st-refine-plan). Made the flow evidence numbered screenshots, since XCTest has no video under `xcodebuild test`. Kept +'s noon default on other days and limited typical times to prefilling Edit Meal on empty meals. Recorded the sort order for same-minute empty meals and the VoiceOver wording for empty meals. Added the overlap with recipes PR #53 as a risk, and confirmed Today is unaffected.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: EmptyMeals rules in HealthCore] --> 002[Task 002: Empty meals in the Log]
    002 --> 003[Task 003: UI tests and evidence]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore Rules
**Parallel Tasks:**
- ✔️ Task 001: EmptyMeals rules in HealthCore, with Linux tests

### ✅ Phase 2: Log UI
**Parallel Tasks:**
- ✔️ Task 002: Empty meals in the Log, saved with their first food (depends on: 001)

### ✅ Phase 3: UI Tests
**Parallel Tasks:**
- ✔️ Task 003: UI tests for empty meals and the updated logging flows (depends on: 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
- HealthCore `EmptyMeals` holds the rules: missing types, typical times, an empty meal's time (fixed, current minute, or typical), and which saved meal a type's first food goes into. They are covered by 8 Linux tests, and `swift test` passes all 139.
- The Log shows saved meals, an empty meal per missing type, and unsaved meals from + or Edit Meal…. A `Meal` is inserted only with its first food (`EntryForm`, `EntryDestination.emptyMeal`), as one undo step. Unsaved meals are dropped on a change of day.
- UI tests: `EmptyMealsTests` is new (with the `-seed-empty-meals` seed). `LoggingFlowTests`, `QuickLoggingTests`, `RecipeTests` and `ScanFlowTests` now use the new flow. `EmptyMealsTests` also runs on iPad in CI.
- PR #64. CI run 47423532174 passed every job. Screenshots are embedded in the PR, and all 25 attachments return HTTP 200.

### Noteworthy Events
- Code review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command before it ran: it asks for approval before a shell command creates or changes files in this workspace, and that approval wasn't given.\n\nThis is the command I tried to run:\n\n```bash\nprintf 'strikethroo-readiness:d4e34c6d-9a52-4d35-9e5f-537238e02aca\\n' > strikethroo-readiness.txt\n```\n\nIf you approve it when asked, or add a permission rule that allows it, I'll run it again and check that the file contains exactly those bytes, ending in a single newline. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command before it ran: it asks for approval before a shell command creates or changes files in this workspace, and that approval wasn't given. This is the command I tried to run: ```bash printf 'strikethroo-readiness:d4e34c6d-9a52-4d35-9e5f-537238e02aca\\n' > strikethroo-readiness.txt ``` If you approve it when asked, or add a permission rule that allows it, I'll run it again and check that the file contains exactly those bytes, ending in a single newline. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Independent review (a general-purpose subagent on `git diff origin/main...HEAD`) found no correctness bugs and no CLAUDE.md violations.
  - It flagged an uncommitted test edit in the worktree. Acted on: it was the plan's own change, and it was committed.
  - It noted that saving the Meal form for an unsaved meal can't be undone. Ignored as intended: nothing is stored, so there is nothing to undo. This is documented in the PR.
- The Mac VM found a real bug: on macOS a sheet's own undo manager isn't its window's, so ⌘Z after Add Food did nothing. `EntryForm` and `MealForm` now take `LogView`'s undo manager.
- To work with plan 12 (PR #67): `EntryForm`'s target is named `EntryDestination`, the name #67 uses, with `.meal` and `.emptyMeal`.
  - A type's empty meal now puts its food into a meal of that type saved since it was shown, the latest one. This is #67's rule, and it replaces the plan's original "two meals" mitigation.
  - Whichever of the two PRs merges second should drop #67's `.newMeal`.
- Plan 10 (recipes) merged during execution. `RecipeTests` and the camera test in `ScanFlowTests` were moved to the empty Lunch.
- Tasks were executed inline by the orchestrator rather than by sub-agents. Routing was disabled, and the resolver returned `native-default`.

### Necessary follow-ups
- `EntryAmountEditor` (Edit Amount) still records undo on its sheet's undo manager, so ⌘Z after editing an amount on macOS may do nothing. It should take `LogView`'s, like `EntryForm`.
- Merge plan 12's `EntryDestination.newMeal` into `.emptyMeal(.slot(type, on: .today))`, in whichever of #64 or #67 merges second.
