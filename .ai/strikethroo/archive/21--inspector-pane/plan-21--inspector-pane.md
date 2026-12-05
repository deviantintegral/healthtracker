---
id: 21
summary: "Add the shared right-hand inspector on Mac and iPad (shown by default, one layout and save rule) and use it to edit the selected Log entry or meal in place"
created: 2026-12-04
---

# Plan: Shared Inspector and Log Editing

## Original Work Order

> **#85 The right-hand sidebar on a mac (and ipad?) does nothing**
>
> I have an item selected but nothing shows up on the right. It’s still “double click to edit”. Instead, let’s use the screen and not use a modal here.
>
> <img width="2235" height="1530" alt="image" src="https://github.com/user-attachments/assets/4787c9b2-739c-4fec-b922-3ada749a51d8" />

Batch instruction: one consistent inspector design across Log, Today and Trends.

The screenshot in #85 was downloaded and viewed. It shows the macOS Log with "Apple, Gala, raw, with skin" selected in Breakfast and the inspector column open beside it, showing only "No Selection" under a `sidebar.trailing` icon.

User's answers (2026-12-04), which widen the scope beyond the three issues: the Log inspector also edits meals (meal headers become selectable), and Foods and Weight get inspectors too, consistent with the Log design, kept minimal, and respecting read-only Health-origin weights.

**Split (2026-12-04, User):** this plan was too big for one PR, so it was split into four plans, each landing as one PR. This plan keeps the shared inspector (platforms, shown by default, the shared save rule and layout) and the Log's entry and meal editing (#85). The rest moved, with its decisions, risks, criteria and screenshots:

- **Plan 29 (`today-inspector`, #87)**: the Today inspector, the "where did this number come from" breakdown in HealthCore and its Linux tests.
- **Plan 30 (`trends-inspector`, #92)**: the Trends day and week details.
- **Plan 31 (`foods-weight-inspectors`)**: the Foods and Weight inspectors, from the user's answer above.

## Plan Clarifications

The plan was first written autonomously. On 2026-12-04 the user answered the four rows that were **Open — needs user** (marked "User:"); two answers widened the scope. The other rows say where their answer came from: auto-resolved from the code, or an assumption with its reason. Rows marked "(new)" were opened by the wider scope. Rows about Today, Trends, Foods and Weight moved to plans 29, 30 and 31 with the split.

| Question | Answer |
| --- | --- |
| Is this plan split? (split) | User (2026-12-04): yes, into four plans so that each lands as one PR. This plan (21) keeps the shared inspector and the Log (#85). Plan 29 takes the Today inspector and its HealthCore breakdown (#87), plan 30 the Trends day and week details (#92), and plan 31 the Foods and Weight inspectors. Plans 29, 30 and 31 depend on this one. |
| What do Today, Trends, Foods and Weight show until their plans land? (split) | Assumption, so this plan's shell works on its own: this plan moves `.inspector` from `RootView` into every section and gives each the Show/Hide button, so shown-by-default, ⌥⌘I and the toggle behave the same everywhere. Until plans 29, 30 and 31 land, Today, Trends, Foods and Weight show the shared empty state, as the placeholder does today. |
| Which platforms get the inspector? | User: Mac and iPad in regular width, where there's a right-hand column. iPhone (and iPad in compact width, such as narrow Split View) keeps today's behaviour: tapping a Log entry opens the Edit Amount sheet, Edit Meal… and Weight's Edit… open their sheets, Today rows aren't tappable, and Trends keeps its in-card readout. |
| What does the Log inspector let you edit? | User: the selected entry's amount **and** meals. Meal headers become selectable, and with a meal selected the inspector edits its time, type and note, which is what Edit Meal… does today. With an entry selected it edits the amount (quantity and unit, the same choices as the Edit Amount sheet), with the food name, meal, time and nutrients shown read-only. |
| How do entry and meal selection share `LogView`'s `selection`? (new) | Auto-resolved from `LogView.swift`: `selection` is a `Set<PersistentIdentifier>` of entry rows, and empty meals (`EmptyMeal`) have no persistent ID. It becomes a set of a small `LogSelection` enum: `.entry(PersistentIdentifier)` or `.meal(LogMeal.ID)`, which covers saved and empty meals. `selectedEntries`, `contextMenu(forSelectionType:)`, ⌫ and Favourites keep acting on the entries in the selection only; ⌫ never deletes a selected meal (Delete Meal… keeps its confirmation). Copy Meal and Log Meal Again also use a selected saved meal. |
| How does a meal header become selectable? (new) | Assumption: SwiftUI `List` section headers can't be selected on macOS. In regular width, the header's content (type · time, energy, Meal Actions menu) moves into the section's first row, tagged `.meal(id)` and styled like a header, so arrow keys, VoiceOver and the native highlight work. Compact width keeps the section header. If the row can't be made to look like a header on both platforms, the fallback is to keep the header and set `selection = [.meal(id)]` from a tap on it, with a drawn highlight. Existing identifiers (`meal-header`, `meal-actions-<type>`, `empty-meal-<type>`) stay on the same content. |
| Does the Edit Meal… sheet stay in regular width? (new) | Auto-resolved from `MealForm.swift` and the Edit Amount answer: no. In regular width, Edit Meal… (header menu, for saved and empty meals) selects the meal, shows the inspector and focuses its Time field, as Edit Amount… does for entries. `MealForm` stays for New Meal everywhere, and for Edit Meal… in compact width. |
| How do meal edits save? (new) | Assumption, matching entries: each committed change is one undo step named "Edit Meal" through `ModelContext.edit(undoManager:)`. A type pick commits at once. Time and Note commit when the field is submitted or loses focus, because `Meal.setTimestamp` bumps every entry's Health sync version, and per-keystroke saves would flood undo and sync. An empty meal's edits go through the existing `update(_:with:)` (UI state only, no undo, as today). A `.slot` empty meal becomes an `.added` one with a new ID, so the selection moves to the new ID. |
| What if a meal's new time is on another day? (new) | Assumption: the saved meal's inspector has the same date-and-time picker as the sheet, so a meal can still be moved to another day. The Log then follows it to that day and keeps it selected (the `onChange(of: day)` reset skips this case). An empty meal stays on its day, as in `MealForm` now. |
| When does an inspector edit save? | Assumption: as soon as the value is valid, with no Save button, as Mac inspectors do. Each committed change (end of typing, a unit change, a stepper step) is one undo step, named "Change Amount" for an entry, through the existing `ModelContext.edit(undoManager:)` and `FoodEntry.setAmount`. An invalid or empty quantity is shown as an error in the field and isn't saved. The same rule applies to meals (above) and weights (plan 31). |
| What happens to double-click, Return and Edit Amount… on the Mac Log? | Assumption from #85 ("not use a modal here"): they show the inspector if it's hidden and move focus to its amount field (for a meal, its Time field). The `EntryAmountEditor` sheet is no longer shown on Mac or regular-width iPad. It stays for compact width only. |
| Does selecting something open a hidden inspector? | User: no. Selection only changes what the inspector shows. The inspector is shown by default in new windows on Mac and iPad (today it's hidden by default), and the user's Show/Hide choice is remembered per window. Double-click and Edit Amount… (and Edit Meal…, and Weight's Edit…) do open it, because they ask for editing. |
| Is there a keyboard shortcut for the inspector? | Assumption: yes, View > Show/Hide Inspector (⌥⌘I) from SwiftUI's built-in `InspectorCommands`, matching the Mac convention plan 02 adopted. No custom command code. |
| How many items can an inspector edit at once? | Assumption: one. With several items selected (entries, meals, a mix of the two, foods or weights), it shows how many are selected, and no fields. Bulk editing wasn't asked for. |
| Is backwards compatibility needed? | Auto-resolved: no data change. Nothing is added to the SwiftData schema, backups or Health sync. Meal, entry and weight edits use the existing model methods. The only stored state is per-window scene storage for the inspector (`inspectorShown`, whose default changes, plus the same key on iPad). |
| Do existing windows start showing the inspector? (refinement) | Auto-resolved from `RootView`: `inspectorShown` is `@SceneStorage`, so only windows with no stored value get the new default. A restored window that had it hidden stays hidden. No migration. |
| Does this overlap other plans and open PRs? | Auto-resolved, see Notes: PR #67 (plan 12) changes `RootView.swift` and `LogView.swift`; plan 23 changes `EntryForm.swift`, where `AmountForm` lives. The overlaps with plan 22 (`TodayView`) and plans 17, 18 and 19 (Foods and the recipe editor) moved to plans 29 and 31. |

## Executive Summary

The Mac window has an inspector column, added as a placeholder in plan 02, that always says "No Selection". iPad has none. Editing a Log entry or meal still opens a modal sheet. This plan gives the inspector its shared shape on Mac and on iPad in regular width, **show the details of what's selected, and let you edit it where that makes sense**, and applies it to the Log:

- **Log**: select an entry to edit its amount, or a meal header to edit the meal's time, type and note, in place. No modal sheet on Mac or iPad.

Each section supplies its own inspector content, but they share one layout (a title naming the selection, a summary, then grouped details), one empty state, one multiple-selection state, one Show/Hide control and one rule for saving edits. This plan builds that shell, shows it in every section (empty until plans 29, 30 and 31 fill Today, Trends, Foods and Weight), and fills the Log. It is all SwiftUI, verified only in CI and on a Mac. iPhone and compact iPad keep their current sheets.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Mac inspector always shows "No Selection" (`RootView.swift`). | Each section owns its inspector with the shared layout. The Log shows the selection's details; the other sections follow in plans 29, 30 and 31. | #85, #87, #92: the column takes space and does nothing. |
| iPad has no inspector. | iPad in regular width has the same inspector and toggle. | #85 asks "(and ipad?)"; user's answer: Mac and regular-width iPad. |
| Double-clicking a Log entry on Mac opens the `EntryAmountEditor` sheet. | It shows the inspector and focuses the amount field. Edits save in place, with undo. | #85: "not use a modal here". |
| Meal headers aren't selectable; Edit Meal… opens `MealForm` as a sheet. | Meal headers are selectable in regular width; the inspector edits the meal's time, type and note, and Edit Meal… opens it. | User's answer. |
| The inspector is hidden by default. | Shown by default in new windows on Mac and iPad. | User's answer: selection doesn't open a hidden inspector, so it starts visible. |

### Background

- `RootView` (macOS) wraps the `NavigationSplitView` in `.inspector(isPresented: $inspectorShown)` with a placeholder `ContentUnavailableView`, a toolbar toggle and `@SceneStorage("inspectorShown")`. On iOS, `RootView` is a `TabView` with `.sidebarAdaptable` style and a `NavigationStack` per tab. `SectionView` picks the section's view.
- `LogView` keeps a macOS `selection: Set<PersistentIdentifier>` of entry rows ("Meal headers aren't selectable"). `DayMealsList`'s `contextMenu(forSelectionType:primaryAction:)` opens `LogSheet.editEntry` on double-click. On iOS, rows are buttons that open the same sheet. `EntryAmountEditor` wraps `AmountForm` (in `EntryForm.swift`), which has the amount choices, the energy preview and a Save toolbar button. Saved meals are `MealSection`s whose header holds the type · time, energy and a Meal Actions menu (Edit Meal…, Log Meal Again Today, Copy Meal, Delete Meal…). Empty meals (`EmptyMeal`, `.slot` or `.added`, not stored) are `EmptyMealSection`s whose only action is Edit Meal…. `MealForm` edits a saved meal through `Meal.setTimestamp` (which bumps entries' Health sync versions), `mealType` and `note`, or hands an `EmptyMeal`'s draft back.
- `FoodForm` already uses `.inspector` on iOS for scan photos, and a plain side column on macOS because an inspector inside a sheet broke the form's safe area there. That issue doesn't apply to section-level inspectors, which aren't in sheets.
- The Today, Trends, Foods and Weight background moved to plans 29, 30 and 31.

## Architectural Approach

```mermaid
flowchart LR
    Root["RootView<br/>inspectorShown (SceneStorage, default shown)<br/>InspectorCommands ⌥⌘I"] --> Sec["SectionView"]
    Sec --> Log["LogView<br/>selected entry or meal"]
    Sec --> Others["Today, Trends, Foods, Weight<br/>empty state until plans 29, 30, 31"]
    Log --> I1["Entry: amount (edits in place)<br/>Meal: time, type, note (edits in place)"]
    I1 & Others --> Shell["Shared InspectorPane layout<br/>title, summary, groups,<br/>empty and multiple-selection states"]
```

### Inspector Shell

**Objective**: One inspector, owned by each section, with one layout, one Show/Hide control and one save rule. Plans 29, 30 and 31 build on it.

- Move `.inspector` from `RootView` into the sections. Each applies it to its own content inside the detail `NavigationStack`. That's where it can see its own selection, and it's where SwiftUI puts a trailing column on both Mac and iPad. `RootView` keeps the per-window `inspectorShown` scene storage, now defaulting to shown and added on iOS too, and passes it down through `SectionView` as a binding. Until plans 29, 30 and 31 land, Today, Trends, Foods and Weight show the shared empty state (see Plan Clarifications).
- Each section adds the Show/Hide Inspector toolbar button (the same label, icon and help text as today) to its own toolbar. On iOS, the button and the inspector appear only when the horizontal size class is regular.
- Add SwiftUI's `InspectorCommands()` to the app's commands for View > Show/Hide Inspector (⌥⌘I).
- A small shared view (for example `InspectorPane` in a new `HealthTracker/Inspector/` folder) gives every inspector the same parts: a title for the selection, an optional summary line, grouped `LabeledContent` sections, one empty state ("Nothing Selected" with a section-specific hint, such as "Select a food to see and change its amount."), and one "N … Selected" state. Width uses `inspectorColumnWidth(min: 240, ideal: 300)`, in line with the existing scan-photos inspector.
- **Save rule** for editable fields (Log entry, Log meal, and Weight in plan 31): no Save button. A picker or stepper change commits at once; a text, number or date field commits on submit or focus loss, and only when valid (an invalid value shows an error in the field and isn't saved). Each commit is one `ModelContext.edit(undoManager:)` with a named undo action. A small shared helper for "commit on submit or focus loss" keeps the editors consistent.
- An "open for editing" request (double-click, Return, Edit Amount…, Edit Meal…, and Weight's Edit… in plan 31) sets `inspectorShown = true` and moves focus to the first field through `@FocusState`. In compact width the same actions present today's sheets.

### Log: Edit the Selected Entry or Meal in Place

**Objective**: Replace the Edit Amount and Edit Meal modals on Mac and regular-width iPad with the inspector (#85 and the user's answer).

- **Selection**: `selection` becomes `Set<LogSelection>`, where `LogSelection` is `.entry(PersistentIdentifier)` or `.meal(LogMeal.ID)`. Entry rows are tagged `.entry`; in regular width, each section's first row is its meal header, tagged `.meal` (see Plan Clarifications for the fallback). On iPad, `DayMealsList` gains the same `List(selection:)` in regular width only; compact width keeps the tap-to-sheet buttons and section headers. `selectedEntries` reads only the `.entry` members; `selectedMeal` prefers a selected saved meal, else the entries' single meal, as now. ⌫ and Delete act on entries only.
- **One entry selected**: the inspector shows its name (and brand), meal and time, the amount controls, and its nutrients as logged (the same nutrient formatting as Today). The amount controls reuse `AmountForm`'s choices and validation, split so the form body can run without its Save toolbar. A committed, valid change calls `FoodEntry.setAmount` with the undo name "Change Amount".
- **One meal selected**: the inspector shows the meal's type · time, its entry count and energy, and the Time picker, Meal type picker and Note field `MealForm` has, reusing its fields (split from its Save/Cancel toolbar as with `AmountForm`). A saved meal's commit runs `meal.setTimestamp`, `mealType` and `note` in one edit named "Edit Meal". An empty meal's commit calls `update(_:with:)`, and the selection follows its new ID. If a saved meal's new time is on another day, the Log moves to that day and keeps the meal selected.
- **Several selected** (any mix): "N Items Selected". **None**: the empty state.
- Double-click and Return (the list's `primaryAction`) and Edit Amount… / Edit Meal… open the inspector and focus its first field instead of presenting `LogSheet.editEntry` / `.editMeal` / `.editEmptyMeal`. In compact width those sheets stay as they are. New Meal keeps `MealForm` everywhere.
- If the selected entry or meal is deleted (here, by undo, or by sync), the inspector falls back to its empty state. `selectedEntries` already filters out deleted models; meals get the same filter.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **`.inspector` placement inside `NavigationSplitView` / `TabView`**: an inspector attached inside the detail stack might not show as a full-height trailing column, or might push the toolbar around, on one platform.
    - **Mitigation**: check early on the Mac VM (`utm-mac-1`) and iPad simulator. If a section-level inspector misbehaves on Mac, keep `.inspector` on `RootView` and have sections publish their content up through a preference, keeping the same shared layout.
- **Selectable meal headers**: moving the header into a row may look wrong, break the section's sticky header on iPad, or change how existing UI tests find `meal-header`.
    - **Mitigation**: compact width keeps the section header. Try the row on `utm-mac-1` first; if it doesn't look like a header, use the tap-on-header fallback in Plan Clarifications. Keep the existing identifiers on the same content.
- **List selection on iPad outside edit mode** (the Log here; Today, Foods and Weight in plans 29 and 31): single selection must not break swipe actions or context menus.
    - **Mitigation**: enable it only in regular width and outside edit mode, and keep the existing swipe and context-menu actions. iPad UI tests select, edit and delete.
- **Live edits, undo and Health sync**: saving while typing would make many undo steps and Health sync bumps. A meal time change bumps every entry in the meal (and, in plan 31, a weight change bumps the weight).
    - **Mitigation**: the shared save rule: commit on submit, focus loss, or a picker or stepper change only, one `ModelContext.edit` per commit.
- **Selection lost by an edit**: a meal type or time change reorders the Log, a meal moved to another day leaves it, and an empty meal's ID changes. (A weight's time change is in plan 31.)
    - **Mitigation**: the edit updates the selection (and the Log's day) itself, and UI tests check the inspector still shows the item after each of these edits.
</details>

<details>
<summary>Implementation Risks</summary>

- **Size**: the user's answers roughly doubled the plan (meal editing, Foods and Weight).
    - **Mitigation**: split into plans 21, 29, 30 and 31, one PR each. This plan builds the shell and Log first, since every other section reuses its layout and save rule; plans 29, 30 and 31 follow, each with its own UI tests and screenshots.
- **Overlapping edits**: PR #67 (plan 12) changes `RootView.swift` and `LogView.swift`; plan 23 changes `EntryForm.swift`. (The `TodayView` and Foods overlaps are in plans 29 and 31.)
    - **Mitigation**: rebase on `main` before opening the PR.
- **UI tests that double-click to edit on Mac**: tests that expect the Edit Amount or Edit Meal sheet on Mac or iPad break (for example `EmptyMealsTests`' Edit Meal… screenshot). (The Edit Weight sheet is in plan 31.)
    - **Mitigation**: move them to the inspector flow, and keep compact-width iPhone tests for the sheets.
</details>

## Success Criteria

### Primary Success Criteria

1. On Mac and regular-width iPad, selecting one Log entry shows its details and amount in the inspector. Changing the amount there updates the Log and Today straight away, and Edit > Undo reverts it in one step. No sheet opens on double-click, Return or Edit Amount….
2. On Mac and regular-width iPad, a Log meal header (saved or empty) can be selected, and the inspector edits its time, type and note. Each committed change updates the Log and is one undo step; Edit Meal… opens the inspector instead of a sheet; a meal moved to another day stays selected on that day.
3. Every section has the Show/Hide Inspector button; ⌥⌘I and the button show and hide it, new windows show it, and the choice is remembered per window. Selecting something never opens a hidden inspector; the "open for editing" actions do. Sections whose content is in plans 29, 30 and 31 show the shared empty state until then.
4. iPhone and compact-width iPad behaviour is unchanged: tapping a Log entry opens the Edit Amount sheet and Edit Meal… opens its sheet.
5. The UI tests pass in CI.
6. Screenshots of every Log inspector state below, on macOS and iPad, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm it still passes (this plan doesn't change HealthCore).
2. Push and confirm CI's macOS, iPhone and iPad UI test jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), on macOS and on iPad, in light mode, plus dark mode for the Log inspector, using realistic sample data (`-seed-quick-logging YES` for the Log; `-seed-empty-meals YES` for empty meals):
   - Log: one entry selected, with its amount; a saved meal selected; an empty meal selected; several selected; nothing selected; the amount field showing an invalid value.
   - Mac and iPad with the inspector hidden.
4. Numbered screenshots record the multi-step flows (XCTest can't screen-record under `xcodebuild test`, as earlier plans found): select an entry → change its amount → undo; select a meal → change its type → undo. Make a video from them for the PR.
5. UI tests check the edits: change an entry's amount in the inspector, confirm the row's energy and Today's Food total change, undo, and confirm both return; change a meal's type and confirm it moves and stays selected.
6. UI tests on iPhone confirm tapping a Log entry still opens the Edit Amount sheet and Edit Meal… still opens its sheet.
7. Look at each downloaded screenshot and check it against Demo Readiness: no truncation with long food names, locale number and unit formatting, VoiceOver labels on every editable field.
8. Before pushing, check the inspector placement and the selectable meal header on the `utm-mac-1` Mac VM, and say in the PR which items only CI or a real Mac verified.

## Documentation

- README.md: the app overview (the shell paragraph and the Mac Log selection bullet) gets one sentence: on Mac and iPad the inspector edits the selected Log entry or meal. The Today, Trends, Foods and Weight sentences are in plans 29, 30 and 31. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `inspector`, `List` selection and focus on macOS and iPadOS; SwiftData undo through the existing `ModelContext.edit`; XCUITest on macOS and iPad.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), `xcodegen`. No new dependencies.

## Integration Strategy

The change is confined to the app target. No schema, backup, Health sync or Siri change: meal and entry edits use the existing `Meal.setTimestamp` and `FoodEntry.setAmount`, which already bump Health sync versions.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text on the screens this plan adds or changes.
  - plan 29 (Today inspector), required. It builds on plan 21's shared inspector.
  - plan 30 (Trends inspector), required. It builds on plan 21's shared inspector.
  - plan 31 (Foods and Weight inspectors), required. It builds on plan 21's shared inspector and save rule.
- **No required order (whichever lands second rebases):**
  - plan 20 (Mac photo import and cameras): How sheets and editors appear on the Mac.
- **Plan 12 (logging reminders, PR #67, in progress):** no required order; it also changes `RootView.swift` and `LogView.swift`.

- **Split (2026-12-04)**: plans 29 (`today-inspector`, #87), 30 (`trends-inspector`, #92) and 31 (`foods-weight-inspectors`) hold the rest of the original plan and depend on this one. Land this plan first.
- **Plan 23 (add-food-dialog, #86)** changes `EntryForm`'s toolbar and overlays. This plan only extracts `AmountForm`'s body from its Save toolbar, in the same file, so the conflict is small. Rebase whichever merges second.
- **PR #67 (plan 12, logging reminders)** changes `RootView.swift` (routing) and `LogView.swift`. Rebase on it if it merges first.
- **Plan 24 (ui-text-review, #82)** may reword the inspector's strings. Write them plainly and in the existing style so that review has little to change.
- The overlaps with plan 22 (`TodayView`) and plans 17, 18 and 19 (Foods and the recipe editor) moved to plans 29 and 31.
- Not in scope: bulk edits, deleting a meal with ⌫, and any iPhone or compact-width change. Today, Trends, Foods and Weight content is in plans 29, 30 and 31.

## Change Log

- 2026-12-04: Plan created by an autonomous subagent; the user wasn't available, so clarifications are marked Auto-resolved, Assumption or Open — needs user, and the approval gate was skipped.
- 2026-12-04: Refined autonomously (st-refine-plan): named what `DaySummary` must add (goal start day, activity `updatedAt`), fixed the Active Energy wording for the Mac (synced from the iPhone), noted that restored windows keep their stored inspector state, trimmed the multi-selection total (YAGNI), and made the README update specific.
- 2026-12-04: Applied the user's answers (st-refine-plan): platforms (Mac and regular-width iPad) and the shown-by-default inspector confirmed; scope widened so the Log inspector also edits meals (selectable meal headers, a `LogSelection` enum, Edit Meal… opens the inspector in regular width) and Foods (details, Edit… keeps the sheet) and Weight (edit in place, Health weights read-only) get inspectors. Added a shared save rule, the new clarifications, risks, success criteria, screenshots and overlaps with plans 17, 18, 19 and 23.
- 2026-12-04: Split at the user's request so each part lands as one PR. This plan keeps the shared inspector shell and the Log (#85). Today (#87) moved to plan 29, Trends (#92) to plan 30, and Foods and Weight to plan 31, with their clarifications, risks, criteria, screenshots and overlaps. Added the split rows and the empty state for sections whose plans haven't landed, and quoted #85 verbatim.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 001: Shared inspector shell] --> 002[Task 002: Log inspector]
    002 --> 003[Task 003: UI tests, screenshots and docs]
```

### ✅ Phase 1: Inspector Shell
**Parallel Tasks:**
- ✔️ Task 001: Shared inspector shell in every section

### ✅ Phase 2: Log Inspector
**Parallel Tasks:**
- ✔️ Task 002: Log inspector: edit the selected entry or meal in place (depends on: 001)

### ✅ Phase 3: UI Tests
**Parallel Tasks:**
- ✔️ Task 003: UI tests, screenshots and docs for the inspector (depends on: 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- The shared inspector shell is in `HealthTracker/Inspector/`:
  - `sectionInspector(isPresented:content:)`, `InspectorPane`, the empty and multiple-selection states, and `InspectorLayout`.
  - The save rule: `commitsOnSubmitOrFocusChange`.
  - The header comment of `SectionInspector.swift` documents the extension point for plans 29–31.
  - Today, Trends, Foods and Weight show the shared empty state. TodayView itself is unchanged.
- `RootView` keeps `@SceneStorage("inspectorShown")` per window. `InspectorCommands()` adds View > Show/Hide Inspector (⌃⌘I).
- The Log inspector edits a selected entry's amount ("Change Amount") and a meal's time, type and note ("Edit Meal") in place, with undo.
  - Empty meals are updated in place, and the selection follows them.
  - Several selected items show "N Items Selected".
  - iPhone and compact iPad keep the sheets.
- `AmountFields` and `MealFields` are shared by the sheets and the inspector.
- `InspectorTests` is new and runs on iPad in CI. `EmptyMealsTests` uses the inspector on Mac and iPad. The README is updated.
- No schema versions were added. PR #140.

### Noteworthy Events
- Code review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command writes to a file in the workspace, and that approval wasn't given, so the command didn't run.\n\nThis is the command I tried to run:\n\n```bash\nprintf 'strikethroo-readiness:6f2e8968-3ff8-4a9d-ac85-71bbca369c33\\n' > strikethroo-readiness.txt\n```\n\nTo go ahead, approve the write when prompted or allow it in your permission settings. I can then run it again and check that the file holds exactly the requested bytes, ending in a single newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command writes to a file in the workspace, and that approval wasn't given, so the command didn't run. This is the command I tried to run: ```bash printf 'strikethroo-readiness:6f2e8968-3ff8-4a9d-ac85-71bbca369c33\\n' > strikethroo-readiness.txt ``` To go ahead, approve the write when prompted or allow it in your permission settings. I can then run it again and check that the file holds exactly the requested bytes, ending in a single newline. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Independent review (a general-purpose subagent on `git diff origin/main...HEAD`):
  - Acted on:
    - An empty meal's inspector was rebuilt when its ID changed. IDs are now aliased.
    - The Log followed a moved meal even after the user had selected something else.
    - A stale selection stayed behind a compact iPad list.
    - Empty-meal edits could land after a day change.
    - A today slot meal committed a stale time.
    - A mixed selection was treated as one meal by Copy and Log Again.
    - `entries(for:)` didn't drop entries without a meal.
  - Ignored:
    - A unit change commits at once. The plan says so.
    - Empty-meal edits can't be undone. They're UI state only, as before.
    - Edit Amount… and Edit Meal… have no menu-bar items. Listed as a follow-up.
- SwiftUI's `InspectorCommands` uses ⌃⌘I, not the plan's ⌥⌘I. The docs, task and test use ⌃⌘I.
- On the Mac, focus set straight away on double-click was lost. `focusesOnRequest` waits 300 ms first.
- On iPad, the app hung in UI tests for two reasons:
  - It reported the inspector's text focus. Reporting is now macOS-only.
  - It inserted the amount error as a new form row while the field had focus. The error now sits in the Amount row's label.
  - It decided inspector room from each section's own size classes. The column narrowed the section until its size class turned compact, which hid the column and widened the section again, so the tab view re-rendered forever (RecipeTests, on one VM's simulator). `RootView` now decides from the window's size classes and passes the result down as `inspectorAvailable`.
- CI's full macOS run found two regressions that the targeted VM runs had missed:
  - File > New Weight Entry didn't open its form. A sheet wrapped in the inspector didn't present when it was opened on appear. WeightView now applies the inspector itself, before its sheet.
  - Trends crashed on CI's runner (never on the VMs) in an endless constraint update. Its adaptive grid's minimum width depends on its width, and the inspector's split view, nested in the window's, kept resizing to match it. `sectionInspector` now gives the section a fixed minimum size (`frame(minWidth: 0, minHeight: 0)`).
  - Moving the Mac's Show/Hide Inspector button to `RootView`, once per window, was a first guess at the crash. It didn't fix it, but it's kept: a button per section moved about the toolbar.
- Tasks were executed inline by the orchestrator. Routing was disabled, and the resolver returned `native-default`.

### Necessary follow-ups
- Add Edit Amount… and Edit Meal… to the menu bar with shortcuts.
- Plan 29 can merge `InspectorNutrientRow` with Today's nutrient row.
- Plans 29, 30 and 31 fill the Today, Trends, Foods and Weight inspectors.
