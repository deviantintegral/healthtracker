---
id: 83
summary: "Log a calories-only entry (optional name, servings × energy per serving, optional macros) from Add Food, a meal's menu, a Mac menu command and Siri, as a logged food with no Food behind it"
created: 2026-12-16
---

# Plan: Quick Calories

## Original Work Order

> We need quick calories in general, like logging a slice of pizza while out that just has calories listed. That would be great for Siri too - 'log 2 slices of pizza at 260 calories each'
>
> (User, 2026-12-16.) Coordinator's scope: a calories-only entry (optional name like "Pizza", optional count × per-item calories, optional macros if cheap); entry points in the Log/Today meal (Add Food, a meal menu item, Mac menu command and shortcut); a Siri/Shortcuts phrase with count and per-item calories in HealthIntents, with its rules in HealthCore; consider the watch (note only unless trivial). Intents never estimate or create Foods: here the user states the calories, so it isn't estimating; design it so no Food is created. Cover schema, backup, undo, Health sync, daily totals, re-log/copy/paste/move, Recents, CSV export and `docs/ui-text.md` wording. Also UX finding A4's quick-calories part (`findings-A-logging.md`): plan 70 (Faster Add Food) puts a Quick Calories button in Add Food's no-results view that opens this plan's form.

## Plan Clarifications

The user delegated questions to the coordinator. **User** marks the user's own decisions (triage "User decisions"), **Coordinator** a judgement made while planning, with its reason.

| Question | Answer |
| --- | --- |
| Should there be a calories-only entry at all, and through Siri? | **User:** yes. "Quick calories in general", including Siri: "log 2 slices of pizza at 260 calories each". |
| Should Add Food's no-results state offer it (A4)? | **User:** yes. A4's no-results view offers New Food (plan 70), Quick Calories (this plan) and Scan Food. |
| A hidden Food, or an entry with no Food? | **Coordinator:** an entry with no Food. A `FoodEntry` already keeps its own name and label snapshot and already works with `food == nil` (a deleted food's entries): totals, Health sync, backup, CSV, copy, paste, move, Log Again, Siri's day log and the watch snapshot all read the snapshot. A hidden Food would appear in Foods, search, Siri matching, duplicates, the watch's food list and backups, and each would need a filter. No Food is created, so the "intents never create Foods" rule holds. |
| How is a quick entry told apart from a deleted food's entry? | **Coordinator:** a new stored property, `FoodEntry.isQuickCalories: Bool = false`, in a new `SchemaV14` with a lightweight stage. Editing the name and energy (below) must never reach a deleted food's snapshot, and `Save as Recipe` must tell the two apart. Encoding a marker inside the existing JSON (a new `ServingSize.Kind` case, say) was rejected: an older app on another iCloud device would fail to decode it and read the label as per 100 g. An added Bool is ignored by older apps, which show the entry like a deleted food's, with the right energy. Checked: no open PR or branch adds `SchemaV14` (2026-12-16), and plans 67–69 add no schema. |
| What does the entry store? | **Coordinator:** name (the user's, else "Quick Calories"), no brand, label basis one serving with no weight (named "serving", or the unit Siri heard, such as "slice"), label nutrients = energy per serving plus any protein, carbohydrate and fat given, amount = servings × that serving. Daily totals then scale it like any per-serving label. The rules (validation, default name, building the snapshot, total) are HealthCore's `QuickCalories`. |
| Optional macros? | **Coordinator:** yes, protein, carbohydrate and fat per serving, each optional. They cost three fields and need no new code downstream: `NutrientValues`, totals and Health sync already handle them. No other nutrients. |
| Count × per-item calories in the form? | **Coordinator:** fields Name, Energy (per serving, in the user's energy unit), Servings (default 1, a ½ stepper like plan 68's), and the three macros. When Servings isn't 1 the form shows the total ("Total · 520 kcal") under the fields. |
| Can a quick entry be edited? | **Coordinator:** yes: name, energy, servings and macros, through a new HealthStore helper `FoodEntry.setQuickCalories(_:)` that rewrites the snapshot and amount and bumps the Health sync version once. It refuses (throws) on an entry that isn't a quick entry, so no deleted food's snapshot is ever edited. Tapping a quick entry on iPhone opens the Quick Calories form in edit mode; on the Mac and iPad the inspector shows the same fields. A typo in calories would otherwise need delete and re-add. |
| Should "Pizza · 260 kcal" appear in Add Food's Recent? | **Coordinator:** no, not in this plan. Recent lists Foods (`RecentFoods.rank` already skips entries with no food), plan 70 is rewriting those rows now, and a quick entry is usually a one-off. Repeating one works already: Log Again Today, Copy and Paste, and Log Meal Again all re-log quick entries through `FoodEntry.relog`. Adding them to Recent later is additive. |
| Re-log, copy, paste, move? | **Coordinator:** unchanged helpers, with one fix: `FoodEntry.relog` copies `isQuickCalories`, so a pasted or re-logged quick entry stays editable. `FoodEntry.move` keeps the entry. |
| Save Meal as Recipe with quick entries? | **Coordinator:** quick entries are left out of the recipe's ingredients (a calorie number isn't a reusable ingredient, and with no food it would show as "(deleted)"). A selection of only quick entries can't be saved as a recipe, like a selection with no foods today. |
| Siri phrase and parsing? | **Coordinator:** two routes, one write path. (1) `LogFoodIntent` items: an item that states energy ("2 slices of pizza at 260 calories each", "a coffee, 90 calories", "300 calories") is a quick item and never matched against foods. Parsing is HealthCore's `SpokenQuickCalories`. (2) A new `LogQuickCaloriesIntent` with typed parameters (Energy, Name, Servings, Meal, Day) for Shortcuts, with the phrase "Log quick calories in HealthTracker". Both log through `SiriActions` and HealthStore's helper, inside `edit(undoManager: nil)`. |
| "2 slices at 260 calories": each or in total? | **Coordinator:** "each", "apiece", "per slice" or "at 260" mean per serving; "total", "in total" or "altogether" mean the total; one serving has no doubt. Otherwise, with more than one serving, Siri asks "Is that 260 calories each, or in total?" Siri's matcher never guesses an amount, so it doesn't guess this either. The answer always says the total logged. |
| The watch? | **Coordinator:** note only. It would need a number-entry screen and a new `WatchLogRequest` payload (format version and iPhone handling). Recorded for plan 82 (Apple Watch) or a later issue. The watch's "today's meals" already lists quick entries, as it lists any entry. |
| Mac menu command and shortcut? | **Coordinator:** Food > Log Quick Calories… with ⌥⌘E (E for energy; ⌥⌘ avoids the ⌘ and ⇧⌘ shortcuts of system Services, issue #52; it isn't used in the app). It opens the form for the meal selected in the focused window's Log, else today's meal for the current hour (or a new one, stored only with the entry). |
| Wording? | **Coordinator:** "Quick Calories" names the form and the Add Food button (the user's term, and plan 70's). Commands are "Log Quick Calories…" (verb and object; ellipsis because a form follows). The energy field is "Energy", since it may show kJ. A new glossary row records this. |
| Today's meals? | **Coordinator:** no Today-specific entry point. Plan 69 builds Today from the Log's meal list, so the meal menu item reaches Today when both land. This plan doesn't touch `TodayView`. |
| Backward compatibility? | **Coordinator:** the schema change is additive (CloudKit rule), the backup field is optional, and CSV columns don't change. No migration of existing data. |
| (Refinement) Should a quick entry without macros mark protein, carbohydrate and fat as partial in the day's totals? | **Coordinator (assumption):** no. A label food that doesn't state a nutrient doesn't flag the total either; `incompleteNutrients` stays for recipes. A quick entry with no macros adds nothing to those totals. |
| (Refinement) How does the Mac command know the selected meal? | **Coordinator (auto-resolved):** through the existing `newItem` focused value: a new `NewItem.quickCalories` case. The Log (which owns its selection) resolves it to the selected meal, else today's current-hour meal, as it already handles `NewItem.addFood(MealType)` (`LogView.swift` near line 150). No new focused value. |
| (Refinement) Where does "Edit Quick Calories…" appear? | **Coordinator (auto-resolved):** in place of "Edit Amount…" for a quick entry, in both the iPhone row's context menu and the selectable list's context menu (`LogView.swift` near line 868, Mac and iPad, where it opens the inspector). |
| (Refinement) Can a restored backup set `isQuickCalories` on an entry with a `foodID`? | **Coordinator (assumption):** the exporter never writes one (a quick entry has no food). The restorer restores the flag as given and, when it is true, doesn't link a food, so the edit helper's "no food" assumption holds. A test covers it. |
| (Refinement) New UI test helpers? | **Coordinator (auto-resolved):** keep them in `QuickCaloriesTests` itself. Editing `UITestSupport.swift` maps to every UI test class (`ui-test-selection.sh`), so change it only if a helper is truly shared. |

## Executive Summary

Logging something with only a calorie number (a slice of pizza at a restaurant, a snack with no label) has no path today: Add Food offers only the user's foods, Reference Foods and Scan Food, and Siri logs only foods that exist. This plan adds Quick Calories: a short form with an optional name, energy per serving, servings and optional macros, that logs straight into a meal. It is reached from Add Food (a toolbar button, plus the No Foods and no-results states), from each meal's menu, from Food > Log Quick Calories… (⌥⌘E) on the Mac, and from Siri, including "log 2 slices of pizza at 260 calories each".

A quick entry is an ordinary `FoodEntry` with no Food, marked by one new Bool. The entry's snapshot (a per-serving label with the stated energy) is what every existing reader already uses, so totals, Apple Health, backups, CSV, Log Again, copy, paste, move, Siri's day log and the watch work unchanged. No Food is created, which keeps Foods, search, duplicates and Siri's matching clean and keeps the rule that intents never create Foods. The rules (validation, default name, the snapshot, Siri's phrase parsing and the each/total question) live in HealthCore and are tested on Linux; HealthStore gets two helpers (log and edit) that are the only way to write a quick entry.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A calorie number can't be logged without first making a Food. | Quick Calories logs name, servings × energy and optional macros into a meal. | The user's request. |
| Add Food's no-results and No Foods states offer only Scan Food (A4). | They also offer Quick Calories, with the search text as the name; Add Food's toolbar has a Quick Calories button. | A4: at a restaurant there is no label to scan. |
| A meal's ⋯ menu has no logging command. | Saved and empty meals' menus have "Log Quick Calories…". | One step from the meal the food belongs to. |
| No Mac command. | Food > Log Quick Calories… (⌥⌘E). | Mac-assed rule: every feature has a command and shortcut. |
| Siri logs only foods; an unknown food offers New Food. | An item that states energy logs a quick entry; a new Log Quick Calories intent takes typed values. | The user's Siri example. |
| `FoodEntry` with no food means the food was deleted. | `isQuickCalories` marks a quick entry (SchemaV14), editable through `FoodEntry.setQuickCalories`. | Edits must never touch a deleted food's snapshot. |
| `FoodEntry.relog` copies the snapshot and food link. | It also copies `isQuickCalories`. | A pasted or re-logged quick entry stays a quick entry. |
| Save as Recipe turns every entry into an ingredient. | Quick entries are left out. | They aren't reusable ingredients. |
| `CLAUDE.md`: intents never estimate or create Foods; an unmatched food logs nothing. | Adds: an item that states its energy logs a quick entry (no Food). | The user stated the value; nothing is estimated. |

### Background

- `FoodEntry` (`Packages/HealthStore/Sources/HealthStore/SchemaV13.swift`) snapshots name, brand, basis, serving sizes and label nutrients; `nutrients` scales the snapshot by `ServingScaler.factor`. A basis of `.serving(ServingSize(name: "slice"))` with amount `.servings(2, servingName: "slice")` gives factor 2. `food` is optional and nullified when a food is deleted.
- Everything downstream reads the snapshot: `DaySummary` totals, `FoodEntry.syncSnapshot` → `FoodReconciler`'s food correlation (`foodName` = entry name, one dietary sample per known nutrient, sync identifier and version), `BackupExporter`/`BackupRestorer` (`HealthBackup.FoodEntry`, `foodID` absent when there is no food), `BackupCSV` (Food, Amount, Unit and nutrient columns), `FoodEntry.relog`, `FoodEntry.move`, `Meal.paste`, Siri's `dayLog`, change and delete, and `WatchSnapshot`'s meals.
- `RecentFoods.rank` and `Food.spokenCandidates` skip entries with no food, so quick entries stay out of Recent and Siri's matching without changes.
- `RecipeIngredientDraft.drafts(from:)` (`RecipeStore.swift`) makes one draft per entry; a draft with no live food shows "(deleted)" in the recipe editor.
- Add Food is `EntryForm` (`HealthTracker/Log/EntryForm.swift`), with `EntryDestination` (`.meal` or `.emptyMeal`: an empty meal is inserted only with its first entry). Its toolbar has Cancel and Scan Food; its empty states are at lines 92–111. Meal menus are in `LogView.swift` (`Meal Actions` for saved meals near line 981, for empty meals near line 1120). The entry editor is `EntryAmountEditor` (iPhone) and `EntryInspector` in `LogInspector.swift` (Mac, iPad).
- Mac commands: `FoodCommands` and `NewItemCommands` (`HealthTracker/Log/QuickLogCommands.swift`, `HealthTracker/App/NewItemCommands.swift`). `NewItem.addFood(MealType)` already opens Add Food for today's meal of a type, or a new one.
- Siri: `LogFoodIntent` (`Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift`) resolves each item through `SiriActions.resolve` → `SpokenFoodMatcher`, then logs all items in one save through `FoodEntry.log(_:into:…)` (`SpokenLogging.swift`). Phrases are in `HealthTracker/Siri/HealthShortcuts.swift` (4 of the 10 allowed shortcuts).
- Plan interplay (triage plan map): plan 68 (implementing) reworks `AmountForm`, `EntryAmountEditor`, `EntryInspector` and `EntryAmount.displayText`; plan 69 (implementing) puts the Log's meal list on Today; plan 70 (being written; implemented before this plan) reworks Add Food's rows and empty states and adds New Food there; plan 71 reorders meals; plan 72 adds iPhone undo banners; plan 82 is the watch. This plan builds on 68 and 70 as merged and doesn't reimplement them.

## Architectural Approach

```mermaid
flowchart LR
    subgraph HealthCore [HealthCore, Linux-tested]
        QC[QuickCalories\nvalidate, default name,\nsnapshot, total]
        SQC[SpokenQuickCalories\nparse item, each/total]
        SA[SiriAnswers\nquick item phrases]
    end
    subgraph HealthStore
        LOG[FoodEntry.logQuickCalories]
        EDIT[FoodEntry.setQuickCalories]
        RELOG[FoodEntry.relog keeps flag]
        V14[SchemaV14 isQuickCalories]
        BK[Backup map]
    end
    subgraph App
        FORM[QuickCaloriesForm]
        AF[Add Food button + empty states]
        MM[Meal menu item]
        CMD[Food > Log Quick Calories… ⌥⌘E]
        INSP[Inspector / edit sheet]
    end
    subgraph HealthIntents
        LFI[LogFoodIntent quick items]
        LQI[LogQuickCaloriesIntent]
        ACT[SiriActions]
    end
    AF --> FORM
    MM --> FORM
    CMD --> FORM
    FORM --> LOG
    INSP --> EDIT
    LFI --> SQC --> ACT
    LQI --> ACT
    ACT --> LOG
    LOG --> QC
    EDIT --> QC
    LOG --> V14
    V14 --> BK
```

### HealthCore rules

**Objective**: keep every quick-calories decision in one Linux-tested place.

`QuickCalories` (in `Sources/HealthCore/QuickLogging/`) is a value: optional name, energy per serving in kilocalories, servings, optional protein, carbohydrate and fat per serving, and a serving name (default "serving"). It validates (energy greater than 0 and below 10,000 kcal per serving, servings greater than 0 and at most 100, macros not negative, all finite), trims the name and falls back to "Quick Calories" when it is empty, and produces what the entry stores: label basis `.serving(ServingSize(name: servingName))` with no weight, empty serving sizes, label nutrients, and amount `.servings(servings, servingName:)`. It also reads a value back from a stored snapshot (for the edit form) and gives the total energy. Energy typed in kJ is converted with `EnergyUnit.kilocalories(from:)` before it reaches `QuickCalories`.

`SpokenQuickCalories` (in `Sources/HealthCore/Siri/`) parses one spoken item. It finds an energy phrase (a number, digits or words through the existing `SpokenText.number`, followed by "calories", "calorie", "cal", "kcal", "kilocalories", "kilojoules" or "kJ"), an optional basis marker ("each", "apiece", "per <unit>", a leading "at" for per serving; "total", "in total", "altogether" for the total), and what's left: an optional leading quantity and unit ("2 slices of"; `SpokenText.leadingQuantity`, `singular`) and the name ("pizza", capitalised to "Pizza"). Joining words ("at", "for", "with", a comma) are dropped. It returns `nil` for an item with no energy phrase, so ordinary items go to `SpokenFoodMatcher` unchanged. Its result says whether the energy is per serving, total, or unclear (more than one serving and no marker); a total is divided by the servings. `SiriAnswers` gets the question ("Is that 260 calories each, or in total?") and the logged phrase for a quick item ("2 slices of pizza, 520 calories"), worded per `docs/ui-text.md` rule 13 and using the user's energy unit like the other answers.

### Schema, backup and undo

**Objective**: mark quick entries durably and keep the coverage tests green.

`SchemaV14` copies SchemaV13 and adds `FoodEntry.isQuickCalories: Bool = false`; `HealthStoreMigrationPlan` lists it with a lightweight V13 → V14 stage; the store container uses it. CloudKit rules hold (defaulted, additive). `HealthBackup.FoodEntry` gains `isQuickCalories: Bool?` (absent means false; written only when true), mapped by `BackupExporter` and `BackupRestorer` (a restored quick entry is never linked to a food), listed in `BackupTests.theBackupCoversEveryStoredProperty`; `currentFormatVersion` doesn't change and the committed fixtures keep passing. `docs/backup-format.md`'s Food entry paragraph documents the field. `RecipeShareExporter` is unaffected (entries aren't shared). CSV columns stay as they are (`docs/ui-text.md`: CSV headers never change): a quick entry's row has its name, servings and unit, and its nutrients. The property goes into `FoodEntry`'s `UndoValues` in `UndoableModels.swift` (`ModelUndoTests.undoCoversEveryStoredProperty`).

### HealthStore helpers

**Objective**: one place that creates and one that edits a quick entry.

`FoodEntry.logQuickCalories(_ value: QuickCalories, into meal: Meal, in context:)` builds the entry from `QuickCalories`, sets `isQuickCalories`, inserts it and sets its meal. The app resolves an `EntryDestination` to that meal as `EntryForm.log` does (an empty meal is inserted together with the entry, in the same edit). `FoodEntry.setQuickCalories(_ value: QuickCalories)` rewrites name, snapshot and amount and bumps `healthSyncVersion` once if anything changed; it throws on a non-quick entry. `FoodEntry.relog` copies `isQuickCalories`. `FoodEntry.log(_:into:…)` (Siri) accepts quick items alongside food items: `SpokenLogItem` carries either a food and amount or a `QuickCalories`, and quick items are made through the same builder as `logQuickCalories`. `RecipeIngredientDraft.drafts(from:)` skips quick entries, and the Log's Save as Recipe is unavailable when the chosen entries are all quick. Callers wrap every write in `ModelContext.edit(undoManager:_:)` ("Log Quick Calories", "Change Quick Calories"; Siri passes `nil`).

Health sync needs no new code: the entry's `syncSnapshot` gives the reconciler its name, meal time and scaled nutrients, so Health gets a food correlation named after the entry with a Dietary Energy sample for the total (and the macros given), stamped with the sync identifier and version like any entry. An edit bumps the version, so Health replaces it; a delete goes through `HealthRecords.delete` as today. Tests confirm the snapshot.

### App: form and entry points

**Objective**: reach Quick Calories from wherever the user logs food, on iPhone, iPad and Mac.

`QuickCaloriesForm` (new, `HealthTracker/Log/`) has Name (placeholder "Quick Calories"), Energy (the user's unit), Servings (default 1, ½ stepper), Protein, Carbohydrate and Fat (grams, optional), and a total line when Servings isn't 1. The confirm button is "Log" (adding) or "Save" (editing) and stays disabled until `QuickCalories` validates; Return commits on the Mac. Adding uses an `EntryDestination` and the presenting window's undo manager, and dismisses Add Food after logging (plan 70's keep-open behaviour applies if it has landed: follow whatever Add Food does after logging a food).

Entry points:
- Add Food: a "Quick Calories" toolbar button beside Scan Food (pushes the form inside Add Food's navigation stack; reads its state in the body per the issue #34 rule), and a "Quick Calories" action in the No Foods and no-results states, prefilled with the search text. If plan 70 has already added a Quick Calories button to the no-results view, this plan wires that button to the form instead of adding a second one.
- Each saved and empty meal's ⋯ menu: "Log Quick Calories…" (sheet with the form, destination that meal).
- Mac: Food > Log Quick Calories… (⌥⌘E), enabled when a main window is focused. It sets the window's `newItem` to a new `NewItem.quickCalories` case; the Log resolves it to the selected meal, else today's meal for the current hour (`MealType.default(forHour:)`, `Meal.todaysMeal(ofType:)`, or a new meal inserted only with the entry), as it handles `NewItem.addFood` today, switching the window to the Log (see Clarifications).
- Editing: tapping a quick entry on iPhone opens `QuickCaloriesForm` in edit mode ("Edit Amount…" reads "Edit Quick Calories…" for quick entries in both the row and the selection context menus); the Mac and iPad inspector shows the form's fields for a quick entry and saves each committed change as one "Change Quick Calories" undo step, as the amount inspector does.
- The Log row shows a quick entry like any entry, but leaves out the amount line when it is one plain "serving" (so it reads "Quick Calories · 300 kcal", not "1 serving").

Multi-window: like `EntryForm.log`, an empty-meal destination first reuses a meal saved meanwhile in another window (`EmptyMeal.savedMeal(in:)`), else inserts the meal with the entry, all in one undoable edit through the presenting window's undo manager.

### Siri and Shortcuts

**Objective**: "log 2 slices of pizza at 260 calories each" logs 520 kcal of Pizza, with no Food.

`SiriActions.resolve` first tries `SpokenQuickCalories`; a parsed item returns a new `.quickCalories(QuickCalories)` resolution, or `.quickCaloriesBasisUnclear(…)` when Siri must ask each/total. `LogFoodIntent` asks that question through a new optional parameter (an App Enum, "Each" or "In Total") and collects quick items with food items, so "a coffee and 2 slices of pizza at 260 calories each for lunch" logs both into one meal in one save. `SiriActions.logQuickCalories(_:meal:day:)` serves the new `LogQuickCaloriesIntent` (title "Log Quick Calories", parameters Energy as `Measurement<UnitEnergy>` per serving, Name, Servings, Meal, Day; `authenticationPolicy = .requiresAuthentication`; background mode). `HealthShortcuts` adds "Log quick calories in \(.applicationName)". The answer reuses `SiriAnswers.logged` with the quick item phrase and the calories left. Intents stay thin and never insert or delete models themselves.

### Documentation and test map

**Objective**: record the new rules where future work looks.

`CLAUDE.md`: a Quick Calories bullet (an entry with no Food and `isQuickCalories`; rules in HealthCore's `QuickCalories` and `SpokenQuickCalories`; create only through `FoodEntry.logQuickCalories` or `FoodEntry.log`, edit only through `FoodEntry.setQuickCalories`; never create a Food for it); add `setQuickCalories` to the Health "edit synced records only through helpers" list and to Siri's helper list; amend "Intents never estimate or create Foods" with the stated-energy exception. `README.md`: "Quick logging" and "Siri and Shortcuts" describe Quick Calories. `docs/ui-text.md`: glossary row "Quick Calories". `docs/backup-format.md`: the new field. `.github/scripts/ui-test-selection.sh`: the new UI test class in the `$log` group.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **`Measurement<UnitEnergy>` from Siri may arrive as `.calories` (small calories) for "260 calories"**: the value would be 1,000 times too small.
    - **Mitigation**: `LogQuickCaloriesIntent` treats `.calories` and `.kilocalories` both as food calories and converts kilojoules; a package test covers each unit. On-device Siri behaviour is unverified in CI and is called out in the PR.
- **SchemaV14 on one device, SchemaV13 on another (iCloud)**: the older app ignores the new column.
    - **Mitigation**: it shows the entry like a deleted food's, with the right energy, and can only change its amount (which stays valid). Accepted.
- **Siri parsing catches an item that names a food**: "a 100 calorie pack" names a food, not a value.
    - **Mitigation**: the parser requires the energy phrase to stand apart (after the name or a joining word, or alone), with tests for "100 calorie pack" style names falling through to the matcher.

</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with plans 68 and 70 on `EntryForm`, `EntryInspector` and the empty states**: both reshape those views.
    - **Mitigation**: this plan starts after 68 and 70 merge (triage order: 70, then 83) and adds to their result; the form reuses plan 68's stepper. If 70 has added a no-results Quick Calories button, it is wired rather than duplicated.
- **Undo-coverage and backup-coverage tests fail until the field is listed**: intended.
    - **Mitigation**: list the field in the same task as the schema change.

</details>

## Success Criteria

### Primary Success Criteria

1. From Add Food (toolbar, No Foods, no results), a meal's menu and, on the Mac, Food > Log Quick Calories… (⌥⌘E), the user logs "Pizza", 260 kcal, 2 servings; the meal and the day's totals rise by 520 kcal, and no Food is created.
2. A quick entry can be edited (name, energy, servings, macros) on iPhone and in the Mac inspector, each edit undoable, and a deleted food's entry can't be edited this way.
3. Siri's `LogFoodIntent` logs "2 slices of pizza at 260 calories each" as Pizza, 2 slices, 520 kcal; asks each or total for "2 slices of pizza, 260 calories"; and `LogQuickCaloriesIntent` logs typed values. Package tests drive all three against an in-memory store.
4. `FoodEntry.syncSnapshot` of a quick entry carries the total energy and macros, and an edit bumps `healthSyncVersion`.
5. A backup round trip keeps `isQuickCalories`; version-1 and version-2 fixtures still restore; CSV export has the quick entry's row with unchanged headers.
6. Log Again, Copy/Paste and Move keep a quick entry a quick entry; Save as Recipe leaves it out.
7. `swift test` in HealthCore passes on Linux; HealthStore, HealthIntents and app builds pass without warnings; selected UI tests pass.
8. Screenshots of the form (empty, filled with a total, edit mode, kJ), the Add Food entry points and the meal menu on iOS and macOS, and a video of Add Food → Quick Calories → logged, are in the PR description, meeting `POST_EXECUTION.md`'s Demo Readiness checklist.

## Self Validation

1. On Linux: `cd Packages/HealthCore && swift test`; confirm the new `QuickCaloriesTests` and `SpokenQuickCaloriesTests` ran (examples: "2 slices of pizza at 260 calories each" → Pizza, 2 × slice, 260 per serving; "2 slices of pizza, 520 calories in total" → 260 per serving; "2 slices of pizza, 260 calories" → unclear; "300 calories" → Quick Calories, 1 serving; "two tacos for 180 kilojoules each" → kJ converted; "100 calorie pack" → `nil`).
2. `scripts/mac-vm/run.sh packages` (HealthStore, HealthIntents, HealthSync tests). Confirm tests for: `logQuickCalories` into a saved and an empty meal; `setQuickCalories` bumps the version once and throws on a non-quick entry; `relog` keeps the flag; `DaySummary` totals include the entry; `syncSnapshot` nutrients; backup round trip and coverage; undo coverage; Siri's three routes and the unit conversion.
3. `scripts/mac-vm/run.sh build`, then `ios --changed` and `macos --changed`. Exit 75 means no VM: mark the PR ready and let CI run.
4. New UI test class `QuickCaloriesTests`: a gate test logs Pizza (260 kcal × 2) from the Add Food toolbar and checks the meal shows 520 kcal; one from a meal's menu; on macOS one through the Food menu command and one editing in the inspector, then Undo. An evidence test (`testEvidenceQuickCalories`, launched once per seed, colour scheme switched with `setAppearance(_:in:)`) screenshots the empty form, the filled form with its total, edit mode, the no-results state with its Quick Calories action, and the meal menu, on iOS and macOS. A larger-text evidence run keeps `-UIPreferredContentSizeCategoryName`. Record a video of the Add Food → Quick Calories → logged flow.
5. Run `.github/scripts/ui-test-selection.sh --check` and confirm no warning for the new class.
6. Add the `ui-evidence` label once the code is final (re-run for iPad screenshots), embed the screenshots and video in the PR per `POST_EXECUTION.md`, then remove the label.
7. Read the PR diff for any `context.insert`/`context.delete` in HealthIntents (none allowed) and any Food creation in the quick path (none allowed).

## Documentation

Yes, documentation and `CLAUDE.md` need updates: `CLAUDE.md` (Quick Calories rule, helper lists, Siri exception), `README.md` ("Quick logging", "Siri and Shortcuts"), `docs/ui-text.md` (glossary row), `docs/backup-format.md` (the field). No new documentation files.

## Resource Requirements

### Development Skills

SwiftData schema versioning under CloudKit rules, SwiftUI forms and commands on iOS and macOS, App Intents, and spoken-text parsing in plain Swift.

### Technical Infrastructure

Linux for HealthCore tests; the Mac VMs (`scripts/mac-vm/run.sh`) or CI for HealthStore, HealthIntents, app builds and UI tests. No new dependency.

## Integration Strategy

Implement after plans 68 and 70 merge, on top of their `EntryForm`, `AmountFields` stepper and Add Food empty states. Plan 69's Today meal list reuses the Log's meal menus, so the meal menu item reaches Today with no extra work. Plan 71 (meal order) and plan 72 (undo banner) are independent; if 72's banner has landed, a quick log or delete shows it like any other.

## Notes

- Watch (not in scope): a quick log from the watch would need a number-entry screen and a new `WatchLogRequest` payload (format version, iPhone handling, tests in the macOS job). Pass to plan 82 or a follow-up issue.
- Quick entries in Add Food's Recent are deliberately out of scope (see Clarifications); a follow-up can add them without data changes, since quick entries keep their name and snapshot.
- Siri "change pizza to 3 slices" and "delete pizza" already work on quick entries through the existing change and delete paths (they read the snapshot). Changing a quick entry's calories by voice is not added.

### Change Log

- 2026-12-16: Created from the user's request, triage decisions and finding A4.
- 2026-12-16 (refinement): Decided macros-less totals aren't flagged partial, routed the Mac command through `NewItem`, named both context menus for "Edit Quick Calories…", made the restorer never link a food to a quick entry, and kept UI helpers out of `UITestSupport.swift`.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: HealthCore QuickCalories rules] --> 003[Task 3: HealthStore helpers]
    002[Task 2: SchemaV14, backup, undo] --> 003
    001 --> 004[Task 4: Siri and Shortcuts]
    003 --> 004
    003 --> 005[Task 5: Form and entry points]
    005 --> 006[Task 6: Edit quick entries]
    005 --> 007[Task 7: UI tests]
    006 --> 007
    003 --> 008[Task 8: Docs]
    004 --> 008
```

No circular dependencies.

### ✅ Phase 1: Rules and schema
**Parallel Tasks:**
- ✔️ Task 1: Add QuickCalories, SpokenQuickCalories and their Siri phrases to HealthCore
- ✔️ Task 2: Add FoodEntry.isQuickCalories in SchemaV14, with backup and undo coverage

### ✅ Phase 2: HealthStore helpers
**Parallel Tasks:**
- ✔️ Task 3: Add HealthStore helpers to log, edit and re-log quick entries (depends on: 1, 2)

### ✅ Phase 3: Siri and the form
**Parallel Tasks:**
- ✔️ Task 4: Log quick calories by Siri and Shortcuts (depends on: 1, 3)
- ✔️ Task 5: Add the Quick Calories form and its logging entry points (depends on: 3)

### ✅ Phase 4: Editing and docs
**Parallel Tasks:**
- ✔️ Task 6: Edit quick entries on iPhone and in the Mac/iPad inspector (depends on: 5)
- ✔️ Task 8: Document Quick Calories in CLAUDE.md, README and ui-text.md (depends on: 3, 4)

### ✅ Phase 5: UI tests
**Parallel Tasks:**
- ✔️ Task 7: Add QuickCaloriesTests gate and evidence tests, and map them (depends on: 5, 6)

### Post-phase Actions

Follow `POST_EXECUTION.md`: PR with screenshots and video, the `ui-evidence` label once the code is final,, and list what is unverified (how Siri delivers "260 calories" as a `Measurement<UnitEnergy>` on a device).

### Execution Summary
- Total Phases: 5
- Total Tasks: 8

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
Quick Calories is implemented across HealthCore (`QuickCalories`, `SpokenQuickCalories`, `SiriAnswers` phrases), HealthStore (SchemaV14 `FoodEntry.isQuickCalories`, backup field, undo coverage, `FoodEntry.logQuickCalories`, `setQuickCalories`, `quickCalories`, `relog` keeping the flag, quick items in Siri's `FoodEntry.log`, `refreshSnapshot` and Save as Recipe leaving quick entries alone), HealthIntents (quick items in `LogFoodIntent` with the each/in-total question, `LogQuickCaloriesIntent`, `SiriActions.logQuickCalories`), and the app (`QuickCaloriesForm`, Add Food toolbar and empty-state actions, meal menus, Food > Log Quick Calories… ⌥⌘E, editing in an iPhone sheet and the Mac/iPad inspector). `QuickCaloriesTests` adds three gate tests and two evidence tests. CLAUDE.md, README, `docs/ui-text.md` and `docs/backup-format.md` are updated.

Verified: HealthCore `swift test` on Linux (473 + 37 tests); `scripts/mac-vm/run.sh packages` (HealthStore 191, HealthSync 39, LabelScanning 43, HealthIntents 20, all passing); `run.sh build` with no warnings on macOS and iPhone; `QuickCaloriesTests --evidence` 5/5 on macOS and iOS; `macos --changed` 20 tests, 0 failures; `ios --changed` 20 tests, 1 failure (`AddFoodTests.testSearchScopeAndNewFoodFromNoResults`, a known VM-only failure that fails identically on origin/main and is being fixed separately).

### Noteworthy Events
- Review gate result: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. [passage omitted] codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (the readiness file can't be written in this environment, as expected).
- An independent review subagent read the cumulative diff instead. Acted on:
  1. Siri read a weight or volume ("100 g of rice at 130 calories") as 100 servings. A measured amount is now the whole amount (1 serving); "per 100 g" falls through to the matcher. Tests added.
  2. A Shortcut's preset each/in-total answer was ignored; it's now used, and Siri asks only when it's unset.
  3. kJ users: the kJ round trip could rewrite stored energy by a rounding error, bumping the Health sync version; and a blank name read as a change. The draft now keeps the stored kilocalories while the field is unchanged and turns a blank name into no name.
  4. "in total 500 calories" left "in" in the name. Fixed, with a test.
- Ignored: Siri asking each/total for half a serving ("half a sandwich, 200 calories" is genuinely ambiguous: the whole item or what was eaten); the intent's separate amount being unused by the quick path (`LogFoodIntent` doesn't pass one).
- From the macOS evidence screenshots, the Log row read "2 × serving" for a quick entry; it now reads "2 servings" / "2 slices" (`QuickCalories.servingNameForCount`).
- The UI test task added an accessibility identifier (`meal-energy-<Type>`) to the saved meal header's energy text.

### Necessary follow-ups
- On-device Siri: how "260 calories" arrives as a `Measurement<UnitEnergy>`, and whether Siri passes the whole item text, are unverified.
- Watch quick logging (plan 82 or a follow-up issue).
- `ui-test-durations.txt` doesn't list `QuickCaloriesTests` yet (dealt out round-robin until the next durations refresh).
