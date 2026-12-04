---
id: 6
summary: "Faster repeat logging: recent foods and favourites in the Add Food picker, Log Again to today, and Copy Meal / Paste onto another day"
created: 2026-12-03
---

# Plan: Quick Logging

## Original Work Order

> Faster repeat logging: recent foods, favourites, 'log again' and copy a meal.

Context: plan 3 left favourites and recents out of scope. Today every entry means searching Foods and typing an amount.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| What does tapping a recent or favourite food in the Add Food picker do? | User: the amount screen opens with that food's last-used amount already filled in, and one Save logs it. |
| When an entry or meal is logged again, which nutrition values does the new entry use? | User: the Food's current label. If the Food was deleted, or the old amount no longer scales against its current label (for example a serving size was removed), the new entry uses the old entry's snapshot instead. |
| Where do "log again" and "copy a meal" put things? | User: **Log Again** on an entry or a meal adds it to today, in today's meal of the same type, creating that meal if needed. Separately, **Copy Meal** and **Paste** put a copy of a meal on whichever day the Log is showing. |
| Can a food be logged without first creating a meal? | User: no. Recents and favourites appear in the existing Add Food picker inside a meal. Log Again creates a meal only when needed. |
| How are favourites stored? | Settled from the repo: one optional, defaulted field on `Food` in the next schema version, so favourites sync with the rest of the data. Recents need no schema change; they are derived from each `FoodEntry`'s food link and `createdAt`. |
| Backwards compatibility? | None needed. The schema change is additive, and existing foods read as "not a favourite". |
| How is UI work shown and judged? | From the Strikethroo hooks: screenshots and a video in the PR, and the Demo Readiness checklist in `POST_EXECUTION.md` for every new or changed screen. |
| How are dark mode and iPad shown in the evidence? | User (asked across plans 06–10): CI screenshots in light and dark mode, plus a shared CI step that takes screenshots on an iPad simulator, only when app code changes. |
| Does Copy Meal use the system pasteboard? | User (refinement): no. It uses an in-app clipboard shared by every window. On the Mac, ⌘C/⌘V route to it only while the Log list has focus, so text copy and paste elsewhere (for example the search field) still use the system pasteboard. This avoids iOS's "Allow Paste" prompt. |
| What does Log Again do for something already on today? | User (refinement): Log Again on one of today's entries adds another copy to the same meal (a second coffee). Log Again is hidden for whole meals already on today; Copy and Paste covers that case. |
| What feedback follows Log Again from a past day? | User (refinement): the Log stays on the shown day and shows a short confirmation naming the target ("Added to today's Breakfast") with a **Show Today** button. |
| How do Mac shortcuts tell an entry from a meal? Mac selection is of entry rows, not meal headers. | User (refinement): ⌘D (**Log Again Today**) re-logs the selected entries. ⇧⌘D (**Log Meal Again Today**) re-logs the whole meal containing the selection. Edit > Copy (⌘C) copies the meal containing the selection. |
| How many entries does the recents query fetch? | Assumption (refinement): the latest 200 `FoodEntry` records by `createdAt`, ranked in HealthCore to 10 distinct foods. That's enough for normal use without scanning years of history. |

## Executive Summary

This plan makes the foods people eat again and again quick to log. The Add Food picker gains a **Recent** section (the foods logged most recently) and a **Favourites** section (foods the user starred). Choosing one opens the amount screen with the amount used last time, so a repeat entry is one tap and one Save. Any logged entry, or a whole meal from an earlier day, can be **logged again** to today in one step. From a past day, the Log stays where it is and confirms where the item went. A meal can be **copied** and **pasted** onto whichever day the Log shows, which covers "same breakfast as yesterday" and filling in a missed day.

The rules that decide these (which foods are recent, the last amount for a food, which nutrition a re-logged entry uses, and which of today's meals receives it) are pure Swift in HealthCore, tested on Linux. HealthStore adds the query and copy helpers and one additive field, `Food.isFavorite`, in the next schema version. The app wires them into the existing Log and Foods screens, with Mac menu commands, keyboard shortcuts, undo and multi-window behaviour that follow the project's Mac-assed convention.

The approach adds no new entry points or data concepts beyond what was asked for. Recents come from history rather than a separate stored list, so they cannot drift out of sync between devices. Re-logged entries take a fresh snapshot of the Food's current label, which picks up any corrections, and fall back to the old snapshot so that nothing breaks after a Food is deleted or edited.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Add Food lists every food by name; the user searches each time | Add Food shows Favourites and Recent sections above All Foods while the search field is empty | Most entries are repeats |
| The amount screen defaults to 1 of the first serving | For a food logged before, it defaults to the last amount logged for that food | The repeat is one Save |
| No favourites | A star on foods (Foods list, Food form, Add Food picker), a Favourites filter in Foods, synced via `Food.isFavorite` | Pin staples that aren't recent |
| Repeating an entry or meal means re-adding each food | **Log Again** on an entry or meal adds it to today's meal of the same type, creating the meal if needed | One step for "same again" |
| Meals can't be copied | **Copy Meal** then **Paste** creates a copy on the day the Log shows | Backfill and "same as yesterday" |
| Mac Log has no selection and no Edit-menu actions for meals | Log rows are selectable on the Mac; Edit > Copy/Paste, Log Again and Favourite commands with shortcuts and undo | Mac-assed convention |

### Background

- Builds on plan 3 (archived): `Food`, `Meal` (with meal type and the time zone it was logged in) and `FoodEntry` (a snapshot of the food's name, label basis, serving sizes and label nutrients, plus its amount and an optional link to its Food). `FoodEntry.make(food:amount:)` snapshots a Food, and `ServingScaler` reports when an amount can't scale against a label.
- Plans 4 (HealthKit) and 5 (label scanning) each add a schema version first. This plan adds **the next schema version** after whichever lands last, with its own migration stage. It must not hard-code a version number, and it is rebased onto whatever schema is current when it runs.
- Plan 4 writes each new `FoodEntry` to Health. Entries created here go through the same creation path as manual entries, so they reach Health with no extra work once plan 4 lands.
- CloudKit modelling rules apply (CLAUDE.md): no unique attributes, every stored property optional or defaulted, optional relationships, no `.deny`, additive changes only.
- Code identifiers use US spelling (`isFavorite`, as with `dietaryFiber`); UI text uses Canadian spelling ("Favourites"), as with "Fibre" and "millilitres".
- No SaaS, vendor servers or paid Apple Developer account features are involved.

## Architectural Approach

```mermaid
graph LR
  subgraph HealthCore["HealthCore (Foundation, Linux-tested)"]
    Recents[RecentFoods ranking]
    LastAmt[Last amount per food]
    Relog[Re-log snapshot choice]
    Target[Target meal for Log Again]
  end
  subgraph HealthStore["HealthStore (SwiftData)"]
    Fav["Food.isFavorite (next schema version)"]
    Q[Recent / favourite queries]
    Copy[Log-again and paste helpers]
  end
  subgraph App["HealthTracker (SwiftUI)"]
    Picker[Add Food picker sections]
    Amount[Amount prefill]
    LogUI[Log: Log Again, Copy, Paste]
    FoodsUI[Foods: star and filter]
    Cmds[Mac menu commands]
  end
  Q --> Recents & LastAmt
  Copy --> Relog & Target
  Picker --> Q
  Amount --> LastAmt
  LogUI --> Copy
  FoodsUI --> Fav
  Cmds --> LogUI & FoodsUI
```

### Repeat-Logging Rules in HealthCore

**Objective**: Keep every rule about "what to repeat and how" in pure, Linux-tested Swift.

HealthCore works on small value types that HealthStore maps to and from its models (as plan 3 does with `GoalRecord`), so it never imports SwiftData.

- **Recent foods**: given logged entries (food reference, logged time), return distinct foods, most recently logged first, up to a fixed limit (10). Entries whose Food was deleted are skipped. Ties are broken deterministically.
- **Last amount**: given a food's entries, return the amount of the most recently logged one, if any. The app uses it only if it still scales against the food's current label (`ServingScaler.canScale`); otherwise the amount screen falls back to its plan 3 default.
- **Re-log snapshot choice**: given the source entry's snapshot, its amount, and the linked Food's current label (if any), decide whether the new entry snapshots the current label or reuses the old snapshot. Current label when the Food exists and the amount scales against it; otherwise the old snapshot. The amount is always kept.
- **Target meal for Log Again**: given today's meals (type and time) and the source meal type, return the existing meal to add to, or "create a new meal of that type". With several meals of that type today, use the latest. A new meal is timestamped now, in the current time zone, with the source's meal type, overriding the time-of-day default. An entry already on today goes back into its own meal as another copy. The same rule decides whether Log Again is offered: always for entries, and for whole meals only when the meal is not on today (see Plan Clarifications).
- **Paste**: a pasted meal is always a new meal on the shown day, with the source's meal type and time of day, in the current time zone. Each entry is re-logged with the snapshot rule above. This also applies when the shown day is today, even if the source's time of day is later than now, so the copy groups where the user expects.

### Persistence in HealthStore

**Objective**: Store favourites and provide tested helpers that create entries and meals correctly.

- **Schema**: the next schema version adds `isFavorite: Bool = false` to `Food`, with a lightweight migration stage listed in `HealthStoreMigrationPlan`. Nothing else in the schema changes.
- **Queries**: recent foods (fetch the latest 200 `FoodEntry` records by `createdAt`, then rank with HealthCore), favourite foods by name, and the last entry for a given food.
- **`FoodEntry.relog(_:)`**: makes a new, unattached entry from an existing one, using HealthCore's snapshot rule and keeping the Food link when the Food still exists. It copies only the snapshot and amount, never identity or sync fields (such as a UUID or Health sync version that plan 4 may add), so each new entry gets fresh values. Manual entries keep using `FoodEntry.make`.
- **`Meal.logAgain(...)`** (entry or whole meal): resolves today's target meal with HealthCore, creates it if needed, and inserts the re-logged entries. **`Meal.paste(...)`** creates the new meal on a given day and re-logs every entry. Both run inside one `modelContext.edit(undoManager:)` call from the app, so one Undo removes the whole action, including a meal that was created for it.
- **Tests** (Swift Testing, in-memory containers, macOS CI): migration from the previous schema version keeps foods and reads them as not favourite; recents ordering, limit and deleted-food handling; last amount; re-log using the current label, the deleted-Food fallback and the no-longer-scales fallback; Log Again into an existing meal and into a newly created one; paste onto another day and onto today; and undo of each in one step.

### Add Food Picker and Amount Prefill

**Objective**: Put repeat foods one tap away inside the existing flow.

- While the search field is empty, `EntryForm` shows **Favourites**, then **Recent**, then **All Foods**. A food may appear in Favourites and Recent; that's expected. While searching, it shows the plain filtered list, as now.
- Each row shows the food's name and brand. Recent rows also show the last amount and its energy in the user's energy unit (for example "2 × slice · 160 kcal"). Each row has a star button (with a VoiceOver label) to favourite or unfavourite in place.
- Choosing any food opens `AmountForm` with the last amount prefilled when it still scales, and the plan 3 default otherwise. One Save logs it, as now.
- Empty states: if there are no foods at all, the existing "No Foods" state stays. Sections with nothing in them are omitted, so a new user sees only All Foods, with no empty headers.

### Log Again, Copy Meal and Paste in the Log

**Objective**: Repeat a past entry or meal in one step, and copy a meal to the day being viewed.

- **Entry context menu** gains **Log Again Today** on every day, including today, where it adds another copy to the same meal. The **meal header menu** (the existing ellipsis menu) gains **Log Meal Again Today**, shown only for meals not on today, and **Copy Meal**. The Log toolbar gains **Paste Meal**, enabled only when a meal has been copied. The context menu and toolbar items appear on all platforms.
- After Log Again from a day other than today, the Log stays on the shown day. It shows a short, self-dismissing confirmation naming where the item went ("Added to today's Breakfast"), with a **Show Today** button that moves the Log to today. It is a standard SwiftUI overlay at the bottom of the Log and is announced to VoiceOver. On today the change is visible directly, so no confirmation is shown.
- **Clipboard**: the copied meal is held in an app-wide, in-memory clipboard (the meal's persistent identifier), shared by every window and scene in the process. It does not use the system pasteboard, which avoids iOS's "Allow Paste" prompt and pasting meal references into other apps. If the copied meal has since been deleted, Paste is disabled. Nothing about the clipboard is persisted.
- **Mac selection**: the Log list supports selecting entry rows on the Mac, as Foods and Weight already do. Meal headers are not selectable. Entry actions act on the selected entries. Meal actions act on the meal containing the selection, and are disabled if the selection spans several meals.

### Favourites in Foods

**Objective**: Let the user mark staples and find them quickly.

- The Foods list shows a star on favourite rows. Rows get **Add to Favourites** and **Remove from Favourites** in the context menu, plus a leading swipe action on iOS. The Food form gets a Favourite toggle.
- The Foods toolbar gets a **Favourites** filter toggle. When it's on and there are no favourites, the screen shows a designed empty state ("No Favourites" with a line explaining how to add one). The existing search empty state still applies.
- Every favourite change goes through `modelContext.edit(undoManager:)`, so it can be undone.

### Mac Commands

**Objective**: Every new action is reachable from the menu bar with a shortcut, works with undo, and acts on the focused window only.

- **Edit > Copy (⌘C)** with entries selected in Log copies the meal containing them. **Edit > Paste (⌘V)** pastes onto the day shown in the focused Log window. These use SwiftUI's copy and paste command hooks on the Log list, so they share the standard Edit menu items and route to the in-app clipboard only while the Log list has focus. Text fields keep normal system copy and paste.
- A **Food** menu (after Edit) holds **Log Again Today (⌘D)** for the selected entries, matching the Mac's Duplicate convention; **Log Meal Again Today (⇧⌘D)** for the meal containing the selection, disabled for a meal already on today; and **Add to Favourites / Remove from Favourites (⇧⌘L)**, matching Mail's Flag shortcut. They act on the selection in the focused window's Log (Log Again, Favourite on the entry's food) or Foods list (Favourite). They are disabled when nothing applicable is selected.
- Commands reach the focused window through the existing focused-value plumbing (`focusedSceneValue`), so two windows showing different days paste onto their own day. The clipboard is shared, so copying in one window and pasting in another works.
- Undo and Redo name the action ("Undo Log Again", "Undo Paste Meal", "Undo Favourite").

### UI Tests and Evidence

**Objective**: Prove the flows work on iOS and macOS, and capture demo-ready evidence.

A new `QuickLoggingTests` UI test (alongside `LoggingFlowTests`) seeds realistic sample data through the existing UI-testing launch path: foods such as "Rolled oats" (40 g serving), "Greek yogurt, plain 2%" (175 g), "Banana" (medium, 118 g) and "Whole wheat bread" (slice); a breakfast and a lunch logged yesterday; and one food favourited. It then:

1. Opens Add Food in a new meal, screenshots the Favourites and Recent sections, chooses a recent food and confirms the amount is prefilled with its last amount, then saves.
2. Runs Log Meal Again Today on yesterday's breakfast and screenshots the confirmation. It then taps Show Today and confirms today shows a Breakfast with the same foods and energy total. Next it runs Log Again Today on one of today's entries and confirms a second copy appears in the same meal. Finally it confirms the header menu for today's meal has no Log Meal Again Today.
3. Copies yesterday's lunch, moves to an earlier day, pastes, and confirms the meal appears there. Undo removes it.
4. Favourites and unfavourites a food in Foods, and screenshots the Favourites filter with and without favourites (the empty state).
5. On macOS, drives the same copy, paste, Log Again (⌘D), Log Meal Again (⇧⌘D) and Favourite actions through the menu bar and their shortcuts. It checks that Undo reverts each one, and that ⌘C/⌘V in the Foods search field still copy and paste text.

Screenshots are taken on the iOS Simulator (iPhone and iPad) and macOS in light and dark mode. For iPad, add the shared iPad screenshot CI step if no earlier plan has added it yet: it runs the screenshot UI tests on an iPad simulator, only when app code changes, and is linted with `actionlint`. A video records the Log Again and Copy/Paste flow on iOS.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Schema version ordering with plans 4 and 5**: both add a schema version before this plan runs, and the versions must chain.
    - **Mitigation**: Rebase onto `main` before starting. Add the version after the current latest and a lightweight stage, and test migration from the previous version.
- **Recents query cost**: fetching all entries to rank recents could grow slow over years of logs.
    - **Mitigation**: Fetch only the latest 200 entries by `createdAt` and rank those in HealthCore. If someone's last 200 entries contain fewer than 10 distinct foods, Recent shows fewer, which is acceptable.
- **⌘C/⌘V taking over text editing**: routing Edit > Copy and Paste to the meal clipboard could break copying text in search or form fields.
    - **Mitigation**: Attach the copy and paste hooks only to the Log list, so they apply only while it has focus. The macOS UI test checks text copy and paste in the Foods search field.
- **Copy and paste in SwiftUI on the Mac**: Edit-menu copy and paste on a custom list selection can be fiddly, and plan 3 hit sheet-presentation issues on the macOS runner.
    - **Mitigation**: Use SwiftUI's copy and paste command hooks on the Log list. If they can't be made to target the in-app clipboard, add explicit Copy Meal and Paste Meal items to the Food menu with ⌘C and ⌘V when Log is focused, and record the deviation.
- **Persistent identifiers across windows**: a copied meal's identifier must resolve in other windows' contexts.
    - **Mitigation**: All windows share the app's one `ModelContainer`. Resolve the identifier with the pasting window's `ModelContext` and test paste from a second context.
</details>

<details>
<summary>Implementation Risks</summary>

- **Scope creep**: meal-less logging, frequency-based suggestions, recipes, widgets and Siri are tempting additions.
    - **Mitigation**: Out of scope (see Notes). The user explicitly declined meal-less logging.
- **Apple code unverifiable on Linux**: HealthStore and app code compile only on CI or a Mac.
    - **Mitigation**: Keep the rules in HealthCore. Push in small steps and use CI as the compiler, as plans 2 and 3 did.
- **iPad CI step adds run time**: CI runs only the iPhone Simulator and macOS today, so iPad evidence needs another simulator boot.
    - **Mitigation**: Use the shared iPad screenshot CI step (added by whichever plan runs first), which runs only when app code changes and only the screenshot tests.
</details>

## Success Criteria

### Primary Success Criteria

1. `swift test` in `Packages/HealthCore` passes on Linux, with tests for recent-food ranking (order, distinctness, limit, deleted foods), last amount, the re-log snapshot choice (current label, deleted-Food fallback, no-longer-scales fallback), the Log Again target meal (existing, several, none) and paste timing.
2. HealthStore tests pass on macOS CI and cover the migration to the next schema version, `Food.isFavorite`, the recents and favourites queries, `FoodEntry.relog`, Log Again, paste, and one-step undo of each.
3. The next schema version adds only `Food.isFavorite` (defaulted), is listed in `HealthStoreMigrationPlan` with a migration stage, and keeps every earlier version. The models still pass the CloudKit rules: no unique attributes and no `.deny`.
4. In Add Food, a user with history sees Favourites and Recent above All Foods. Choosing a recent food opens the amount screen prefilled with its last amount, and one Save logs it.
5. Log Again Today on an entry, or Log Meal Again Today on a past meal, adds it to today's meal of the same type, creating that meal if needed. Log Again on one of today's entries adds a copy to the same meal, and Log Meal Again Today is not offered for today's meals. From a past day, the Log stays put and shows a confirmation with Show Today. Copy Meal and Paste create a copy on the day the Log shows. Each action can be undone in one step.
6. On macOS, Edit > Copy (⌘C), Edit > Paste (⌘V), Food > Log Again Today (⌘D), Food > Log Meal Again Today (⇧⌘D) and Food > Add to/Remove from Favourites (⇧⌘L) work on the focused window's selection, and are disabled when they don't apply. Text copy and paste in fields still work. With two windows on different days, paste goes to the focused window's day.
7. **Demo ready**: every new or changed screen and menu (Add Food picker, amount prefill, Log menus and toolbar, the Log Again confirmation with Show Today, Foods star, filter and empty state, the Food form toggle, and the Food menu) meets the Demo Readiness checklist in `POST_EXECUTION.md`. That means real empty states (no favourites; no recents for a new user, with the section omitted rather than empty), no placeholder or debug UI, VoiceOver labels on star buttons, units following the user's settings, and correct layout on iPhone, iPad and Mac in light and dark mode. Anything CI can't check (a real Mac, multiple iPad windows) is listed as unverified in the PR.
8. `QuickLoggingTests` passes on the iOS Simulator and macOS. Its screenshots (light and dark, realistic sample data) and the iOS video of Log Again and Copy/Paste are embedded in the plan's PR.
9. No new third-party dependencies, no entitlements and no network use are added.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0, with test names covering each rule in Success Criterion 1.
2. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit|SwiftData)' Packages/HealthCore` and confirm there are no matches.
3. Run `grep -rnE '@Attribute\(\.unique|deleteRule: \.deny' Packages/HealthStore` and confirm there are no matches. Read the migration plan and confirm the new version is listed after the previous one, with a stage, and that no earlier version was removed.
4. If `project.yml` changed, parse it as YAML and confirm `xcodegen generate` succeeds in CI. If a workflow changed, run `actionlint` on it and confirm there are no findings.
5. Push the branch, then use `gh run watch` and `gh run view --log-failed` until every CI job passes. Download the `.xcresult` artifacts (`gh run download`) and inspect the `QuickLoggingTests` attachments: the picker sections, the prefilled amount, the Log Again confirmation, today's Breakfast after Log Again, the pasted meal, the Favourites filter and its empty state, and the macOS menu bar showing the Food menu, in light and dark mode.
6. Review each screenshot against the Demo Readiness checklist: no placeholder or debug text, no raw identifiers, realistic data, sensible truncation, and units in the chosen setting. Fix failures before finishing.
7. Upload the screenshots and video to the PR description with `gh pr edit --attach`, per the POST_EXECUTION hook. Include the iPad screenshots from the shared iPad CI step. List any Mac-only checks CI couldn't make (real-Mac shortcuts, two-window paste on hardware) as unverified.

## Documentation

Yes:

- **README.md**: a short "Quick logging" note under the app description (recents, favourites, Log Again, Copy/Paste and their Mac shortcuts), and add "favourite a food on one device and see it starred on the other" to the two-device sync checklist.
- **CLAUDE.md**: add that re-logging and pasting create entries only through `FoodEntry.relog` and the HealthStore helpers, so the snapshot rule stays in one place.

## Resource Requirements

### Development Skills

SwiftData versioned schemas and migration stages under CloudKit rules; Swift value-type design and Swift Testing; SwiftUI lists, selection, context menus, swipe actions, `searchable`, focused values and `Commands`; macOS copy and paste command handling; XCUITest with screenshots and screen recordings.

### Technical Infrastructure

Apple frameworks only (SwiftUI, SwiftData, Foundation). No new dependencies. Existing CI from plans 1 to 3.

## Integration Strategy

- **Plan 4 (HealthKit)**: re-logged and pasted entries are ordinary `FoodEntry` inserts, so plan 4's food writing picks them up. If plan 4 adds a per-entry UUID or sync version, `relog` must give each new entry its own fresh values, not copy the source's. Check this when rebasing.
- **Plan 5 (label scanning)**: favourite foods may show plan 5's thumbnail in rows if it exists. No other interaction.

## Notes

- Out of scope: logging without a meal; suggestions by frequency, meal type or time of day; recipes or composite foods; copying a single entry to a chosen meal; pasting to the system pasteboard or other apps; widgets, Siri or App Intents; editing past snapshots.
- Plans 4 and 5 should land before this plan runs, so the schema version chains on top of theirs. If either hasn't landed, this plan's version follows the current latest and the later plan rebases.

### Deviations During Execution

- **Copy Meal and Paste Meal are their own Edit items** (⌘C, ⌘V), placed before the system's Cut, Copy and Paste, rather than routing the system Copy and Paste. The menu bar sends a shortcut to the first item that has it, even a disabled one, so the meal items carry ⌘C and ⌘V only while they are enabled; otherwise text fields lost copy and paste. They are enabled while the focused window shows the Log with no sheet open (scene-scoped), not only while the Log list has keyboard focus: on macOS a clicked row doesn't give the list focus, so a list-scoped focused value left them disabled. The Log has no text fields outside sheets, so text copy and paste are unaffected.
- **The Food menu sits where SwiftUI places a `CommandMenu`** (after View), not at a chosen position.
- **The iOS video** comes from the screen recordings Xcode 27 attaches to each UI test automatically, not from a separate recording step.
- **SchemaV5** was used, because plan 5 added SchemaV4.

### Change Log

- 2026-12-04: iPad screenshots now come from the shared iPad CI step (user decision across plans 06–10) instead of being listed as unverified.
- 2026-12-03: Refined. User decisions:
  - Copy Meal uses an in-app clipboard. ⌘C/⌘V route to it only while the Log list has focus.
  - Log Meal Again is hidden on today's meals, but today's entries can still be logged again.
  - After Log Again from a past day, the Log stays put and shows a confirmation with Show Today.
  - Mac shortcuts are ⌘D for entries and ⇧⌘D for the whole meal.

  Other changes: the recents fetch is fixed at 200 entries; pasting onto today keeps the source's time of day; `relog` must not copy plan 4's sync fields; the text copy/paste risk is now tracked; Self Validation step 4 is clarified.

## Task Dependencies

```mermaid
graph TD
    01[Task 01: Repeat-logging rules in HealthCore] --> 03[Task 03: HealthStore quick-logging helpers]
    02[Task 02: SchemaV5 with Food.isFavorite] --> 03
    02 --> 05[Task 05: Favourites in Foods]
    03 --> 04[Task 04: Add Food picker sections and prefill]
    05 --> 04
    03 --> 06[Task 06: Log Again, Copy Meal and Paste]
    05 --> 06
    05 --> 07[Task 07: Mac menu commands]
    06 --> 07
    04 --> 08[Task 08: QuickLoggingTests and iPad CI step]
    05 --> 08
    06 --> 08
    07 --> 08
    06 --> 09[Task 09: Document quick logging]
    07 --> 09
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rules and schema
**Parallel Tasks:**
- ✔️ Task 01: Repeat-logging rules in HealthCore
- ✔️ Task 02: SchemaV5 with Food.isFavorite

### ✅ Phase 2: Store helpers and Foods favourites
**Parallel Tasks:**
- ✔️ Task 03: HealthStore queries, relog, Log Again and paste helpers (depends on: 01, 02)
- ✔️ Task 05: Favourites in Foods (depends on: 02)

### ✅ Phase 3: Log and picker
**Parallel Tasks:**
- ✔️ Task 04: Add Food picker: Favourites, Recent and amount prefill (depends on: 03, 05)
- ✔️ Task 06: Log Again, Copy Meal and Paste in the Log (depends on: 03, 05)

### ✅ Phase 4: Mac commands
**Parallel Tasks:**
- ✔️ Task 07: Mac menu commands for quick logging (depends on: 05, 06)

### ✅ Phase 5: Verification and documentation
**Parallel Tasks:**
- ✔️ Task 08: QuickLoggingTests, seed data and the iPad screenshot step (depends on: 04, 05, 06, 07)
- ✔️ Task 09: Document quick logging (depends on: 06, 07)

### Post-phase Actions
After each phase: commit. Push after phases 2, 3 and 4 at least and confirm CI, because Apple-only code compiles only on CI.

### Execution Summary
- Total Phases: 5
- Total Tasks: 9

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
All 9 tasks across 5 phases are done.
- **HealthCore**: Foundation-only repeat-logging rules with Linux tests.
- **HealthStore**:
  - SchemaV5, which adds `Food.isFavorite`, with a lightweight V4→V5 stage.
  - Store helpers: `FoodEntry.relog`/`logAgain`, `Meal.logAgain`/`paste`, recents, favourites and amount prefill. Every helper goes through `ModelContext.edit` so it undoes in one step.
- **UI**:
  - Favourites and Recent sections in Add Food, with the amount prefilled.
  - Log Again and Copy Meal/Paste Meal in the Log, with a Show Today confirmation.
  - Favourites in Foods and in the Food form.
  - A Mac Food menu, plus Edit > Copy Meal/Paste Meal, all with shortcuts.
- **Tests and CI**: `QuickLoggingTests` on iPhone, iPad and Mac in light and dark mode, plus a new iPad screenshot step in CI.
- **Docs**: the README and CLAUDE.md are updated.

### Noteworthy Events
- **Copy and paste shortcuts on macOS**: ⌘C/⌘V needed three attempts.
  - A list-scoped focused value never published, because a clicked row doesn't take keyboard focus.
  - Items placed after the system's Copy lost the shortcut to it.
  - Items placed before it swallowed ⌘C/⌘V in text fields while disabled.
  - The fix: the items come first and have their shortcuts only while enabled.
- **Show Today**: it disappeared before UI tests on iOS could tap it, so the confirmation now stays for 10 seconds.
- **Merges**: main brought the app-recorded undo (#38), the toolbar sheet fix (#41) and plan 5's squash (#25) part-way through, and each was merged in.
  - Main's tree matched plan 5's final commit, which was already merged, so main was merged with the `ours` strategy and no files changed.
- **PR replaced**: PR #40 was closed when plan 5's branch was deleted, and #49 replaces it.
- **Review gate skipped**: the code-review gate (`code-review.cjs 6 claude`) skipped. The nested reviewer failed its readiness check because it couldn't write a file without a permission approval.

### Necessary follow-ups
- Run the code review on a machine where the reviewer harness can run.
- Check on a real Mac: two windows on different days pasting into the focused window's day, and the shortcuts on hardware.
- Check on two devices that `isFavorite` syncs through CloudKit.
