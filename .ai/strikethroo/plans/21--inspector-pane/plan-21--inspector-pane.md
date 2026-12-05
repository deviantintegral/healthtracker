---
id: 21
summary: "Make the right-hand inspector useful on Mac and iPad: edit the selected Log entry in it, show where a Today number came from, and show a clicked day's details in Trends"
created: 2026-12-04
---

# Plan: One Inspector for Log, Today and Trends

## Original Work Order

> **#85 The right-hand sidebar on a mac (and ipad?) does nothing**
>
> I have an item selected but nothing shows up on the right. It's still "double click to edit". Instead, let's use the screen and not use a modal here.
>
> <img width="2235" height="1530" alt="image" src="https://github.com/user-attachments/assets/4787c9b2-739c-4fec-b922-3ada749a51d8" />

> **#87 On the Today view, allow selecting a table entry and then showing where that nutrient or other info came from in the right-hand info pane**
>
> (no body)

> **#92 Do something useful with the right-hand sidebar on the Trends view**
>
> Perhaps Daily details based on where you click?

Batch instruction: one consistent inspector design across Log, Today and Trends.

The screenshot in #85 was downloaded and viewed. It shows the macOS Log with "Apple, Gala, raw, with skin" selected in Breakfast and the inspector column open beside it, showing only "No Selection" under a `sidebar.trailing` icon.

## Plan Clarifications

The user wasn't available while this plan was written and authorized autonomous operation. Every row says where its answer came from. Rows marked **Open — needs user** are product decisions only the user can make; the plan follows the recommended default until the user says otherwise. The approval gate was skipped.

| Question | Answer |
| --- | --- |
| Which platforms get the inspector? | **Open — needs user**: recommended default: Mac and iPad in regular width, where there's a right-hand column. iPhone (and iPad in compact width, such as narrow Split View) keeps today's behaviour: tapping a Log entry opens the Edit Amount sheet, Today rows aren't tappable, and Trends keeps its in-card readout. All three issues talk about a right-hand pane, and on iPhone SwiftUI's inspector would become a sheet, which is what #85 asks to move away from. |
| What does the Log inspector let you edit? | **Open — needs user**: recommended default: the selected entry's amount (quantity and unit, the same choices as today's Edit Amount sheet), with its food name, meal, time and nutrients shown read-only. Edit Meal… (time, type, note) stays a sheet: meal headers aren't selectable (`LogView`'s `selection` holds entry IDs only), and #85 is about the selected entry. |
| When does an inspector edit save? | Assumption: as soon as the value is valid, with no Save button, as Mac inspectors do. Each committed change (end of typing, a unit change, a stepper step) is one undo step named "Change Amount" through the existing `ModelContext.edit(undoManager:)` and `FoodEntry.setAmount`. An invalid or empty quantity is shown as an error in the field and isn't saved. |
| What happens to double-click, Return and Edit Amount… on the Mac Log? | Assumption from #85 ("not use a modal here"): they show the inspector if it's hidden and move focus to its amount field. The `EntryAmountEditor` sheet is no longer shown on Mac or regular-width iPad. It stays for compact width only. |
| Does selecting something open a hidden inspector? | **Open — needs user**: recommended default: no. Selection only changes what the inspector shows. Instead, the inspector is shown by default in new windows on Mac and iPad (today it's hidden by default), and the user's Show/Hide choice is remembered per window as now. Double-click and Edit Amount… do open it, because they ask for editing. |
| What do Foods and Weight show? | **Open — needs user**: recommended default: they have no inspector. The Show/Hide Inspector button is hidden on those sections, and the window's choice is kept for when the user returns to Log, Today or Trends. Giving them inspectors is left for later issues. |
| What does the Today inspector show, and for which rows? | Assumption from #87 ("where that nutrient or other info came from"): every row is selectable. A nutrient row (and Food, which is energy) lists the day's entries that contributed, largest first, each with its meal, amount and share of the total. Entries that don't list the nutrient are listed separately, explaining the "≥". Active Energy says it comes from Apple Health and when it was last updated. Goal says which goal is in effect and since when, with a link to Settings. Remaining shows its sum: goal − food + Active Energy. |
| What does the Trends inspector show? | Assumption from #92 ("Daily details based on where you click"): clicking (Mac) or tapping (iPad) a day in any chart shows that day's details: the same Calories and Nutrients summary Today shows, for that day, plus its weight. On the 6-month and year ranges, where a chart point is a week, it shows that week's averages from `TrendReport` instead. With nothing clicked, it shows the latest day or week. Previous and Next buttons step through the range, so the keyboard and VoiceOver can reach every day without the pointer. |
| What happens to Trends' hover readout on the Mac? | Auto-resolved from `BucketSelection` in `TrendCards.swift`: hover keeps setting each card's own readout. A click sets the inspected day, shared by all three cards, shown with its own rule mark. Hover alone would change the inspector too fast to read. |
| Is there a keyboard shortcut for the inspector? | Assumption: yes, View > Show/Hide Inspector (⌥⌘I) from SwiftUI's built-in `InspectorCommands`, matching the Mac convention plan 02 adopted. No custom command code. |
| How many items can the Log inspector edit at once? | Assumption: one. With several entries selected, it shows how many are selected, and no fields. Bulk editing wasn't asked for. |
| Is backwards compatibility needed? | Auto-resolved: no data change. Nothing is added to the SwiftData schema, backups or Health sync. The only stored state is the existing per-window `inspectorShown` scene storage, whose default changes (see above). |
| Where does the "where it came from" logic live? | Auto-resolved from CLAUDE.md: the breakdown (contributions, shares, which entries lack a nutrient) is a pure function in HealthCore, tested on Linux. HealthStore's `DaySummary` gains the per-entry inputs it needs, since it already reads the day's entries. |
| What does `DaySummary` need to add for Today's inspector? (refinement) | Auto-resolved from `DaySummary.swift`, `DailyActivityStore.swift` and `SchemaV7.swift`: today it keeps only numbers. It also needs the per-entry inputs, the goal's start day (`CalorieGoal.effectiveDay`) and the activity record's `updatedAt`. All three come from records `load` already reads. |
| Where does Active Energy come from on the Mac? (refinement) | Auto-resolved from README and `project.yml`: the Mac build has no HealthKit; it gets `DailyActivity` from the iPhone through iCloud sync. So the inspector says "From Apple Health" and "Updated <time>" from `updatedAt`, without claiming the Mac read Health itself. |
| Do existing windows start showing the inspector? (refinement) | Auto-resolved from `RootView`: `inspectorShown` is `@SceneStorage`, so only windows with no stored value get the new default. A restored window that had it hidden stays hidden. No migration. |
| Does this overlap other plans and open PRs? | Auto-resolved, see Notes: PR #67 (plan 12) changes `RootView.swift` and `LogView.swift`; plan 22 changes `TodayView.swift`; plan 23 may change `EntryForm.swift`. |

## Executive Summary

The Mac window has an inspector column, added as a placeholder in plan 02, that always says "No Selection". iPad has none. Editing a Log entry still opens a modal sheet, and Today and Trends show numbers with no way to see behind them. This plan gives the inspector one job in every section that has one: **show the details of what's selected, and let you edit it where that makes sense.**

- **Log**: the selected entry's details and its amount, edited in place. No modal sheet on Mac or iPad.
- **Today**: select a row (Protein, Food, Active Energy, Goal…) to see where its number came from: which foods, how much each gave, and which foods don't list it.
- **Trends**: click a day on any chart to see that day's details. On weekly ranges, that week's averages.

Each section supplies its own inspector content, but they share one layout: a title naming the selection, a summary, then grouped details. They also share one empty state and one Show/Hide control. The calculation behind Today's breakdown goes in HealthCore with Linux tests. The rest is SwiftUI, verified only in CI and on a Mac. iPhone keeps its current sheets and in-card readouts.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Mac inspector always shows "No Selection" (`RootView.swift`). | The inspector shows the selection's details for Log, Today and Trends. | #85, #87, #92: the column takes space and does nothing. |
| iPad has no inspector. | iPad in regular width has the same inspector and toggle. | #85 asks "(and ipad?)"; one design across both. |
| Double-clicking a Log entry on Mac opens the `EntryAmountEditor` sheet. | It shows the inspector and focuses the amount field. Edits save in place, with undo. | #85: "not use a modal here". |
| Today's rows are plain text. | Each row can be selected, and the inspector explains it: contributing foods and shares, missing values, the goal's source, Active Energy's source, Remaining's sum. | #87. |
| Trends charts show a hover (Mac) or tap (iOS) readout inside each card. | Clicking a day shows its full details in the inspector. Hover readouts stay. | #92. |
| The inspector is hidden by default and shown for every section. | Shown by default in new windows, and only on sections that have one (Log, Today, Trends). | An empty column on Foods and Weight is the problem #85 reports. |

### Background

- `RootView` (macOS) wraps the `NavigationSplitView` in `.inspector(isPresented: $inspectorShown)` with a placeholder `ContentUnavailableView`, a toolbar toggle and `@SceneStorage("inspectorShown")`. On iOS, `RootView` is a `TabView` with `.sidebarAdaptable` style and a `NavigationStack` per tab. `SectionView` picks the section's view.
- `LogView`'s `DayMealsList` keeps a macOS `selection: Set<PersistentIdentifier>` of entry rows. Its `contextMenu(forSelectionType:primaryAction:)` opens `LogSheet.editEntry` on double-click. On iOS, rows are buttons that open the same sheet. `EntryAmountEditor` wraps `AmountForm` (in `EntryForm.swift`), which has the amount choices, the energy preview and a Save toolbar button.
- `TodayView` loads a `DaySummary` (HealthStore) and draws a `List` with a Calories section and a Nutrients section (`NutrientTotalRow`). `DaySummary` has the day's `DailyNutritionTotal` (totals plus the `incomplete` set), goal and Active Energy, but not the entries behind them.
- `TrendsView` / `TrendsContent` build a `TrendReport` (HealthCore) through `TrendLoader`. Each card in `TrendCards.swift` keeps its own `@State selection: TrendBucket?` through the `BucketSelection` modifier: hover on Mac, tap on iOS.
- `FoodForm` already uses `.inspector` on iOS for scan photos, and a plain side column on macOS because an inspector inside a sheet broke the form's safe area there. That issue doesn't apply to section-level inspectors, which aren't in sheets.

## Architectural Approach

```mermaid
flowchart LR
    Root["RootView<br/>inspectorShown (SceneStorage)<br/>toggle + ⌥⌘I"] --> Sec["SectionView"]
    Sec --> Log["LogView<br/>selected entry"]
    Sec --> Today["TodayView<br/>selected row"]
    Sec --> Trends["TrendsView<br/>inspected day/week"]
    Log --> I1["Entry inspector<br/>details + amount (edits in place)"]
    Today --> I2["Source inspector<br/>HealthCore breakdown"]
    Trends --> I3["Day inspector<br/>DaySummary for the day,<br/>or week averages"]
    I1 & I2 & I3 --> Shell["Shared InspectorPane layout<br/>title, summary, groups, empty state"]
```

### Inspector Shell

**Objective**: One inspector, owned by each section, with one layout and one Show/Hide control.

- Move `.inspector` from `RootView` into the sections that have content: Log, Today and Trends. Each applies it to its own content inside the detail `NavigationStack`. That's where it can see its own selection, and it's where SwiftUI puts a trailing column on both Mac and iPad. `RootView` keeps the per-window `inspectorShown` scene storage, now defaulting to shown, and passes it down through `SectionView` as a binding.
- Each section that has an inspector adds the Show/Hide Inspector toolbar button (the same label, icon and help text as today) to its own toolbar. Foods and Weight have none. On iOS, the button and the inspector appear only when the horizontal size class is regular. On iPad, `inspectorShown` is per-window scene storage too.
- Add SwiftUI's `InspectorCommands()` to the app's commands for View > Show/Hide Inspector (⌥⌘I).
- A small shared view (for example `InspectorPane` in a new `HealthTracker/Inspector/` folder) gives every inspector the same parts: a title for the selection, an optional summary line, grouped `LabeledContent` sections, and one empty state ("Nothing Selected" with a section-specific hint, such as "Select a food to see and change its amount."). Width uses `inspectorColumnWidth(min: 240, ideal: 300)`, in line with the existing scan-photos inspector.

### Log: Edit the Selected Entry in Place

**Objective**: Replace the Edit Amount modal on Mac and regular-width iPad with an inspector (#85).

- On iPad, `DayMealsList` gains the same single-entry `List` selection the Mac has, in regular width only. Compact width keeps the tap-to-sheet buttons.
- With one entry selected, the inspector shows its name (and brand), meal and time, the amount controls, and its nutrients as logged (the same nutrient formatting as Today). The amount controls reuse `AmountForm`'s choices and validation, split so the form body can run without its Save toolbar. An inspector edit calls `FoodEntry.setAmount` inside `ModelContext.edit(undoManager:)`, with the action name "Change Amount", when the value is committed and valid. Typing doesn't write on every keystroke.
- With several entries selected, it shows "N Entries Selected". With none, it shows the empty state.
- Double-click and Return (the list's `primaryAction`) and Edit Amount… show the inspector and focus the amount field instead of presenting `LogSheet.editEntry`. In compact width, `LogSheet.editEntry` and `EntryAmountEditor` stay as they are.
- If the selected entry is deleted (here, by undo, or by sync), the inspector falls back to its empty state. `selectedEntries` already filters out deleted models.

### Today: Where a Number Came From

**Objective**: Explain each Today row (#87).

- **HealthCore**: add a pure breakdown next to `DailyNutrition` in `Daily/`. Given a nutrient and the day's entries as value types (an ID, name, meal type, meal time, amount text and `LoggedNutrition`), it returns the contributing entries, largest first, each with its amount and share of the total. It also returns the entries that don't list the nutrient, or list it as incomplete (the "≥" cases), and the total, which must equal `DailyNutritionTotal`'s. Linux tests cover: several contributors, ties, an entry without the nutrient, an incomplete recipe portion, zero totals, and energy.
- **HealthStore**: `DaySummary.load` already reads the day's entries, goal and activity. It also keeps the entries' value-type inputs, the goal's start day and the activity's `updatedAt`, so Today doesn't query twice. HealthStore tests (macOS CI) check the inputs match the totals.
- **Today UI**: `TodayView`'s list gets single selection in regular width. Rows get stable selection tags (Goal, Food, Active Energy, Remaining, and one per nutrient). The inspector shows:
  - **A nutrient, or Food**: the total, then the contributing foods grouped by meal in time order, each with its amount and share. Then "Not listed by" with the foods missing it, and a sentence explaining why the total shows "≥".
  - **Active Energy**: the value, "From Apple Health", and when this device last received it (`DailyActivity.updatedAt`; on the Mac it arrives from the iPhone through iCloud sync), or the existing "No activity data" wording with the iOS Connect Apple Health prompt.
  - **Goal**: the goal in effect and the day it started (`CalorieGoal.effectiveFrom`), with the existing Set a Goal / Settings link.
  - **Remaining**: its sum, goal − food + Active Energy, each term with its value, matching `RemainingCalories.compute`.
- Selection is cleared when the day rolls over (Today's view is already rebuilt with `.id(today)`).

### Trends: Daily Details Where You Click

**Objective**: Show the clicked day's details (#92).

- `TrendsContent` owns one `inspectedBucket: TrendBucket?`, shared by the three cards. `BucketSelection` keeps hover (Mac) and tap (iOS) for each card's own readout. A click on Mac, or a tap on iPad in regular width, also sets `inspectedBucket`. Every card draws a distinct rule mark at the inspected bucket. The inspected bucket is cleared when the range changes (the content is already rebuilt per range).
- **Day buckets** (Week and Month ranges): the inspector loads `DaySummary` for that day and shows the same Calories and Nutrients groups as Today, read-only, plus that day's weight from `report.weight.selection(for:)`. A shared day-summary view is extracted from `TodayView` so both use the same rows and formatting.
- **Week buckets** (6 Months and Year): the inspector shows that week's values from `TrendReport` (average eaten and budget from `CaloriePoint`, macros from `MacroPoint`, weight from `WeightSelection`), titled "Week of …" as the cards already do.
- With nothing clicked, the inspector shows the latest bucket. Previous and Next buttons in the inspector step through `report.buckets`, so keyboard and VoiceOver users can reach any day without the pointer.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **`.inspector` placement inside `NavigationSplitView` / `TabView`**: an inspector attached inside the detail stack might not show as a full-height trailing column, or might push the toolbar around, on one platform.
    - **Mitigation**: check early on the Mac VM (`utm-mac-1`) and iPad simulator. If a section-level inspector misbehaves on Mac, keep `.inspector` on `RootView` and have sections publish their content up through a preference, keeping the same shared layout.
- **List selection on iPad outside edit mode**: single selection must not break swipe-to-delete or context menus.
    - **Mitigation**: enable it only in regular width, and keep the existing swipe and context-menu actions. iPad UI tests select, edit and delete an entry.
- **Live amount edits and undo**: saving while typing would make many undo steps and Health sync bumps.
    - **Mitigation**: save on commit (submit, focus loss, unit or stepper change) only, one `ModelContext.edit` per commit.
- **Mac hover versus click in Trends**: the chart overlay's hover handler might swallow clicks.
    - **Mitigation**: add a click handler to the same overlay. Cover it with a macOS UI test that clicks a chart and reads the inspector's title.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlapping edits**: PR #67 (plan 12) changes `RootView.swift` and `LogView.swift`; plan 22 changes `TodayView.swift`'s layout; plan 23 may change `EntryForm.swift`.
    - **Mitigation**: rebase on `main` before opening the PR. Keep the Today change to selection and the inspector, so plan 22's new top section fits around it.
- **UI tests that double-click to edit on Mac**: tests that expect the Edit Amount sheet on Mac or iPad break.
    - **Mitigation**: move them to the inspector flow, and keep one compact-width iPhone test for the sheet.
</details>

## Success Criteria

### Primary Success Criteria

1. On Mac and regular-width iPad, selecting one Log entry shows its details and amount in the inspector. Changing the amount there updates the Log and Today straight away, and Edit > Undo reverts it in one step. No sheet opens on double-click, Return or Edit Amount….
2. On Mac and regular-width iPad, selecting a Today nutrient row lists the foods that gave it with amounts and shares, adding up to the row's total, and names the foods that don't list it when the row shows "≥". Food, Active Energy, Goal and Remaining each explain their source.
3. On Mac and regular-width iPad, clicking a day in any Trends chart shows that day's Calories, Nutrients and weight in the inspector. On 6 Months and Year it shows that week's averages. Previous and Next reach every bucket without the pointer.
4. Foods and Weight show no inspector and no inspector button. ⌥⌘I and the toolbar button show and hide it on the other sections, and the choice is remembered per window.
5. iPhone behaviour is unchanged: tapping a Log entry opens the Edit Amount sheet, and Trends keeps its in-card readout.
6. `swift test` passes in `Packages/HealthCore` with the new breakdown tests. HealthStore tests and the UI tests pass in CI.
7. Screenshots of every inspector state below, on macOS and iPad, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the breakdown tests pass on Linux.
2. Push and confirm CI's HealthStore tests and macOS, iPhone and iPad UI test jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), on macOS and on iPad, in light mode, plus dark mode for the Log and Today inspectors, using realistic sample data (`-seed-quick-logging YES` for Log and Today; `-seed-trends YES` for Trends):
   - Log: one entry selected, with its amount; several selected; nothing selected; the amount field showing an invalid value.
   - Today: Protein selected (several contributors); a "≥" nutrient with "Not listed by"; Active Energy with and without data; Goal set and not set; Remaining.
   - Trends: a clicked day on Month; a clicked week on 6 Months; the default latest bucket; a day with nothing logged.
   - Foods and Weight with no inspector button; Mac and iPad with the inspector hidden.
4. Numbered screenshots record the multi-step flows (XCTest can't screen-record under `xcodebuild test`, as earlier plans found): select an entry → change its amount → undo; click a Trends day → Next → Previous. Make a video from them for the PR.
5. A UI test checks the Log edit: change an entry's amount in the inspector, confirm the row's energy and Today's Food total change, undo, and confirm both return.
6. A UI test on iPhone confirms tapping a Log entry still opens the Edit Amount sheet.
7. Look at each downloaded screenshot and check it against Demo Readiness: no truncation with long food names, locale number and unit formatting, VoiceOver labels on Previous and Next and the amount field.
8. Before pushing, check the inspector placement on the `utm-mac-1` Mac VM and say in the PR which items only CI or a real Mac verified.

## Documentation

- README.md: the app overview (the shell paragraph and the Mac Log selection bullet) and the Trends section get one sentence each: on Mac and iPad the inspector edits the selected Log entry, explains a selected Today row, and shows a clicked Trends day. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `inspector`, `List` selection and focus on macOS and iPadOS; Swift Charts overlays; SwiftData undo through the existing `ModelContext.edit`; XCUITest on macOS and iPad.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), `xcodegen`, Swift on Linux for HealthCore. No new dependencies.

## Integration Strategy

The change is confined to the app target, one HealthCore file plus tests, and `DaySummary` in HealthStore. No schema, backup, Health sync or Siri change. `DaySummary`'s new field is additive, and its existing users (Siri in `HealthIntents`) ignore it.

## Notes

- **Plan 22 (today-summary-logging, #88 and #84)** also changes `TodayView`. Either order works. Implement plan 22 first if possible: its larger top section replaces the Calories section's top rows, and this plan's Today row tags should cover whatever Calories rows remain plus the new summary values (Calories Remaining and Active Energy explain themselves the same way). If plan 22 adds meals to Today, selecting a logged entry there should use the Log's entry inspector, not a second design.
- **Plan 23 (add-food-dialog, #86)** may reshape `EntryForm.swift`. This plan only extracts `AmountForm`'s body from its Save toolbar, so the conflict is small. Rebase whichever merges second.
- **PR #67 (plan 12, logging reminders)** changes `RootView.swift` (routing) and `LogView.swift`. Rebase on it if it merges first.
- **Plan 24 (ui-text-review, #82)** may reword the inspector's strings. Write them plainly and in the existing style so that review has little to change.
- Not in scope: inspectors for Foods and Weight, a "Show in Log" jump from Trends, editing meals in the inspector, bulk amount edits, and any iPhone change.

## Change Log

- 2026-12-04: Plan created by an autonomous subagent; the user wasn't available, so clarifications are marked Auto-resolved, Assumption or Open — needs user, and the approval gate was skipped.
- 2026-12-04: Refined autonomously (st-refine-plan): named what `DaySummary` must add (goal start day, activity `updatedAt`), fixed the Active Energy wording for the Mac (synced from the iPhone), noted that restored windows keep their stored inspector state, trimmed the multi-selection total (YAGNI), and made the README update specific.
