---
id: 73
summary: "Make the food form quick to fill in by hand: always show the nutrients a Nutrition Facts panel prints and collapse the rest under More Nutrients, move between fields from the keyboard, label every field, name the field each scan flag is about, caution when Energy is empty, and offer an existing food that matches while a new one is typed"
created: 2026-12-16
---

# Plan: Faster Food Form

## Original Work Order

> Follow /home/andrew/.claude/projects/-home-andrew-github-com-deviantintegral-healthtracker/coordinator/ux-review/plan-writer-brief.md to write Strikethroo plan 73, "Faster food form", from findings B2, B6, B12, B21, B22 (findings-B-foods.md). Coordinator judgement: always-shown nutrients per B2's list (energy, fat, saturated, trans, carbohydrate, fibre, sugars, protein, cholesterol, sodium, potassium, calcium, iron), the rest collapsed; next-field keyboard navigation; labelled fields; duplicate check on manual entry through HealthCore DuplicateMatcher. Discard confirmation belongs to plan 72; serving sizes/units UI belongs to plan 68 — avoid overlap.

The findings, as the UX review (2026-12-16, `origin/main` a40ac8c) recorded them:

> **B2** (High) Typing a label in by hand takes for ever. There are 19 nutrient rows, and after each number I must tap the next field myself: the keyboard only has Done.
>
> **B6** (Medium) Once a field has text I can't tell what it is: "Dole", "can", a blank line. A warning "The scan wasn't sure about this value." sits between Brand and Notes and I can't tell which value it means. Empty number fields show their own label twice ("Serving Weight … Serving Weight g").
>
> **B12** (Medium) I typed in a food I already had and got two. The app only checks for duplicates after a scan.
>
> **B21** (Low) I can save a food with a name and nothing else. It shows "Energy unknown" and, I assume, logs as nothing.
>
> **B22** (Low, gap) There is no larger-text or VoiceOver evidence for the food form, the scan review or Check Label. Rows with a label, a trailing number field and a unit are the kind that truncate at accessibility sizes.

## Plan Clarifications

The user delegated questions on these findings to the coordinator (triage, 2026-12-16). **User** rows are the user's own decisions, **Coordinator** rows are the coordinator's judgements from triage or the work order, and **(Coordinator)** rows were decided while writing this plan, with the reason.

| Question | Answer |
| --- | --- |
| Which nutrients does the form always show? | **Coordinator** (triage B2): energy, fat, saturated fat, trans fat, carbohydrate, fibre, sugars, protein, cholesterol, sodium, potassium, calcium, iron. The rest (polyunsaturated fat, monounsaturated fat, added sugars, vitamins A, C and D) go under More Nutrients. |
| Keyboard navigation? | **Coordinator** (work order): next-field navigation from the keyboard. |
| Labels? | **Coordinator** (work order): labelled fields. |
| Duplicate check on manual entry? | **Coordinator** (work order): yes, through HealthCore's `DuplicateMatcher` (via HealthStore's `Food.duplicateCandidates`). No merge or overwrite; the user chooses. |
| Discard confirmation (B3) and serving sizes UI? | **Coordinator** (work order): not here. Discard belongs to plan 72, serving sizes and units to plan 68. This plan doesn't touch the Other Serving Sizes section or `interactiveDismissDisabled`. |
| Is backwards compatibility needed? | **(Coordinator)** Nothing to keep compatible: no schema, backup or stored-format change. Accessibility identifiers of existing fields stay the same (`docs/ui-text.md` "What never changes"), so existing UI tests keep working. |
| When is More Nutrients open? | **(Coordinator)** Open when the form opens if any collapsed nutrient has a value or a scan flag, so nothing filled in or flagged is ever hidden; closed otherwise. Opening or closing it is the user's from then on; clearing a value doesn't close it. The rule lives in HealthCore so it's tested on Linux. |
| Where is More Nutrients, and in what order? | **(Coordinator)** A disclosure row at the end of the Nutrition section, holding the collapsed nutrients in `Nutrient.allCases` order without the label indent (their parent rows aren't beside them). The always-shown rows keep label order and indent. |
| What moves focus to the next field? | **(Coordinator)** On iPhone and iPad, the keyboard toolbar gets Previous and Next (chevron icons, VoiceOver "Previous Field" and "Next Field") beside Done, for every field in the form. The single-line text fields (Name, Brand, Serving Name) also go to the next field on Return (`.submitLabel(.next)`). Notes is multi-line, so Return keeps adding a line there, but Previous and Next still reach it. The Mac and hardware keyboards already move with Tab; Return keeps triggering Save there (the default action), so the Mac gets no new behaviour or command. |
| Which fields are in the chain? | **(Coordinator)** Name, Brand, Notes, then (per-serving labels only) Serving Name, Serving Weight, Serving Volume, then the shown nutrient fields in form order, including the More Nutrients ones only while it's open. The Other Serving Sizes section is skipped: plan 68 owns that UI. Next on the last field is disabled; Previous on the first. The order is a plain list built by the form from what's on screen. |
| What do labelled fields look like? | **(Coordinator)** Name, Brand, Notes and Serving Name become labelled rows (label leading, value trailing, as `amountField` already does for numbers), each with a prompt: Name "Required", Brand and Notes "Optional", Serving Name "1 cup (250 ml)". Number fields stop using their label as the prompt: weight and volume get "Optional", nutrient fields no prompt. Each field's VoiceOver label stays its name. |
| How does a flag name its field? | **(Coordinator)** Each flag's message is shown as "Field: message", for example "Brand: The scan wasn't sure about this value.", through one localised format string in the app. The field's display name comes from a new `LabelField` display-name property in HealthCore (nutrients use `Nutrient.name`; the table-wide field is "Nutrition"). The VoiceOver label keeps its "Check this value:" prefix. |
| B21: what does a food with no energy do? | Verified (Coordinator): `DailyCalculations` sums only stated values and marks the day's energy incomplete, so the food adds nothing to calories and totals read as "at least". Save stays enabled. Under an empty Energy field the form shows "Without energy, this food adds nothing to your calories." It disappears as soon as Energy has a value. |
| B12: where does the duplicate check run, and what does it offer? | **(Coordinator)** In New Food opened from Foods (its toolbar button, File > New Food, Siri's New Food), not in Edit Food (the food would match itself) and not from the recipe editor's ingredient picker (it only offers New Food when there are no foods). It reuses the scan review's debounced search on the draft. The best match only is shown, as a quiet row after Brand: "You already have Plain Greek Yogurt (Oikos)." with a Show Food button. No Use Existing, Update Existing or merge: in New Food there's no scan to apply. |
| What does Show Food do? | **(Coordinator)** It closes New Food without saving and selects that food in the window's Foods list, exactly as a scan that finds an existing food does today (`FoodsView`'s `sheet = nil` then `select(_:)`). Once plan 75 adds a read-only detail, it can open that instead; this plan doesn't wait for it. Show Food is the user's explicit choice, so plan 72's discard confirmation must not ask here (recorded under Integration Strategy). |
| B22: which evidence, and at what size? | **(Coordinator)** One evidence test at an accessibility size (`UICTContentSizeCategoryAccessibilityL`, as `TodayTests` and `SettingsTests` use) covering New Food typed by hand (empty and with More Nutrients open), the scan review with a flag, and Check Label. Fix what it shows in the food form within this plan. Check Label problems that need more than a layout fix go to plan 74 (which reworks that screen) or plan 81 (larger text pass), noted in the PR. |
| Does the Mac change? | **(Coordinator)** Yes, the shared form changes on both: labelled rows, prompts, More Nutrients, flag field names, the Energy caution and the duplicate row all appear on the Mac too. Only the keyboard toolbar is iOS-only. No new menu command is needed: none of these is a new action, and Save stays undoable as before. |
| Refinement: what about plan 70's New Food from Add Food (A4)? | Auto-resolved (refinement, from triage's plan map and `FoodsView`): the show action is a closure that `NewFoodSheet` takes, so plan 70 can pass one that chooses the existing food for the amount step instead. This plan wires only Foods; with no action passed, the form doesn't look for duplicates. Recorded under Integration Strategy. |
| Refinement: does "Field: message" read oddly where the message already names the field ("Serving Weight: No serving weight or volume was found…")? | Assumption (refinement): accepted for consistency, so every flag reads the same way and plan 74's summary can reuse it. Rewording individual `LabelChecks` messages is out of scope. |
| Refinement: what identifiers do the keyboard buttons use? | Auto-resolved (refinement, from `QuickLoggingTests`, which presses `keyboard-done`): the form's Done keeps `keyboard-done`; Previous and Next are `keyboard-previous` and `keyboard-next`. |
| Refinement: does the Energy caution show in Edit Food too? | Assumption (refinement): yes, whenever the draft has no energy, so an existing food without energy also explains itself. It's not shown in the scan review's Possible Duplicate rows or anywhere outside the form. |

No "Open — needs user" rows: each choice above is low-cost to change later.

## Executive Summary

Entering a label by hand is the slowest thing in the Foods area: 19 nutrient rows are always open, the keypad has only Done so every next field needs a tap, and once a text field is filled nothing says what it is. This plan makes the form match a printed Nutrition Facts panel. Thirteen nutrients are always shown and the six a label rarely prints sit under More Nutrients, open whenever any of them has a value or a scan flag. Previous and Next in the keyboard toolbar (and Return on single-line fields) walk through every field, labelled rows replace bare text fields, and number fields get neutral prompts instead of repeating their label.

Two small trust fixes come with it. A scan flag names its field ("Brand: The scan wasn't sure about this value."), and an empty Energy field says the food adds nothing to calories. And New Food checks, as the name and brand are typed, whether the user already has that food, using the same matcher the scan review uses, with a quiet "You already have…" row whose Show Food button takes them to it. Nothing is merged or overwritten.

The rules (which nutrients are always shown, when More Nutrients opens, a flag field's display name) live in HealthCore and are tested on Linux. The views only draw them. There is no schema, backup or undo change. A new `FoodFormTests` gate class covers the behaviour, and one evidence test at an accessibility text size covers the food form, the scan review and Check Label (B22).

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| All 19 nutrients are always shown (`FoodForm` `ForEach(Nutrient.allCases)`). | 13 always shown; the other 6 under More Nutrients, open when any has a value or a flag. | B2: most labels print only the 13. |
| The keypad's toolbar has only Done; text fields' Return just ends editing. | Previous, Next and Done for every field on iPhone and iPad; Return goes to the next single-line field. | B2: a tap per field is slow. |
| Name, Brand, Notes and Serving Name are bare `TextField`s; once filled, nothing says what they are. | Labelled rows with prompts ("Required", "Optional", "1 cup (250 ml)"). | B6. |
| Empty number fields show their label as the prompt ("Serving Weight … Serving Weight g"). | Weight and volume show "Optional"; nutrients show no prompt. | B6. |
| A flag says "The scan wasn't sure about this value." without naming the field. | "Brand: The scan wasn't sure about this value." | B6. |
| A food with no energy saves without a word. | A caution under an empty Energy field. Save stays enabled. | B21. |
| Only the scan review looks for duplicates. | New Food from Foods shows the best existing match with Show Food. | B12. |
| No accessibility-size evidence for the food form, scan review or Check Label. | One evidence test at Accessibility L, and the form fixed where it truncates. | B22. |

### Background

Verified against `origin/main` a40ac8c:

- `HealthTracker/Foods/FoodForm.swift`: nutrients at 106-112; bare text fields at 63-68 and 93; `amountField` and `nutrientField` pass the label as `NumberField`'s title, which is also its prompt (220-252); `FlagNotes` at 307-331; the duplicate search runs only when `duplicateActions` is set (142-144, 153-163).
- `HealthTracker/Shared/NumberField.swift`: its own `@FocusState` drives select-all on focus and a Done-only keyboard toolbar (44-54). It's used by eight files, so the new navigation must be opt-in and leave other screens as they are.
- `FoodDraft.isValid` needs only a name and, per serving, a serving name. `DailyCalculations` skips missing values and marks the nutrient incomplete, which confirms B21's caution text.
- `Food.duplicateCandidates(for:in:)` (HealthStore `DuplicateFoods.swift`) already excludes recipes and wraps `DuplicateMatcher`. With no nutrients typed, nutrition is `.unknown`, so a same name alone scores 1.0 and matches; a different brand lowers it below the threshold. That suits a name being typed.
- `NewFoodSheet` (`FoodsView.swift` 783-797) is presented by `FoodsView` (toolbar, File > New Food through `NewItemCommands`, Siri's request) and by `RecipeEditor`'s ingredient picker when there are no foods.
- `FoodsView` already closes a sheet and selects a food after a scan (`self.sheet = nil; select(food)`), which Show Food reuses.
- Existing UI tests type only into `food-name` and `food-energy`, both always shown, so collapsing nutrients breaks none of them.

All five findings checked out; none was dropped.

Related plans (triage plan map): 72 adds the discard confirmation to this form; 68 owns serving sizes and units; 74 (scan trust) adds a flag summary for the scan review (B7) and reworks Check Label (B8), and can reuse this plan's flag field names; 75 adds a read-only food detail (B5), which Show Food can later open; 81 is the app-wide larger text pass.

## Architectural Approach

```mermaid
flowchart LR
  subgraph HealthCore
    A[Nutrient form layout:\nalways shown vs More Nutrients\n+ open rule]
    B[LabelField display name]
    C[DuplicateMatcher]
  end
  subgraph HealthStore
    D[Food.duplicateCandidates]
  end
  subgraph App
    E[FoodForm]
    F[NumberField\nopt-in navigation, prompt]
    G[NewFoodSheet / FoodsView\nShow Food → select]
  end
  A --> E
  B --> E
  C --> D --> E
  F --> E
  E --> G
```

### HealthCore rules

**Objective**: keep the form's decisions testable on Linux.

- A property on `Nutrient` saying whether the food form always shows it, written as an exhaustive `switch` so adding a nutrient forces a choice, plus the ordered lists of always-shown and More Nutrients nutrients.
- The open rule: More Nutrients starts open when any collapsed nutrient has a value in the draft's `NutrientValues` or a flag on its `LabelField.nutrient(_)` field.
- A display name on `LabelField`: "Name", "Brand", "Serving", "Serving Weight", the nutrient's name, and "Nutrition" for the table-wide field. These are English names that the app localises, as `Nutrient.name` already is.

Tests: the always-shown set is exactly the coordinator's 13; the two lists partition `Nutrient.allCases` and keep its order; the open rule for no values, a value, a flag, and only always-shown values; a display name for every `LabelField` case.

### Focus and keyboard navigation

**Objective**: move through the form without reaching for the next field.

The form owns one focus value (an enum of its fields, nutrients carrying their `Nutrient`) and the ordered list of fields currently on screen. `NumberField` gains an opt-in way to take part: the form gives it its focus binding and identity, and asks it not to add its own Done toolbar, while it keeps select-all on focus. Screens that don't opt in see no change. The form adds one keyboard toolbar (iOS only) with Previous, Next and Done (identifiers `keyboard-previous`, `keyboard-next`, and the existing `keyboard-done`), enabled from the field's place in the list. Name, Brand and Serving Name use `.submitLabel(.next)` and move on with `onSubmit`. Moving into a field scrolls it into view.

### Labelled rows and prompts

**Objective**: every field says what it is, empty or filled.

Name, Brand, Notes and Serving Name become `LabeledContent` rows with a trailing text field and the prompts above; Notes stays multi-line. `NumberField` takes a prompt separate from its title, so the title stays the VoiceOver label while the visible prompt is "Optional" or empty. Accessibility identifiers stay unchanged (`food-name` and the rest).

### More Nutrients

**Objective**: show what a label prints, keep the rest one tap away.

The Nutrition section shows the always-shown nutrients in label order with their indent, then a disclosure row "More Nutrients" with the rest. Its starting state comes from the HealthCore rule, read once when the form opens; after that it's view state. The disclosure has an accessibility identifier for tests. Flags for collapsed nutrients sit under their fields as now; the open rule guarantees they're visible.

### Flag field names and the Energy caution

**Objective**: say which value a warning is about, and what an empty Energy means.

`FlagNotes` shows each message as one localised "Field: message" string, using the HealthCore display name. Under the Energy row, when the draft has no energy, a secondary caption reads "Without energy, this food adds nothing to your calories." (glossary: Calories for totals). It is not a flag (no orange triangle), since nothing is wrong with the label.

### Duplicate check in New Food

**Objective**: catch a food the user already has before a second copy is saved.

The form's duplicate behaviour becomes three cases: none (Edit Food, the recipe picker's New Food), scan review (today's Possible Duplicate section with its actions, unchanged), and new food with a show action. In the new-food case the existing debounced search runs on the draft once the name isn't empty, and the best live candidate (dropped if deleted or merged in another window, as `PossibleDuplicateSection` does) appears after Brand as "You already have \(name) (\(brand))." (without the brand part when it has none) and a Show Food button. `NewFoodSheet` takes an optional show action; `FoodsView` passes one that closes the sheet and calls `select(_:)`, so it acts in the window that opened New Food. Nothing is written.

### Tests and evidence

**Objective**: prove the behaviour on CI, and show the form at a large text size.

A new `FoodFormTests` gate class, added at the front of the `foods` and `scan` lists in `.github/scripts/ui-test-selection.sh` (FoodForm is under `HealthTracker/Foods/` and the scan review uses it): Next walks Name → Brand → … → Energy and on through the nutrients (iOS); More Nutrients is closed for a new food, opens to show Vitamin C, and is open when editing a food that has a Vitamin C value; the Energy caution shows when empty and goes when filled; typing the name of a seeded food in New Food shows "You already have…", and Show Food closes the form and selects that food, with no new food saved; Edit Food of that food shows no duplicate row. One `testEvidence…` at Accessibility L, launched once per seed with `setAppearance(_:in:)` for dark: New Food empty and with More Nutrients open, the scan review with a flag, and Check Label, on iPhone and Mac. Keep the gate tests few and short, ideally one launch per seed (plan 65's time budget). Every UI test class needs a line in `.github/scripts/ui-test-durations.txt` and `.github/scripts/ui-test-budget.txt`: add estimates for `FoodFormTests` from its first VM or CI run (seconds plus 15%, rounded up to 5 s; launches exact), and say in the PR that they're from one run.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Two focus bindings on one field**: `NumberField`'s internal `@FocusState` (select-all) and the form's focus value may not both track the same `TextField` if the form's `.focused` is applied outside it.
    - **Mitigation**: pass the form's binding into `NumberField` and apply it on the inner `TextField` beside the existing one; derive select-all from it when given. Verify on the Mac VM with the `FoodFormTests` Next test.
- **Keyboard toolbar duplication**: SwiftUI adds every `.keyboard` toolbar item in the hierarchy, so an opted-in `NumberField` adding its own Done would double the buttons.
    - **Mitigation**: the opt-in turns off `NumberField`'s toolbar; the form adds one group only.
- **Scrolling a focused field into view inside a collapsed or long form**: Next to a field off screen may leave it under the keyboard.
    - **Mitigation**: `Form` scrolls the focused field into view on iOS; if a test shows it doesn't, add a `ScrollViewReader` scroll on focus change.
- **Duplicate search cost while typing**: the search fetches all foods on each pause.
    - **Mitigation**: it's the scan review's existing debounced path (300 ms), already used on every keystroke there; the food list is small by design.

</details>

<details>
<summary>Implementation Risks</summary>

- **Conflicts with plans 72 and 74**: both edit `FoodForm`.
    - **Mitigation**: implementation order puts 72 and 74 before 73; rebase on them. This plan keeps clear of `interactiveDismissDisabled`, Cancel, the photo inspector and the Possible Duplicate section.
- **UI string changes break tests**: prompts and flag text change.
    - **Mitigation**: tests use accessibility identifiers; grep the UI tests for the old flag text and "Serving Weight" prompts and update them.
- **Build warnings fail CI**.
    - **Mitigation**: run the Mac VM `build` job before marking ready.

</details>

## Success Criteria

### Primary Success Criteria

1. A new food shows exactly the 13 coordinator nutrients, with More Nutrients closed; a food with any collapsed value, or a scan flagged on one, opens with it open.
2. On iPhone, Next from Name reaches Energy and every shown nutrient in order without a tap on the form; Return in Name, Brand and Serving Name moves on.
3. Name, Brand, Notes and Serving Name show their labels when filled; no number field repeats its label as a prompt.
4. Every scan flag's text starts with its field's name.
5. An empty Energy shows the caution; Save stays enabled.
6. New Food from Foods shows "You already have…" for a matching food, and Show Food selects it without saving; Edit Food never shows it.
7. `swift test` in `Packages/HealthCore` passes, as do the HealthStore tests, the Mac VM `build`, and `ios --changed` / `macos --changed`; CI is green.
8. Screenshots of every changed screen (iPhone and Mac, light and dark, Accessibility L) and a video of Next walking the form are in the PR, meeting the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. `cd Packages/HealthCore && swift test` on Linux; confirm the new layout, open-rule and display-name tests run and pass.
2. `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed`; read the output for `FoodFormTests` passing and no warnings. Exit 75 means no VM: mark the PR ready and rely on CI.
3. Run `.github/scripts/ui-test-selection.sh --check` (or `scripts/check-ui-test-map.sh`) and confirm `FoodFormTests` is mapped and no warning is printed.
4. From the CI (or VM) result bundle, open the screenshots and confirm: New Food with 13 nutrient rows and a closed More Nutrients row; More Nutrients open with six rows; labelled Name and Brand with values; "Optional" in empty weight and volume fields; a flag reading "Brand: …"; the Energy caution; the "You already have…" row; Accessibility L shots without truncated labels in the food form.
5. Record a video of the iPhone New Food form being filled with Next only (`FoodFormTests` attachment or `xcrun simctl io booted recordVideo` on the Mac VM) and attach it to the PR.
6. Grep `HealthTracker/` for `NumberField(` callers outside `FoodForm` and confirm none opted into navigation, so other screens still show only Done.
7. State in the PR what isn't verifiable in CI or a VM (real-device keyboard feel, VoiceOver reading order on a device).

Screenshots: realistic seed data (a food such as "Plain Greek Yogurt" by Oikos for the duplicate, the stubbed scan's flagged draft for the review, the existing Check Label seed). States: New Food empty, New Food filled, More Nutrients open, duplicate row shown, Energy caution, scan review with a flag, Check Label. The `ui-evidence` label is added once the code is final (and CI re-run) for iPad shots, then removed.

## Documentation

- `docs/ui-text.md` glossary: add "More Nutrients" (the food form's collapsed nutrients; don't use "Other Nutrients", "Advanced") and "Show Food" (opens a food you already have from New Food's duplicate row).
- `CLAUDE.md`: extend the nutrient rule: "Add a nutrient by adding a case to `Nutrient` in HealthCore, and choose whether the food form always shows it (the exhaustive switch makes you)." Add to the duplicate rule that New Food from Foods also checks, offering only Show Food.
- `README.md`: in "Duplicate Foods", one sentence that New Food also points out a food you already have; nothing else in the README describes the form's layout.
- No AGENTS.md exists; CLAUDE.md is the AI-facing file.

## Resource Requirements

### Development Skills

SwiftUI forms and focus (`@FocusState`, keyboard toolbars, `submitLabel`), XCUITest, Swift Testing in HealthCore.

### Technical Infrastructure

Linux `swift test` for HealthCore; the Mac VMs (`scripts/mac-vm/run.sh`) and CI for app, HealthStore and UI tests. No new dependency.

## Integration Strategy

- **Plan 72** (discard confirmation): Show Food is a deliberate exit and must bypass the "Discard Changes?" prompt. Whichever plan lands second wires that up; if 72 lands first, this plan calls dismiss through whatever bypass 72 provides (or sets the form's dirty state aside before dismissing).
- **Plan 74** (scan trust): its "values to check" summary (B7) should reuse `LabelField`'s display name from this plan. If 74 lands first with its own field names, this plan reuses those instead of adding a second set.
- **Plan 75** (detail view): once it exists, `FoodsView`'s show action can open the food's detail; no change in the form.
- **Plan 70** (Faster Add Food): its New Food from Add Food can pass `NewFoodSheet` a show action that chooses the existing food for the amount step. Without an action the check doesn't run.
- **Plan 68** (servings and units): this plan leaves the Other Serving Sizes section alone and keeps it out of the Next chain.

## Notes

- Watch app: unaffected (no food form there).
- Siri's New Food opens the same `NewFoodSheet` through `FoodsView`, so it gets the duplicate check too; that's intended.

### Change Log

- 2026-12-16: Refinement: recorded plan 70's use of the show action, the keyboard button identifiers, the "Field: message" wording for messages that already name their field, and the Energy caution in Edit Food; added the UI test duration and budget lines for the new class.
- 2026-12-24: Checked against `origin/main` (80414ba) and adapted. Plans 68, 70, 72, 74 and 89 have shipped since the plan was written; 75, 76 and 81 haven't.
  - **Nothing comes or goes as a form row while typing (correction from #399, issue #365).** On the Mac, a section inserted or removed above a focused field takes its focus, and the match search re-runs as nutrition is typed, below it. Checked on a Mac VM with temporary changes: with the note in a section of its own, `FoodFormTests` fails ("food-name lost the keyboard focus: Plain Greek"); as a separate row in Name's section the test still passes, so the single row is a precaution (an inserted row has hung the iPad in `QuickCaloriesForm`), not a proven need. Keeping an empty row mounted would leave a blank row with separators, so "You already have…" sits inside the Brand row, and the Energy caution inside the Energy row: only the row's height changes. More Nutrients only opens or closes when the user (or a chosen value to check) opens it, and its rows are below the always-shown fields. `FoodFormTests` has a macOS stage that types, pauses while each appears and goes, and types on, in Name, Brand and Energy.
  - **Flag field names**: plan 74 already named the fields for "N values to check" (`LabelField.title` in `FoodForm.swift`), so flags reuse those names and HealthCore gets no second set. The basis is "Values Are", as the form's picker is, not "Serving". They are app strings, so Task 1's display-name test is dropped; `ScanFlowTests` still finds the flags.
  - **Values to check**: HealthCore's order for them now follows the form, with More Nutrients' fields last. Choosing one that's inside a closed More Nutrients opens it first.
  - **NumberField's opt-in** is only `showsDone: false`. The form's `.focused(_:equals:)` works from outside `NumberField`, as it already does in the weight, profile and quick calories editors, so no binding is passed in.
  - **Duplicate behaviour** stays as the existing `duplicateActions` for a scan's review plus a separate `showExisting` action for New Food, rather than one enum: a review does more with `duplicateActions` than list duplicates (barcode editing, sources), and its two call sites don't change. No name typed means no words to match, so there's no separate check for an empty name.
  - **Show Food and plan 72's guard**: the guard only intercepts Cancel and the swipe, so `FoodsView` closing the sheet (`sheet = nil`) already bypasses it. Nothing was added.
  - **Plan 70's New Food from Add Food** now exists and also uses `NewFoodSheet`. As the plan says, only Foods passes a show action, so Add Food doesn't look for duplicates yet.
  - **Other Serving Sizes** isn't changed beyond its Weight and Volume prompts, now "Optional" like the other number fields. Its fields stay out of the Next chain and keep their own Done.
  - **B22's evidence**: `ScanFlowTests` (plan 89) already photographs the scan review's flags at Accessibility L, so `FoodFormTests`' evidence test covers New Food, one flagged review and Check Label in one launch, on both seeds together.
  - **UI test map**: `FoodFormTests` leads the `foods` list and `FoodForm.swift`'s own line, but isn't in `scan`: its gate test scans nothing, and there it would only use up the cap of the classes that do.
  - **More Nutrients on the Mac**: rows inside a Mac form's disclosure group are packed into one row with no dividers, and only the triangle opens it. There the rows follow the group as ordinary form rows, indented, and a click anywhere on its row opens it.
  - **Long nutrient names**: a nutrient's name now takes the width it needs (it shared the row equally with the field, which cut "Polyunsaturated Fat" short) and wraps at accessibility sizes.
  - **Possible Duplicate at accessibility sizes**: the new scan review evidence showed "Update Existing" cut off at the row's edge, so its two buttons are now one above the other there.
  - `LoggingFlowTests` used Return to close Name's keyboard; Return now goes on to Brand, so it presses Done.
  - Tasks were carried out by one agent in dependency order, at the coordinator's request, so the task routing step wasn't used.

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: HealthCore food form rules] --> 003[Task 03: More Nutrients, flag names, Energy caution]
    002[Task 02: Keyboard navigation, labelled rows, prompts] --> 003
    003 --> 004[Task 04: Duplicate check in New Food]
    002 --> 005[Task 05: FoodFormTests and evidence]
    003 --> 005
    004 --> 005
    004 --> 006[Task 06: Docs]
```

### ✅ Phase 1: Rules and focus
**Parallel Tasks:**
- ✔️ Task 01: HealthCore food form rules
- ✔️ Task 02: Food form keyboard navigation, labelled rows and prompts

### ✅ Phase 2: Nutrition section
**Parallel Tasks:**
- ✔️ Task 03: More Nutrients, flag field names and the Energy caution (depends on: 01, 02)

### ✅ Phase 3: Duplicate check
**Parallel Tasks:**
- ✔️ Task 04: Duplicate check in New Food with Show Food (depends on: 03)

### ✅ Phase 4: Tests and docs
**Parallel Tasks:**
- ✔️ Task 05: FoodFormTests gate tests and accessibility-size evidence (depends on: 02, 03, 04)
- ✔️ Task 06: Document More Nutrients, Show Food and the new rules (depends on: 04)

### Post-phase Actions

Open the PR as a draft, run the Mac VM jobs (`packages`, `build`, `ios --changed`, `macos --changed`), then mark it ready and wait for CI. Add the `ui-evidence` label once the code is final for iPad screenshots, then remove it.

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully, with an independent code review still to do (see Code Review)
**Completed Date**: 2026-12-24

### Results

The food form always shows 13 nutrients and keeps the other six under More Nutrients. On iPhone and iPad, Return and a keyboard bar (Previous, Next, Done) go from field to field. Every field keeps its label, empty number fields say "Optional" or nothing, a scan's flags name their field, and an empty Energy says what it costs. New Food from Foods says when you already have the food, and Show Food goes to it without saving. The Change Log lists where this differs from the plan.

Checked on the Mac VMs: `packages`, `build` (no warnings), `ios --changed` and `macos --changed`, plus the classes the time cap deferred that use this form (`ScanFlowTests`, `DuplicateFoodTests`, `BarcodeTests`, `ScrollingTests`, `ReferenceFoodsTests`). HealthCore's 667 tests pass on Linux.

### Code Review

Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 5 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs. Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code blocked the shell command because writing files in this workspace needs your approval, and none was given. I didn't try another shell command to get around the prompt, and I didn't use a file editing tool, as you asked. This is the command that was blocked: ```bash printf 'strikethroo-readiness:6e0c3ad8-2b8d-44be-a937-b23b6430db77\n' > strikethroo-readiness.txt ``` To finish this, you can do one of the following: - **Approve it:** tell me to retry, then accept the permission prompt. - **Change the permissions:** if this probe runs non-interactively, start the session with a permission mode or allow rule that lets Bash write to the workspace. - **Run it yourself:** in Claude Code, type `!` followed by the command above. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.

### Noteworthy Events

- The review gate ran once, with `ANTHROPIC_MODEL=opus`, and no reviewer certified anything, so there were no findings to act on. An independent review is needed before merging. Its JSON line:

```json
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 5 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs.\nWarning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code blocked the shell command because writing files in this workspace needs your approval, and none was given. I didn't try another shell command to get around the prompt, and I didn't use a file editing tool, as you asked.\n\nThis is the command that was blocked:\n\n```bash\nprintf 'strikethroo-readiness:6e0c3ad8-2b8d-44be-a937-b23b6430db77\\n' > strikethroo-readiness.txt\n```\n\nTo finish this, you can do one of the following:\n- **Approve it:** tell me to retry, then accept the permission prompt.\n- **Change the permissions:** if this probe runs non-interactively, start the session with a permission mode or allow rule that lets Bash write to the workspace.\n- **Run it yourself:** in Claude Code, type `!` followed by the command above. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 5 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs. Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code blocked the shell command because writing files in this workspace needs your approval, and none was given. I didn't try another shell command to get around the prompt, and I didn't use a file editing tool, as you asked. This is the command that was blocked: ```bash printf 'strikethroo-readiness:6e0c3ad8-2b8d-44be-a937-b23b6430db77\\n' > strikethroo-readiness.txt ``` To finish this, you can do one of the following: - **Approve it:** tell me to retry, then accept the permission prompt. - **Change the permissions:** if this probe runs non-interactively, start the session with a permission mode or allow rule that lets Bash write to the workspace. - **Run it yourself:** in Claude Code, type `!` followed by the command above. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- **A regression the PR's own test selection would have deferred.** Choosing Fat or Energy under "values to check" stopped scrolling to it on the Mac. `ScanFlowTests`, which the 450-second cap defers for a change to `FoodForm.swift`, caught it when run by hand. The cause was a scroll identifier on a `Group` with an `if` in it; one plain container per nutrient row fixed it.
- **What takes the focus on the Mac**, measured with temporary changes: the "You already have…" note in a section of its own failed the new focus stage ("food-name lost the keyboard focus: Plain Greek"). As a row of its own in Name's section it passed.
- A click on a disclosure group's label does nothing in a Mac form, and rows inside the group are packed together. The form works around both.

### Necessary follow-ups

- Add Food's New Food (plan 70) could look for a food you already have too, and go on to its amount. It needs a decision on what the button does there.
- `FoodFormTests`' duration and budget lines come from single Mac VM runs. Replace them after a full run on `main`.
- Not verifiable here: the iPad, the feel of the keyboard on a real iPhone, a hardware keyboard on an iPad, and VoiceOver's reading order.
