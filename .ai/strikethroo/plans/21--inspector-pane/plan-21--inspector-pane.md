---
id: 21
summary: "Make the right-hand inspector useful on Mac and iPad in every section: edit the selected Log entry or meal, show where a Today number came from, show a clicked Trends day, show a food's details, and edit a weight"
created: 2026-12-04
---

# Plan: One Inspector for Every Section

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

User's answers (2026-12-04), which widen the scope beyond the three issues: the Log inspector also edits meals (meal headers become selectable), and Foods and Weight get inspectors too, consistent with the Log design, kept minimal, and respecting read-only Health-origin weights.

## Plan Clarifications

The plan was first written autonomously. On 2026-12-04 the user answered the four rows that were **Open — needs user** (marked "User:"); two answers widened the scope. The other rows say where their answer came from: auto-resolved from the code, or an assumption with its reason. Rows marked "(new)" were opened by the wider scope.

| Question | Answer |
| --- | --- |
| Which platforms get the inspector? | User: Mac and iPad in regular width, where there's a right-hand column. iPhone (and iPad in compact width, such as narrow Split View) keeps today's behaviour: tapping a Log entry opens the Edit Amount sheet, Edit Meal… and Weight's Edit… open their sheets, Today rows aren't tappable, and Trends keeps its in-card readout. |
| What does the Log inspector let you edit? | User: the selected entry's amount **and** meals. Meal headers become selectable, and with a meal selected the inspector edits its time, type and note, which is what Edit Meal… does today. With an entry selected it edits the amount (quantity and unit, the same choices as the Edit Amount sheet), with the food name, meal, time and nutrients shown read-only. |
| How do entry and meal selection share `LogView`'s `selection`? (new) | Auto-resolved from `LogView.swift`: `selection` is a `Set<PersistentIdentifier>` of entry rows, and empty meals (`EmptyMeal`) have no persistent ID. It becomes a set of a small `LogSelection` enum: `.entry(PersistentIdentifier)` or `.meal(LogMeal.ID)`, which covers saved and empty meals. `selectedEntries`, `contextMenu(forSelectionType:)`, ⌫ and Favourites keep acting on the entries in the selection only; ⌫ never deletes a selected meal (Delete Meal… keeps its confirmation). Copy Meal and Log Meal Again also use a selected saved meal. |
| How does a meal header become selectable? (new) | Assumption: SwiftUI `List` section headers can't be selected on macOS. In regular width, the header's content (type · time, energy, Meal Actions menu) moves into the section's first row, tagged `.meal(id)` and styled like a header, so arrow keys, VoiceOver and the native highlight work. Compact width keeps the section header. If the row can't be made to look like a header on both platforms, the fallback is to keep the header and set `selection = [.meal(id)]` from a tap on it, with a drawn highlight. Existing identifiers (`meal-header`, `meal-actions-<type>`, `empty-meal-<type>`) stay on the same content. |
| Does the Edit Meal… sheet stay in regular width? (new) | Auto-resolved from `MealForm.swift` and the Edit Amount answer: no. In regular width, Edit Meal… (header menu, for saved and empty meals) selects the meal, shows the inspector and focuses its Time field, as Edit Amount… does for entries. `MealForm` stays for New Meal everywhere, and for Edit Meal… in compact width. |
| How do meal edits save? (new) | Assumption, matching entries: each committed change is one undo step named "Edit Meal" through `ModelContext.edit(undoManager:)`. A type pick commits at once. Time and Note commit when the field is submitted or loses focus, because `Meal.setTimestamp` bumps every entry's Health sync version, and per-keystroke saves would flood undo and sync. An empty meal's edits go through the existing `update(_:with:)` (UI state only, no undo, as today). A `.slot` empty meal becomes an `.added` one with a new ID, so the selection moves to the new ID. |
| What if a meal's new time is on another day? (new) | Assumption: the saved meal's inspector has the same date-and-time picker as the sheet, so a meal can still be moved to another day. The Log then follows it to that day and keeps it selected (the `onChange(of: day)` reset skips this case). An empty meal stays on its day, as in `MealForm` now. |
| When does an inspector edit save? | Assumption: as soon as the value is valid, with no Save button, as Mac inspectors do. Each committed change (end of typing, a unit change, a stepper step) is one undo step, named "Change Amount" for an entry, through the existing `ModelContext.edit(undoManager:)` and `FoodEntry.setAmount`. An invalid or empty quantity is shown as an error in the field and isn't saved. The same rule applies to meals (above) and weights (below). |
| What happens to double-click, Return and Edit Amount… on the Mac Log? | Assumption from #85 ("not use a modal here"): they show the inspector if it's hidden and move focus to its amount field (for a meal, its Time field). The `EntryAmountEditor` sheet is no longer shown on Mac or regular-width iPad. It stays for compact width only. |
| Does selecting something open a hidden inspector? | User: no. Selection only changes what the inspector shows. The inspector is shown by default in new windows on Mac and iPad (today it's hidden by default), and the user's Show/Hide choice is remembered per window. Double-click and Edit Amount… (and Edit Meal…, and Weight's Edit…) do open it, because they ask for editing. |
| What do Foods and Weight show? | User: both get inspectors in this plan, consistent with the Log design and kept minimal. Foods shows the selected food's details; Weight shows the selected weight's details and edits it, respecting read-only Health-origin weights. Every section now has the Show/Hide Inspector button. |
| Does Foods edit in the inspector? (new) | Assumption: no. It shows details and an **Edit…** button that opens today's `FoodForm` or `RecipeEditor` sheet. Editing a food doesn't match the Log's per-field pattern: `FoodForm` edits a whole `FoodDraft` with label validation and scan photos, saving it recalculates every recipe that uses the food (`RecipeStore.foodDidChange`) in one undo step, and `RecipeEditor` validates the ingredient list as a whole and blocks Save while an amount can't convert. Per-field saves would recalculate recipes on every commit and split one edit into many undo steps, and plans 17, 18 and 19 also change the recipe editor. So double-click and Edit… in Foods keep opening the sheet. |
| What does the Foods inspector show? (new) | Assumption, kept minimal: for one of the user's foods, its photo (`thumbnailData`), name, brand, favourite state, label basis and serving sizes, nutrients per label basis (the same rows and formatting as `ReferenceFoodDetail`), how often it was logged (`Food.loggedDescription`), and for a recipe its servings and ingredient list. Then the Edit… button. For a reference food (shown while searching), the content of `ReferenceFoodDetail` with its Add to My Foods button, so Show Details… no longer needs a sheet in regular width. Several selected: "N Foods Selected" (Merge Foods… stays in the menu and toolbar). |
| What does the Weight inspector show and edit? (new) | Assumption, matching the Log: for an app-origin weight, the value (in the display unit), time and note, edited in place with the Log's commit rule. Each commit is one undo step named "Change Weight" through `WeightEntry.update`, which bumps its Health sync version. For a Health-origin weight (`origin == .health`), the same fields read-only, plus "From <source>" and a sentence that it can be changed or deleted in the Health app. Double-click and Edit… show the inspector and focus the value field instead of opening `WeightForm`, which stays for New Weight Entry everywhere and for Edit… in compact width. Several selected: "N Weights Selected". |
| What does the Today inspector show, and for which rows? | Assumption from #87 ("where that nutrient or other info came from"): every row is selectable. A nutrient row (and Food, which is energy) lists the day's entries that contributed, largest first, each with its meal, amount and share of the total. Entries that don't list the nutrient are listed separately, explaining the "≥". Active Energy says it comes from Apple Health and when it was last updated. Goal says which goal is in effect and since when, with a link to Settings. Remaining shows its sum: goal − food + Active Energy. |
| What does the Trends inspector show? | Assumption from #92 ("Daily details based on where you click"): clicking (Mac) or tapping (iPad) a day in any chart shows that day's details: the same Calories and Nutrients summary Today shows, for that day, plus its weight. On the 6-month and year ranges, where a chart point is a week, it shows that week's averages from `TrendReport` instead. With nothing clicked, it shows the latest day or week. Previous and Next buttons step through the range, so the keyboard and VoiceOver can reach every day without the pointer. |
| What happens to Trends' hover readout on the Mac? | Auto-resolved from `BucketSelection` in `TrendCards.swift`: hover keeps setting each card's own readout. A click sets the inspected day, shared by all three cards, shown with its own rule mark. Hover alone would change the inspector too fast to read. |
| Is there a keyboard shortcut for the inspector? | Assumption: yes, View > Show/Hide Inspector (⌥⌘I) from SwiftUI's built-in `InspectorCommands`, matching the Mac convention plan 02 adopted. No custom command code. |
| How many items can an inspector edit at once? | Assumption: one. With several items selected (entries, meals, a mix of the two, foods or weights), it shows how many are selected, and no fields. Bulk editing wasn't asked for. |
| Is backwards compatibility needed? | Auto-resolved: no data change. Nothing is added to the SwiftData schema, backups or Health sync. Meal, entry and weight edits use the existing model methods. The only stored state is per-window scene storage for the inspector (`inspectorShown`, whose default changes, plus the same key on iPad). |
| Where does the "where it came from" logic live? | Auto-resolved from CLAUDE.md: the breakdown (contributions, shares, which entries lack a nutrient) is a pure function in HealthCore, tested on Linux. HealthStore's `DaySummary` gains the per-entry inputs it needs, since it already reads the day's entries. |
| What does `DaySummary` need to add for Today's inspector? (refinement) | Auto-resolved from `DaySummary.swift`, `DailyActivityStore.swift` and `SchemaV7.swift`: today it keeps only numbers. It also needs the per-entry inputs, the goal's start day (`CalorieGoal.effectiveDay`) and the activity record's `updatedAt`. All three come from records `load` already reads. |
| Where does Active Energy come from on the Mac? (refinement) | Auto-resolved from README and `project.yml`: the Mac build has no HealthKit; it gets `DailyActivity` from the iPhone through iCloud sync. So the inspector says "From Apple Health" and "Updated <time>" from `updatedAt`, without claiming the Mac read Health itself. The same wording rule applies to Health-origin weights on the Mac. |
| Do existing windows start showing the inspector? (refinement) | Auto-resolved from `RootView`: `inspectorShown` is `@SceneStorage`, so only windows with no stored value get the new default. A restored window that had it hidden stays hidden. No migration. |
| Does this overlap other plans and open PRs? | Auto-resolved, see Notes: PR #67 (plan 12) changes `RootView.swift` and `LogView.swift`; plan 22 changes `TodayView.swift`; plan 23 changes `EntryForm.swift`, where `AmountForm` lives; plans 17 and 18 change `FoodRow` and the recipe editor, and the Foods inspector should show what they add if they land first. |

## Executive Summary

The Mac window has an inspector column, added as a placeholder in plan 02, that always says "No Selection". iPad has none. Editing a Log entry or meal still opens a modal sheet, Foods and Weight hide their details behind sheets, and Today and Trends show numbers with no way to see behind them. This plan gives the inspector one job in every section, on Mac and on iPad in regular width: **show the details of what's selected, and let you edit it where that makes sense.**

- **Log**: select an entry to edit its amount, or a meal header to edit the meal's time, type and note, in place. No modal sheet on Mac or iPad.
- **Today**: select a row (Protein, Food, Active Energy, Goal…) to see where its number came from: which foods, how much each gave, and which foods don't list it.
- **Trends**: click a day on any chart to see that day's details. On weekly ranges, that week's averages.
- **Foods**: the selected food's or recipe's details, with an Edit… button for the existing editor.
- **Weight**: the selected weight's details, edited in place, or read-only with its source for a weight from Apple Health.

Each section supplies its own inspector content, but they share one layout (a title naming the selection, a summary, then grouped details), one empty state, one multiple-selection state, one Show/Hide control and one rule for saving edits. The calculation behind Today's breakdown goes in HealthCore with Linux tests. The rest is SwiftUI, verified only in CI and on a Mac. iPhone and compact iPad keep their current sheets and in-card readouts.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Mac inspector always shows "No Selection" (`RootView.swift`). | The inspector shows the selection's details in every section. | #85, #87, #92: the column takes space and does nothing. |
| iPad has no inspector. | iPad in regular width has the same inspector and toggle. | #85 asks "(and ipad?)"; user's answer: Mac and regular-width iPad. |
| Double-clicking a Log entry on Mac opens the `EntryAmountEditor` sheet. | It shows the inspector and focuses the amount field. Edits save in place, with undo. | #85: "not use a modal here". |
| Meal headers aren't selectable; Edit Meal… opens `MealForm` as a sheet. | Meal headers are selectable in regular width; the inspector edits the meal's time, type and note, and Edit Meal… opens it. | User's answer. |
| Today's rows are plain text. | Each row can be selected, and the inspector explains it: contributing foods and shares, missing values, the goal's source, Active Energy's source, Remaining's sum. | #87. |
| Trends charts show a hover (Mac) or tap (iOS) readout inside each card. | Clicking a day shows its full details in the inspector. Hover readouts stay. | #92. |
| A food's details are only in its editor sheet; a reference food's are in a Show Details… sheet. | The inspector shows the selected food's or reference food's details; Edit… opens the editor sheet. | User's answer. |
| Weight's Edit… and double-click open `WeightForm` as a sheet. | The inspector shows and edits an app-origin weight in place; a Health weight is shown read-only with its source. | User's answer. |
| The inspector is hidden by default. | Shown by default in new windows on Mac and iPad. | User's answer: selection doesn't open a hidden inspector, so it starts visible. |

### Background

- `RootView` (macOS) wraps the `NavigationSplitView` in `.inspector(isPresented: $inspectorShown)` with a placeholder `ContentUnavailableView`, a toolbar toggle and `@SceneStorage("inspectorShown")`. On iOS, `RootView` is a `TabView` with `.sidebarAdaptable` style and a `NavigationStack` per tab. `SectionView` picks the section's view.
- `LogView` keeps a macOS `selection: Set<PersistentIdentifier>` of entry rows ("Meal headers aren't selectable"). `DayMealsList`'s `contextMenu(forSelectionType:primaryAction:)` opens `LogSheet.editEntry` on double-click. On iOS, rows are buttons that open the same sheet. `EntryAmountEditor` wraps `AmountForm` (in `EntryForm.swift`), which has the amount choices, the energy preview and a Save toolbar button. Saved meals are `MealSection`s whose header holds the type · time, energy and a Meal Actions menu (Edit Meal…, Log Meal Again Today, Copy Meal, Delete Meal…). Empty meals (`EmptyMeal`, `.slot` or `.added`, not stored) are `EmptyMealSection`s whose only action is Edit Meal…. `MealForm` edits a saved meal through `Meal.setTimestamp` (which bumps entries' Health sync versions), `mealType` and `note`, or hands an `EmptyMeal`'s draft back.
- `TodayView` loads a `DaySummary` (HealthStore) and draws a `List` with a Calories section and a Nutrients section (`NutrientTotalRow`). `DaySummary` has the day's `DailyNutritionTotal` (totals plus the `incomplete` set), goal and Active Energy, but not the entries behind them.
- `TrendsView` / `TrendsContent` build a `TrendReport` (HealthCore) through `TrendLoader`. Each card in `TrendCards.swift` keeps its own `@State selection: TrendBucket?` through the `BucketSelection` modifier: hover on Mac, tap on iOS.
- `FoodsView` has a `List(selection:)` of `FoodListItem` (`.food(PersistentIdentifier)` or `.reference(String)`) on both platforms (iOS only in edit mode). Double-click opens `FoodForm` / `RecipeEditor` or the `ReferenceFoodDetail` sheet.
- `WeightView` has a `List(selection:)` of weights. Double-click and Edit… open `WeightForm` for app-origin weights only; Health-origin weights (`origin == .health`) are read-only and show "From <source>".
- `FoodForm` already uses `.inspector` on iOS for scan photos, and a plain side column on macOS because an inspector inside a sheet broke the form's safe area there. That issue doesn't apply to section-level inspectors, which aren't in sheets.

## Architectural Approach

```mermaid
flowchart LR
    Root["RootView<br/>inspectorShown (SceneStorage, default shown)<br/>InspectorCommands ⌥⌘I"] --> Sec["SectionView"]
    Sec --> Log["LogView<br/>selected entry or meal"]
    Sec --> Today["TodayView<br/>selected row"]
    Sec --> Trends["TrendsView<br/>inspected day/week"]
    Sec --> Foods["FoodsView<br/>selected food"]
    Sec --> Weight["WeightView<br/>selected weight"]
    Log --> I1["Entry: amount (edits in place)<br/>Meal: time, type, note (edits in place)"]
    Today --> I2["Source inspector<br/>HealthCore breakdown"]
    Trends --> I3["Day inspector<br/>DaySummary, or week averages"]
    Foods --> I4["Food details<br/>Edit… opens existing sheet"]
    Weight --> I5["Weight: value, time, note<br/>read-only if from Health"]
    I1 & I2 & I3 & I4 & I5 --> Shell["Shared InspectorPane layout<br/>title, summary, groups,<br/>empty and multiple-selection states"]
```

### Inspector Shell

**Objective**: One inspector, owned by each section, with one layout, one Show/Hide control and one save rule.

- Move `.inspector` from `RootView` into the sections. Each applies it to its own content inside the detail `NavigationStack`. That's where it can see its own selection, and it's where SwiftUI puts a trailing column on both Mac and iPad. `RootView` keeps the per-window `inspectorShown` scene storage, now defaulting to shown and added on iOS too, and passes it down through `SectionView` as a binding.
- Each section adds the Show/Hide Inspector toolbar button (the same label, icon and help text as today) to its own toolbar. On iOS, the button and the inspector appear only when the horizontal size class is regular.
- Add SwiftUI's `InspectorCommands()` to the app's commands for View > Show/Hide Inspector (⌥⌘I).
- A small shared view (for example `InspectorPane` in a new `HealthTracker/Inspector/` folder) gives every inspector the same parts: a title for the selection, an optional summary line, grouped `LabeledContent` sections, one empty state ("Nothing Selected" with a section-specific hint, such as "Select a food to see and change its amount."), and one "N … Selected" state. Width uses `inspectorColumnWidth(min: 240, ideal: 300)`, in line with the existing scan-photos inspector.
- **Save rule** for editable fields (Log entry, Log meal, Weight): no Save button. A picker or stepper change commits at once; a text, number or date field commits on submit or focus loss, and only when valid (an invalid value shows an error in the field and isn't saved). Each commit is one `ModelContext.edit(undoManager:)` with a named undo action. A small shared helper for "commit on submit or focus loss" keeps the three editors consistent.
- An "open for editing" request (double-click, Return, Edit Amount…, Edit Meal…, Weight's Edit…) sets `inspectorShown = true` and moves focus to the first field through `@FocusState`. In compact width the same actions present today's sheets.

### Log: Edit the Selected Entry or Meal in Place

**Objective**: Replace the Edit Amount and Edit Meal modals on Mac and regular-width iPad with the inspector (#85 and the user's answer).

- **Selection**: `selection` becomes `Set<LogSelection>`, where `LogSelection` is `.entry(PersistentIdentifier)` or `.meal(LogMeal.ID)`. Entry rows are tagged `.entry`; in regular width, each section's first row is its meal header, tagged `.meal` (see Plan Clarifications for the fallback). On iPad, `DayMealsList` gains the same `List(selection:)` in regular width only; compact width keeps the tap-to-sheet buttons and section headers. `selectedEntries` reads only the `.entry` members; `selectedMeal` prefers a selected saved meal, else the entries' single meal, as now. ⌫ and Delete act on entries only.
- **One entry selected**: the inspector shows its name (and brand), meal and time, the amount controls, and its nutrients as logged (the same nutrient formatting as Today). The amount controls reuse `AmountForm`'s choices and validation, split so the form body can run without its Save toolbar. A committed, valid change calls `FoodEntry.setAmount` with the undo name "Change Amount".
- **One meal selected**: the inspector shows the meal's type · time, its entry count and energy, and the Time picker, Meal type picker and Note field `MealForm` has, reusing its fields (split from its Save/Cancel toolbar as with `AmountForm`). A saved meal's commit runs `meal.setTimestamp`, `mealType` and `note` in one edit named "Edit Meal". An empty meal's commit calls `update(_:with:)`, and the selection follows its new ID. If a saved meal's new time is on another day, the Log moves to that day and keeps the meal selected.
- **Several selected** (any mix): "N Items Selected". **None**: the empty state.
- Double-click and Return (the list's `primaryAction`) and Edit Amount… / Edit Meal… open the inspector and focus its first field instead of presenting `LogSheet.editEntry` / `.editMeal` / `.editEmptyMeal`. In compact width those sheets stay as they are. New Meal keeps `MealForm` everywhere.
- If the selected entry or meal is deleted (here, by undo, or by sync), the inspector falls back to its empty state. `selectedEntries` already filters out deleted models; meals get the same filter.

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

### Foods: The Selected Food's Details

**Objective**: Show what a food is without opening its editor (user's answer), kept minimal.

- On iPad in regular width, the Foods list gets single selection outside edit mode, as the Log does; edit mode keeps multiple selection for Merge.
- **One of the user's foods**: photo, name, brand, favourite state, label basis and serving sizes, nutrients per label basis, and `loggedDescription`. A recipe adds its servings and ingredient list (name and amount per row). An **Edit…** button presents the existing `FoodSheet.edit(food)` sheet; double-click does the same, as now.
- **A reference food**: `ReferenceFoodDetail`'s content (source, nutrition per 100 g) with Add to My Foods, extracted from its `NavigationStack` and toolbar so the sheet and the inspector share it. In regular width, double-click and Show Details… show the inspector instead of the sheet; compact width keeps the sheet.
- **Several selected**: "N Foods Selected". **None**: the empty state.
- If plan 17 or 18 lands first, the inspector also shows the stale-ingredient warning or the recipe's photo and rating, reusing their row code. Otherwise those plans add it (see Notes).

### Weight: The Selected Weight's Details

**Objective**: Show and edit a weight in place, respecting Health-origin weights (user's answer).

- On iPad in regular width, the Weight list's existing `List(selection:)` drives the inspector, as on the Mac.
- **An app-origin weight**: Weight (a `NumberField` in the display unit), Time and Note, saved with the shared save rule through `WeightEntry.update(kilograms:timestamp:note:)` with the undo name "Change Weight". A value ≤ 0 isn't saved, as in `WeightForm`. The weight list re-sorts after a time change, and the selection stays on the weight.
- **A Health-origin weight**: the same values as read-only text, "From <source>" (`healthSourceName`, or "Apple Health"), and "To change or delete this weight, use the Health app." No fields can be edited, and Edit… stays unavailable as now.
- Double-click and Edit… open the inspector and focus the value field in regular width; compact width keeps `WeightForm`. New Weight Entry keeps `WeightForm` everywhere.
- **Several selected**: "N Weights Selected". **None**: the empty state.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **`.inspector` placement inside `NavigationSplitView` / `TabView`**: an inspector attached inside the detail stack might not show as a full-height trailing column, or might push the toolbar around, on one platform.
    - **Mitigation**: check early on the Mac VM (`utm-mac-1`) and iPad simulator. If a section-level inspector misbehaves on Mac, keep `.inspector` on `RootView` and have sections publish their content up through a preference, keeping the same shared layout.
- **Selectable meal headers**: moving the header into a row may look wrong, break the section's sticky header on iPad, or change how existing UI tests find `meal-header`.
    - **Mitigation**: compact width keeps the section header. Try the row on `utm-mac-1` first; if it doesn't look like a header, use the tap-on-header fallback in Plan Clarifications. Keep the existing identifiers on the same content.
- **List selection on iPad outside edit mode** (Log, Today, Foods, Weight): single selection must not break swipe actions, context menus or Foods' edit-mode multiple selection.
    - **Mitigation**: enable it only in regular width and outside edit mode, and keep the existing swipe and context-menu actions. iPad UI tests select, edit and delete.
- **Live edits, undo and Health sync**: saving while typing would make many undo steps and Health sync bumps. A meal time change bumps every entry in the meal; a weight change bumps the weight.
    - **Mitigation**: the shared save rule: commit on submit, focus loss, or a picker or stepper change only, one `ModelContext.edit` per commit.
- **Selection lost by an edit**: a meal type or time change reorders the Log, a meal moved to another day leaves it, an empty meal's ID changes, and a weight's time change re-sorts the list.
    - **Mitigation**: the edit updates the selection (and the Log's day) itself, and UI tests check the inspector still shows the item after each of these edits.
- **Mac hover versus click in Trends**: the chart overlay's hover handler might swallow clicks.
    - **Mitigation**: add a click handler to the same overlay. Cover it with a macOS UI test that clicks a chart and reads the inspector's title.
</details>

<details>
<summary>Implementation Risks</summary>

- **Size**: the user's answers roughly double the plan (meal editing, Foods and Weight).
    - **Mitigation**: build the shell and Log first, since every other section reuses its layout and save rule; then Today, Trends, Foods and Weight. Each lands with its own UI tests and screenshots.
- **Overlapping edits**: PR #67 (plan 12) changes `RootView.swift` and `LogView.swift`; plan 22 changes `TodayView.swift`'s layout; plan 23 changes `EntryForm.swift`; plans 17 and 18 change `FoodsView.swift`'s `FoodRow` and the recipe editor.
    - **Mitigation**: rebase on `main` before opening the PR. Keep the Today change to selection and the inspector, so plan 22's new top section fits around it. The Foods inspector doesn't change `FoodRow` or the recipe editor.
- **UI tests that double-click to edit on Mac**: tests that expect the Edit Amount, Edit Meal or Edit Weight sheet on Mac or iPad break (for example `EmptyMealsTests`' Edit Meal… screenshot).
    - **Mitigation**: move them to the inspector flow, and keep compact-width iPhone tests for the sheets.
</details>

## Success Criteria

### Primary Success Criteria

1. On Mac and regular-width iPad, selecting one Log entry shows its details and amount in the inspector. Changing the amount there updates the Log and Today straight away, and Edit > Undo reverts it in one step. No sheet opens on double-click, Return or Edit Amount….
2. On Mac and regular-width iPad, a Log meal header (saved or empty) can be selected, and the inspector edits its time, type and note. Each committed change updates the Log and is one undo step; Edit Meal… opens the inspector instead of a sheet; a meal moved to another day stays selected on that day.
3. On Mac and regular-width iPad, selecting a Today nutrient row lists the foods that gave it with amounts and shares, adding up to the row's total, and names the foods that don't list it when the row shows "≥". Food, Active Energy, Goal and Remaining each explain their source.
4. On Mac and regular-width iPad, clicking a day in any Trends chart shows that day's Calories, Nutrients and weight in the inspector. On 6 Months and Year it shows that week's averages. Previous and Next reach every bucket without the pointer.
5. On Mac and regular-width iPad, selecting a food shows its details (a recipe also its ingredients), and Edit… opens the existing editor. Selecting a reference food shows its details with Add to My Foods.
6. On Mac and regular-width iPad, selecting an app-origin weight lets the inspector change its value, time and note, each one undo step. A Health-origin weight shows its values and source read-only, with no editable field.
7. Every section has the Show/Hide Inspector button; ⌥⌘I and the button show and hide it, new windows show it, and the choice is remembered per window. Selecting something never opens a hidden inspector; the "open for editing" actions do.
8. iPhone and compact-width iPad behaviour is unchanged: tapping a Log entry opens the Edit Amount sheet, Edit Meal… and Weight's Edit… open their sheets, and Trends keeps its in-card readout.
9. `swift test` passes in `Packages/HealthCore` with the new breakdown tests. HealthStore tests and the UI tests pass in CI.
10. Screenshots of every inspector state below, on macOS and iPad, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the breakdown tests pass on Linux.
2. Push and confirm CI's HealthStore tests and macOS, iPhone and iPad UI test jobs pass.
3. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact), on macOS and on iPad, in light mode, plus dark mode for the Log and Today inspectors, using realistic sample data (`-seed-quick-logging YES` for Log and Today; `-seed-empty-meals YES` for empty meals; `-seed-recipes YES` for Foods; `-seed-trends YES` for Trends and Weight):
   - Log: one entry selected, with its amount; a saved meal selected; an empty meal selected; several selected; nothing selected; the amount field showing an invalid value.
   - Today: Protein selected (several contributors); a "≥" nutrient with "Not listed by"; Active Energy with and without data; Goal set and not set; Remaining.
   - Trends: a clicked day on Month; a clicked week on 6 Months; the default latest bucket; a day with nothing logged.
   - Foods: a food with a photo; a recipe with ingredients; a reference food while searching; several selected; nothing selected.
   - Weight: an app-origin weight; a Health-origin weight (on iPad through the existing Health stub `HealthUITests` uses; on the Mac, one Health-origin weight added to the `-seed-trends` data); several selected.
   - Mac and iPad with the inspector hidden.
4. Numbered screenshots record the multi-step flows (XCTest can't screen-record under `xcodebuild test`, as earlier plans found): select an entry → change its amount → undo; select a meal → change its type → undo; select a weight → change it → undo; click a Trends day → Next → Previous. Make a video from them for the PR.
5. UI tests check the edits: change an entry's amount in the inspector, confirm the row's energy and Today's Food total change, undo, and confirm both return; change a meal's type and confirm it moves and stays selected; change a weight and confirm the row changes; confirm a Health-origin weight has no editable field.
6. UI tests on iPhone confirm tapping a Log entry still opens the Edit Amount sheet and Edit Meal… still opens its sheet.
7. Look at each downloaded screenshot and check it against Demo Readiness: no truncation with long food names, locale number and unit formatting, VoiceOver labels on Previous and Next and on every editable field.
8. Before pushing, check the inspector placement and the selectable meal header on the `utm-mac-1` Mac VM, and say in the PR which items only CI or a real Mac verified.

## Documentation

- README.md: the app overview (the shell paragraph and the Mac Log selection bullet), and the Foods, Weight and Trends sections, get one sentence each: on Mac and iPad the inspector edits the selected Log entry or meal, explains a selected Today row, shows a clicked Trends day, shows a selected food, and edits a selected weight. No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `inspector`, `List` selection and focus on macOS and iPadOS; Swift Charts overlays; SwiftData undo through the existing `ModelContext.edit`; XCUITest on macOS and iPad.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), `xcodegen`, Swift on Linux for HealthCore. No new dependencies.

## Integration Strategy

The change is confined to the app target, one HealthCore file plus tests, and `DaySummary` in HealthStore. No schema, backup, Health sync or Siri change: meal, entry and weight edits use the existing `Meal.setTimestamp`, `FoodEntry.setAmount` and `WeightEntry.update`, which already bump Health sync versions. `DaySummary`'s new field is additive, and its existing users (Siri in `HealthIntents`) ignore it. The UI test seed gains one Health-origin weight in `-seed-trends`.

## Notes

- **Plan 22 (today-summary-logging, #88 and #84)** also changes `TodayView`. Either order works. Implement plan 22 first if possible: its larger top section replaces the Calories section's top rows, and this plan's Today row tags should cover whatever Calories rows remain plus the new summary values (Calories Remaining and Active Energy explain themselves the same way). If plan 22 adds meals to Today, selecting a logged entry there should use the Log's entry inspector, not a second design.
- **Plan 23 (add-food-dialog, #86)** changes `EntryForm`'s toolbar and overlays. This plan only extracts `AmountForm`'s body from its Save toolbar, in the same file, so the conflict is small. Rebase whichever merges second.
- **Plans 17 (stale recipe ingredients, #74) and 18 (recipe photo and rating, #90)** change `FoodRow` and the recipe editor. This plan doesn't change either. Plan 17's Notes leave "the inspector for a flagged recipe should show the same warning" to this plan, and plan 18's leave the photo and rating in the inspector here: whichever of them has landed, the Foods inspector shows its addition; whichever lands later adds it to the inspector itself.
- **Plan 19 (recipe extraction, #89)** may change the recipe editor; the Foods inspector only opens it.
- **PR #67 (plan 12, logging reminders)** changes `RootView.swift` (routing) and `LogView.swift`. Rebase on it if it merges first.
- **Plan 24 (ui-text-review, #82)** may reword the inspector's strings. Write them plainly and in the existing style so that review has little to change.
- Not in scope: editing a food or recipe in the inspector, a "Show in Log" jump from Trends, bulk edits, deleting a meal with ⌫, and any iPhone or compact-width change.

## Change Log

- 2026-12-04: Plan created by an autonomous subagent; the user wasn't available, so clarifications are marked Auto-resolved, Assumption or Open — needs user, and the approval gate was skipped.
- 2026-12-04: Refined autonomously (st-refine-plan): named what `DaySummary` must add (goal start day, activity `updatedAt`), fixed the Active Energy wording for the Mac (synced from the iPhone), noted that restored windows keep their stored inspector state, trimmed the multi-selection total (YAGNI), and made the README update specific.
- 2026-12-04: Applied the user's answers (st-refine-plan): platforms (Mac and regular-width iPad) and the shown-by-default inspector confirmed; scope widened so the Log inspector also edits meals (selectable meal headers, a `LogSelection` enum, Edit Meal… opens the inspector in regular width) and Foods (details, Edit… keeps the sheet) and Weight (edit in place, Health weights read-only) get inspectors. Added a shared save rule, the new clarifications, risks, success criteria, screenshots and overlaps with plans 17, 18, 19 and 23.
