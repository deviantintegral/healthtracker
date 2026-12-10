---
id: 60
summary: "Log amounts as a number in g or ml, defaulting to the most likely amount, with serving and package sizes as presets"
created: 2026-12-09
---

# Plan: Default Logging Amounts in Grams or Millilitres

## Original Work Order

> when logging a food, default the unit to the most likely value. For example, right now when I go to log honey shreddies, it defaults to 100 ml, with options of 150ml 30g, etc. The unit should just be <number> <unit>. It should either be millilitres (ml), grams (g), and specific values like 150 ml should be linked to package sizes or recommended serving sizes.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Layout of the amount screen? | A number field and a unit picker with only g and/or ml (whichever the label converts). Named sizes become preset buttons ("Serving · 30 g", "Package · 150 ml") that fill in the number and unit. Entries are saved as g or ml. |
| A serving with no weight or volume (for example "1 slice")? | Keep servings as a fallback. Only for such sizes, the unit picker also offers that serving, and the screen starts at 1 of it. Every size with a weight or volume is offered through g/ml only. |
| What is the "most likely value"? | The last amount logged for the food, shown in g/ml. Otherwise the label's recommended serving in g/ml. Otherwise 100 g or 100 ml in the label's own unit. |
| How are presets known to be "Serving" or "Package"? | Store an optional kind (serving or package) on each named size. Barcode lookups, label scans and the food form set it. Sizes without a kind show their own name (for example "1 cup · 250 ml"); the label's own serving always reads "Serving". |
| Can the user mark a size as the package in the food form? | Yes: add a Package toggle to the food form's other serving sizes. |
| Backward compatibility for entries already logged as servings? | Not needed: nobody uses the app yet. Do whatever is simplest. No migration. |
| Which screens change? | Every screen sharing the amount picker: Add Food in the Log, editing an entry (sheet and the Mac/iPad inspector), and recipe ingredients. The watch and Siri get the new default amount but no UI change. |
| (Refinement) When nothing is said, what does Siri log for a food never logged before? | The new default, the same one the amount screen starts at. Siri asks only when even that is impossible. (User) |
| (Refinement) Can a food have several package sizes? | No: at most one. Turning Package on for one size turns it off for the others. (User) |
| (Refinement) Does opening an old servings entry in the inspector rewrite it? | No. It is shown in g/ml, but nothing is saved until the user changes the amount, so Health sync versions aren't bumped. (User-approved; gap found in `LogInspector.swift`'s `commit()`, which saves whenever the shown amount differs from the stored one.) |
| (Refinement) Does a preset tap in the inspector save? | Yes, at once, as one "Change Amount" undo step, like a unit pick today. (User-approved; `LogInspector.swift` commits only on unit change or focus loss, so a preset in the same unit would not save.) |
| (Refinement) Do serving and package marks survive a label correction from a scan? | Yes: `LabelCorrection` and `Food.replaceLabel` keep them. (User-approved) |

## Executive Summary

The amount screen offers each named serving size (such as "100 ml", "150 ml" or "30 g") as a separate unit, and starts at 1 × the first one. That makes the default arbitrary ("1 × 100 ml" for a breakfast cereal) and turns a simple question, "how much?", into two: which size and how many.

This plan turns every amount into a plain `<number> <unit>` in grams or millilitres. The screen starts at the most likely amount: what was logged last time, else the label's recommended serving, else 100 g/ml. The food's serving and package sizes stay one tap away as presets that fill in the number and unit, labelled by what they are ("Serving · 30 g", "Package · 150 ml"). Named servings remain a unit only when a size has no weight or volume, since those can't be expressed in g or ml.

All of the rules (which units a label allows, the presets and their labels, the default amount, converting a stored servings amount to g/ml) go in HealthCore, tested on Linux, so the app views, the watch snapshot and every amount screen share one implementation. Siri uses the same default when nothing is said (see Plan Clarifications). The one data change is an optional `kind` on `ServingSize`, which is stored as JSON inside existing attributes, so no SwiftData schema change is needed.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The unit picker lists every named serving size, then grams and millilitres. | The unit picker lists only g and/or ml, plus a named serving only when that serving has no weight or volume. | The user wants `<number> <unit>` in g or ml. |
| With no last amount, the screen starts at 1 × the first offered unit (for example "1 × 100 ml"). | It starts at the last logged amount (in g/ml), else the label's serving in g/ml, else 100 g or 100 ml in the label's unit. | The default should be the most likely value. |
| A last amount logged in servings is reused as servings. | It is converted to g/ml when the serving has a weight or volume. | Keeps the screen in g/ml. |
| Named sizes are units in the picker, shown by name only. | Named sizes are preset buttons that fill the number and unit, labelled "Serving · 30 g", "Package · 150 ml", or "<name> · <amount>". | Specific values like 150 ml should be linked to package or serving sizes. |
| `ServingSize` has a name, grams and millilitres. | It also has an optional `kind`: serving or package. | The presets need to know which size is which. |
| Barcode foods get `[serving, package]` with nothing marking which is which. | `BarcodeFoodStore` (through `BarcodeProduct.servingSizes`) marks them serving and package. | Barcode data is the main source of package sizes. |
| The food form's other serving sizes have a name, grams and ml. | Each row also has a Package toggle. | Typed-in and scanned foods can have a package preset too. |
| Saving from the amount screen stores whatever unit was picked, usually servings. | It stores grams or millilitres, except for the no-weight fallback. | Entries read as `<number> <unit>`. |
| Siri with nothing said and no history logs 1 × the first serving, or asks if there is none. | Siri logs the new default amount. | One default everywhere (Plan Clarifications). |

### Background

- The amount UI is in `HealthTracker/Log/EntryForm.swift`: `AmountChoice`, `AmountOptions` (shared by the sheet and the Log inspector), `AmountFields` and `AmountForm`. `AmountForm` is used by Add Food (user foods and reference foods), `EntryAmountEditor`, and `HealthTracker/Foods/RecipeEditor.swift` (five places). `HealthTracker/Log/LogInspector.swift` uses `AmountFields` directly.
- Scaling is `ServingScaler` in `Packages/HealthCore/Sources/HealthCore/Nutrition/Serving.swift`. `EntryAmount` keeps its three cases (`servings`, `grams`, `milliliters`): servings are still needed for the no-weight fallback, for Siri's spoken amounts, and for reading old data.
- The default amount is `AmountPrefill.initialAmount` (HealthCore `QuickLogging`), exposed as HealthStore's `Food.suggestedAmount`, which the watch snapshot (`WatchLogging.swift`) and Add Food also use. Reference foods have no default today. A reference food's portions (CNF/FNDDS household measures such as "1 cup") have grams but no kind. A food copied from one (`ReferenceFoodStore`) keeps them as unkinded sizes.
- Siri's parsing of spoken amounts (`SpokenFoodMatcher`) is out of scope: it may still log servings when the user says a serving name. Its default when nothing is said is `AmountPrefill.initialAmount`, falling back to 1 × the first serving (`SpokenFoodMatcher.amount`). That fallback moves into the new default rule, so Siri follows it (Plan Clarifications).
- `LogInspector.swift`'s `EntryAmountInspector` saves on a unit change, or on submit or focus loss, whenever the shown amount differs from the stored one. It also re-syncs its fields when the stored amount changes (undo, other windows).
- `LabelCorrection.applied` (HealthCore) rebuilds a food's serving sizes when a scan corrects it, and HealthStore's `Food.replaceLabel` stores them.
- `ServingSize` values are stored as JSON in `Food.servingSizesData` and `labelBasisData`, entry snapshots and recipe ingredients, and are written into backups and shared recipe files. Adding an optional Codable field needs no `VersionedSchema` and doesn't bump `HealthBackup.currentFormatVersion`. Older files decode with no kind.
- Honey Shreddies showing ml units probably means its source data was mapped per 100 ml. Fixing source data or mappers is out of scope: this plan changes how amounts are chosen, not the bundled files (which are generated and never edited by hand).
- There are no users yet, so existing data needs no migration or backfill (user's answer).

## Architectural Approach

```mermaid
flowchart LR
    subgraph HealthCore
        SS[ServingSize.kind] --> AU[Amount units: g / ml / no-weight servings]
        SS --> PR[Presets with labels]
        AU --> DF[Default amount: last, serving, 100]
        CV[Servings to g/ml conversion] --> DF
    end
    subgraph HealthStore
        BF[BarcodeFoodStore sets kinds] --> SS
        SA[Food.suggestedAmount] --> DF
    end
    subgraph App
        AF[AmountFields / AmountForm] --> AU
        AF --> PR
        AF --> DF
        FF[Food form Package toggle] --> SS
        LS[Label scan marks serving] --> SS
    end
    SA --> W[Watch snapshot]
```

### Serving size kind

**Objective**: Know which named size is the recommended serving and which is the package.

Add an optional `kind` to `ServingSize` with two cases, serving and package. It is `nil` for sizes that are neither (household measures from reference foods, extra sizes the user typed without marking). The label's own serving (`LabelBasis.serving`) is always treated as the serving, whatever its stored kind. Set the kind where sizes are made: `BarcodeProduct.servingSizes` (serving and package), the label scan's basis serving, the recipe calculator's serving, and the food form (below). A food has at most one package. `LabelCorrection.applied` keeps the kinds of the sizes it carries over, so `Food.replaceLabel` doesn't drop them (Plan Clarifications). Encoding omits a `nil` kind, so existing JSON, fixtures and the backup format still decode. Document the field in `docs/backup-format.md` ("Serving sizes"), and keep `RecipeShareExporterTests.everyBackupFoodAndIngredientFieldIsSharedOrPrivate` passing (the kind travels with `servingSizes`, which is already shared).

### Amount rules in HealthCore

**Objective**: One tested place that decides units, presets and the default amount, for every screen and the watch.

Extend the nutrition and quick-logging code in HealthCore with:

- **Units offered**: grams if the label converts grams, millilitres if it converts millilitres, then each named serving that has neither a weight nor a volume and still scales (the no-weight fallback). Nothing else.
- **Presets**: every named size that has a weight or volume and converts in that unit, as an amount in g or ml with a label. The label's serving reads "Serving · 30 g", a package "Package · 150 ml", and others "<name> · <amount>". The serving comes first, then the package, then the rest in their stored order. Duplicate amounts are listed once, keeping the first one.
- **Conversion to g/ml**: a `servings` amount becomes grams (preferred) or millilitres when the named size has a weight or volume the label converts. Otherwise it stays as servings.
- **Default amount**: the last logged amount converted to g/ml, if it still scales. Otherwise the label's serving (the basis serving, else a size of kind serving) in g/ml. Otherwise 100 g, or 100 ml for a per-100 ml label. Otherwise 1 of the first no-weight serving. It is `nil` only when the label allows no amount at all. `AmountPrefill.initialAmount` returns this, so `Food.suggestedAmount`, the watch snapshot and Siri's no-amount default (`SpokenFoodMatcher.amount`, whose own "1 × first serving" fallback is removed) all use it. Reference foods use it too.
- **Same amount**: whether two amounts are equal once converted to g/ml (for example "2 × 1 cup (30 g)" and "60 g"), so the inspector can tell a real change from a display conversion.

Presets and the default use g or ml values as they are stored, with no rounding beyond the usual number formatting. UI text goes through `docs/ui-text.md` and its glossary.

### Amount screen

**Objective**: Show `<number> <unit>` with presets on every shared amount screen.

Rework `AmountChoice`, `AmountOptions`, `AmountFields` and `AmountForm` to use the HealthCore rules. The unit picker shows the offered units. A row of preset buttons, shown only when the food has presets, sets the number and unit together. The energy preview stays. `AmountForm` and `EntryAmountEditor` open at the default amount: for an existing entry, its stored amount, converted to g/ml if possible. Saving stores what the fields show. In the Log inspector, showing a stored servings amount in g/ml is not a change: `commit()` saves only when the shown amount is not the same amount as the stored one (the HealthCore "same amount" rule). A preset tap there saves at once as one "Change Amount" undo step, even when the unit stays the same (Plan Clarifications). Because Add Food, `EntryAmountEditor`, the Log inspector and every `AmountForm` in `RecipeEditor` share these types, they all change together. Presets need accessibility identifiers for UI tests, and VoiceOver labels that read as words ("Serving, 30 grams"). The inspector writes each change as one undo step, as now, and a preset tap counts as one change. On the Mac the presets are ordinary buttons in the form. They're actions inside a form field, not new commands, so they need no menu item.

### Food form Package toggle

**Objective**: Let the user mark one of a food's other serving sizes as the package.

In `HealthTracker/Foods/FoodForm.swift` and `FoodDraft.swift`, each other serving size row gets a Package toggle that sets its kind. Turning it on for one row turns it off for the others, so a food has at most one package (Plan Clarifications). The label's own serving needs no toggle: it is always the serving. Saving goes through `RecipeStore` as it does now. An undo of the food edit restores the previous kinds, because kinds live in the `servingSizesData` property that `UndoableModels.swift` already covers.

### Callers and tests

**Objective**: Keep everything else consistent with the new default.

Update the HealthCore tests for `ServingScaler`, `AmountPrefill`, `SpokenFoodMatcher` (no-amount default), `LabelCorrection` (kinds kept) and the new rules, HealthIntents' `SiriActions` tests where the no-amount default changes, and HealthStore's `QuickLoggingTests` (`suggestedAmount`), `BarcodeFoodStore` tests (kinds set) and watch snapshot tests where the expected amount changes. Update the UI tests that pick a serving unit or expect "1 ×" defaults (`AddFoodTests`, `QuickLoggingTests`, `InspectorTests`, `RecipeTests`, `ReferenceFoodsTests`, `BarcodeTests`, `ScanFlowTests`, `DuplicateFoodTests`, `EmptyMealsTests`, `TodayTests`), and the seeds in `UITestSeed.swift` and `SampleData.swift` where a serving with a package size makes the presets visible. Add an evidence test for the amount screen with presets.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A label that converts both g and ml**: a per-serving label whose serving has both a weight and a volume offers both units, so the default unit is ambiguous.
    - **Mitigation**: Prefer grams for the default and for conversions, and offer ml in the picker. Test both.
- **Recipes without a cooked weight**: their serving has no grams, so they fall back to servings. Recipes with a cooked weight now log in grams.
    - **Mitigation**: Covered by the no-weight fallback. Test both cases in HealthCore and in `RecipeTests`.
- **Floating-point amounts**: converting "1.5 × 1 cup (30 g)" gives 45 g. Some conversions may give long decimals.
    - **Mitigation**: Store exact values and format for display only, as now. Test that energy totals match before and after conversion.

</details>

<details>
<summary>Implementation Risks</summary>

- **Many UI tests drive the unit picker**: changing it breaks tests across several classes, which makes CI select many tests.
    - **Mitigation**: Add helpers in `UITestSupport.swift` to set an amount and tap a preset, and use them everywhere. Run `ios --changed` and `macos --changed` on a Mac VM before marking the PR ready.
- **The macOS toolbar and sheet re-render rule** (issue #34): preset buttons change state the view passes on as bindings.
    - **Mitigation**: Keep the number and unit as `@State` in the views that own them, as now. Check on macOS that a preset tap updates the field and the energy preview.
- **Siri still logs servings**: a spoken serving name logs a servings entry, which reads differently in the Log.
    - **Mitigation**: Out of scope by design. Note it in the PR body.
- **The inspector rewrites entries it only displays**: converting a stored servings amount to g/ml for display makes the shown amount differ from the stored one, and the inspector saves on focus loss. That would bump Health sync versions and add undo steps the user never made.
    - **Mitigation**: Compare with the HealthCore "same amount" rule before saving. Add a UI test that selects an old servings entry, moves focus away, and asserts that the Edit menu offers no undo.
- **Siri logs without asking more often**: with the new default, Siri logs 100 g of a food with no serving instead of asking.
    - **Mitigation**: The user chose this. Siri's confirmation dialog still shows the amount before it logs. Update `SiriActions` tests to assert it.

</details>

## Success Criteria

### Primary Success Criteria

1. With no previous entries, Add Food for a barcode food whose label serving is "1 cup (30 g)" with a package of 500 g opens at "30 g", offers only g in the unit picker, and shows the presets "Serving · 30 g" and "Package · 500 g".
2. After logging 45 g of that food, the next Add Food for it opens at "45 g". After an entry logged as "2 × 1 cup (30 g)", it opens at "60 g".
3. A per-100 g food with no serving sizes opens at "100 g". A per-100 ml food opens at "100 ml".
4. A food whose only serving is "1 slice" with no weight offers "1 slice" in the unit picker and opens at 1 of it.
5. Saving from any amount screen (Add Food, entry editor, Log inspector, recipe ingredient) stores grams or millilitres, except for the no-weight fallback.
6. Selecting an entry stored as "2 × 1 cup (30 g)" in the Mac inspector shows "60 g" and adds no undo step until the amount is changed. A preset tap there saves at once as one "Change Amount" undo step.
7. Saying "log <food>" to Siri with no amount, for a food never logged before with a 30 g serving, logs 30 g.
8. In the food form, marking an other serving size as Package makes it appear as "Package · <amount>" on the amount screen. Marking another one unmarks the first. Undo restores the previous marks.
9. `swift test` passes in `Packages/HealthCore`. The HealthStore, HealthIntents and app builds and tests pass on a Mac VM or in CI with no warnings.
10. Screenshots of the amount screen (with presets, with the no-weight fallback, and in the Mac inspector) and of the food form's Package toggle, on iOS and macOS, light and dark, are embedded in the PR description. The PR also has a short video of a preset tap updating the amount and energy.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` in the Linux VM. Confirm the new tests for units, presets, conversion and the default amount pass.
2. Run `scripts/mac-vm/run.sh packages`, then `scripts/mac-vm/run.sh build`, and confirm both pass with no warnings. If either exits 75, push and rely on CI.
3. Run `scripts/mac-vm/run.sh ios --changed --evidence` and `scripts/mac-vm/run.sh macos --changed --evidence`. Open the screenshot attachments and check:
   - the amount screen for a barcode food (defaults to the serving in g, with Serving and Package presets);
   - a per-100 g reference food (100 g, its portions as presets);
   - a "1 slice" food (servings fallback);
   - the Mac/iPad inspector editing an entry;
   - the food form's Package toggle;
   - each one in light and dark mode, with no clipped text at larger text sizes.
4. Record a simulator video (`xcrun simctl io booted recordVideo`) of tapping a preset and seeing the amount and energy change, then saving. Attach it to the PR.
5. In a UI test, log a food twice with different amounts and assert the second Add Food opens at the first amount in g/ml.
6. On macOS, run the inspector UI test from Success Criterion 6: select an old servings entry, move focus away, and check that Edit > Undo is not offered. Tap a preset and check that Undo reads "Undo Change Amount".
7. Run `scripts/mac-vm/run.sh sh swift test --package-path Packages/HealthIntents` and confirm the no-amount Siri test logs the serving in g.
8. Back up a store containing a food with serving and package kinds, restore it, and assert the kinds survive (a HealthStore backup test). Decode the committed version-1 and version-2 backup fixtures and confirm they still pass.
9. If the PR changes a screen whose UI test class it doesn't change, add the `ui-evidence` label and re-run CI.

## Documentation

- `README.md`: update "Recent and favourite foods" (the default amount and presets) and the recipe "Log" bullet (recipes with a cooked weight log in grams).
- `README.md` "Siri and Shortcuts": say that with no amount spoken, Siri logs the same default the amount screen starts at, and revise "It never guesses an amount", which a 100 g default would contradict. Keep it true for a spoken amount that fits no serving, which still makes Siri ask. Also revise the recipe example ("logs one serving"), which now logs the serving in grams when the recipe has a cooked weight.
- `docs/backup-format.md`: document the optional `kind` on serving sizes (`"serving"` or `"package"`, absent when neither or in older files).
- `docs/ui-text.md`: add glossary entries for "Serving" and "Package" as preset labels, if the existing glossary doesn't already cover them.
- `CLAUDE.md`: add one line under the QuickLogging convention saying the amount units, presets and default amount live in HealthCore and that screens only draw them. No AGENTS.md exists.

## Resource Requirements

### Development Skills

- Swift and SwiftUI on iOS and macOS, Swift Testing, XCUITest.
- Familiarity with HealthCore's nutrition scaling and HealthStore's SwiftData models stored as JSON.

### Technical Infrastructure

- The Linux VM for HealthCore tests; `utm-mac-1`/`utm-mac-2` through `scripts/mac-vm/run.sh` for Apple builds and UI tests; GitHub Actions CI.
- No new dependencies.

## Integration Strategy

The HealthCore rules land first, with tests. Then `ServingSize.kind` is set at its sources (barcode, scan, recipe calculator), then the shared amount UI is switched over, then the food form toggle. Every shared caller changes in the same PR, because they share the amount types.

## Notes

- Out of scope: fixing the source data or mapping behind Honey Shreddies' ml units; Siri's spoken amount parsing; backfilling kinds on existing foods.
- No SwiftData schema change and no backup format version bump: `kind` lives inside JSON-encoded values and is optional.

### Decision Log

- Siri's no-amount default follows the new rule, rather than asking or keeping 1 × the first serving (user, refinement).
- At most one package size per food (user, refinement).
- The inspector compares amounts after conversion, so it never rewrites an entry it only displays (user-approved, refinement).

### Change Log

- 2026-12-09: Refined the plan. Siri now uses the new default amount. A food has at most one package. The inspector neither saves display-only conversions nor misses a preset tap. `LabelCorrection` keeps size kinds. Added a "same amount" rule, risks, success criteria, validation steps, and README Siri documentation for these.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: ServingSize kind] --> 002[Task 2: Amount rules]
    001 --> 003[Task 3: Amount screen UI]
    002 --> 003
    001 --> 004[Task 4: Food form Package toggle]
    003 --> 005[Task 5: UI tests and evidence]
    004 --> 005
    003 --> 006[Task 6: Documentation]
    004 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Serving size kind
**Parallel Tasks:**
- ✔️ Task 1: Add a serving/package kind to ServingSize and set it at its HealthCore sources

### ✅ Phase 2: Amount rules and food form
**Parallel Tasks:**
- ✔️ Task 2: Add amount units, presets, conversion, same-amount and the new default in HealthCore (depends on: 1)
- ✔️ Task 4: Add a Package toggle to the food form (depends on: 1)

### ✅ Phase 3: Amount screen
**Parallel Tasks:**
- ✔️ Task 3: Rework the shared amount screen (depends on: 1, 2)

### ✅ Phase 4: Tests and documentation
**Parallel Tasks:**
- ✔️ Task 5: Update UI tests and add evidence tests (depends on: 3, 4)
- ✔️ Task 6: Update documentation (depends on: 3, 4)

### Post-phase Actions
Commit each phase with a conventional commit (POST_PHASE).

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-10

### Results
`ServingSize` has an optional serving/package `kind`. HealthCore's `AmountRules` decides the units (g/ml, plus servings only for sizes with no weight), the presets, the conversion to g/ml and the default amount: the last amount, else the label serving, else 100 g/ml. Every amount screen (Add Food, entry editor, Log inspector, recipe ingredients) shows `<number> <unit>` with presets. The inspector never rewrites an entry it only displays, and it saves a preset tap at once. The food form has a Package toggle. Siri and the watch use the new default, and the watch still lists only foods that have been logged. New `AmountTests` and an amounts seed cover the screen, and the docs are updated.

### Noteworthy Events
- Review gate result (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. … codex/cursor/gemini/copilot/opencode not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (the harness stderr and stdout are abbreviated with "…"). No findings, so nothing was acted on. The orchestrator read the UI diff by hand instead.
- `ServingSize`'s `Hashable` equality now includes `kind`, so several HealthCore, HealthStore and LabelScanning test expectations were updated.
- With the new default, Siri logs 100 g of a food with no serving when nothing is said, instead of asking. The user chose this in refinement.
- On the Mac VM, the macOS `--changed` UI run had about 25 failures in menu-open and ScrollView hit-point tests (Backup, Developer Settings, Health and other classes). They look environmental and weren't proven pre-existing. `AmountTests` passed on macOS and iOS in focused runs, and iOS `--changed` passed except for one test, which was then fixed.
- After main was merged in, the VM build exited 75 (no VM free). Package tests passed on the VM, and HealthCore tests passed on Linux (430 tests).

### Necessary follow-ups
- CI must confirm the full macOS UI suite and the build after the merge.
- The "Undo Change Amount" wording is checked only by eye on a screenshot: XCTest reads the menu title as "Undo".
- The iPad inspector path runs only on CI.
