---
id: 68
summary: "Log any named size (1.5 servings) as a unit, offer mL for foods whose source measures a volume, and default to the food's usual unit"
created: 2026-12-16
---

# Plan: Servings and Millilitres in Amount Entry

## Original Work Order

> Logging food amounts is hard. For example, I should be able to log "1.5 servings" and not just a metric value. When I go to log something like Milk, fluid, partly skimmed, the only unit available is grams. Yet, most would use mL. I should at least have the choice, and foods should default to the most common unit first (weight, volume, or servings).

## Plan Clarifications

| Question | Answer |
| --- | --- |
| How are named sizes offered? | In the unit picker alongside g and mL ("Serving (30 g)", "1 cup (244 g)"), and the user can type 1.5 of any of them. (**User**) |
| Do plan 60's preset buttons stay? | No. Every size they offered is now a unit in the picker, so they would only duplicate it. Picking a named size starts at 1 of it, which is what a preset tap did. (**Coordinator**: the user's lean was to keep presets only if they don't duplicate the picker; they would.) |
| How are reference portions shown, and how are fractions entered? | Under their household names, with easy fractional entry. (**User**) The amount row gets a stepper that moves by ½ while the unit is a named size; typing still takes up to two decimals. (**Coordinator**: a stepper is the standard iOS and macOS control for a small count, is VoiceOver-adjustable, and adds no extra rows or buttons; quick-choice buttons would bring back the preset row this plan removes.) |
| When is mL offered? | Only when the food's own data relates a volume to a weight (CNF "250 ml" = 257.819 g), using that measured ratio. Never a guessed density; foods without such a measure don't get mL. (**User**) |
| Which source measures count as a volume? | A portion whose name is only a volume: "250 ml", "15 ml", and in USDA data "1 cup", "0.5 cup", "1 fl oz", "1 tbsp"/"1 tablespoon", "1 tsp"/"1 teaspoon", "1 pint", "1 quart", "1 cup (8 fl oz)". USDA's customary units are converted at their US definitions (1 cup = 236.588 ml); that is a unit definition, not a density, and the weight still comes from the source. A qualified measure ("250 ml chopped", "1 cup, diced"), a container ("1 can (284 ml)") or a dry amount ("amount to make 250ml") keeps its grams only, because its volume isn't the volume of the food as eaten. (**Coordinator**) |
| What happens to names like "amount to make 250ml"? | They stay as they are, with grams and no mL, and remain in the unit picker under their source name. Renaming or dropping odd portion names is deferred to issue #306. (**Coordinator**: renaming source text is a separate data-quality change; nothing here depends on it.) |
| Which ratio is used when a food has several volume measures? | The first size, in the food's stored order (the label's serving first), that has both a weight and a volume. CNF's and USDA's measures for one food agree to within rounding. (**Coordinator**) |
| Are sizes named only by a metric amount ("100 ml", "250 ml", "30 g") listed as units? | Not when the matching g or mL unit is offered: "1.5 × 250 ml" only restates 375 mL. A size with a kind (the label's serving, a package) is always listed. (**Coordinator**) |
| What is the default unit? | The unit last used for that food; else the label's serving if it has one; else volume for liquids; else grams. The default quantity follows plan 60's rule in that unit. Siri and the watch keep using the shared default (`AmountPrefill`, `Food.suggestedAmount`). (**User**) |
| What does "the label's serving" start at? | One of it: the unit is the serving ("Serving (30 g)"), quantity 1. This replaces plan 60's start at "30 g". (**User**, decision 4: "label serving if any" is a unit.) |
| How does the rule tell a liquid? | mL must be offered (by the label or a measured ratio), and the first part of the food's name (before any comma) must contain a drink word (milk, juice, beverage, drink, water, coffee, tea, soda, cola, beer, wine, liqueur, alcohol, cocktail, smoothie, shake, milkshake, kefir, nectar, lemonade, broth, soup, kombucha, fluid) and no part a dry word (powder, powdered, dry, dried, mix, flakes). The independent review found that matching the whole name made "Cheese, ricotta, whole milk" and "Tuna, canned in water" drinks. The rule lives in HealthCore. (**Coordinator**: the food group isn't stored on a copied `Food`, so the rule can only use data every food has; a wrong guess costs one unit change, after which the last-used unit wins.) |
| How does a unit change treat the number? | Picking a named size starts at 1 of it. Picking g or mL shows the current amount in that unit, rounded to a whole number. (**Coordinator**: keeps the energy the same when moving to a metric unit, and gives the natural "1 serving" when moving to a size.) |
| How are named-size amounts stored? | As servings of that size (`EntryAmount.servings`), so the Log reads "1.5 × Serving" and the next Add Food starts in that unit. No schema change: `EntryAmount` already has the case. This reverses plan 60's "entries are saved as g/ml". (**User**, decisions 1 and 4.) |
| How do logged amounts read? (UX finding A22) | One of a named size reads as its name alone ("¾ cup (175 g)"), more as "1.5 × ¾ cup (175 g)". Recent shows the last amount in the unit it was logged in, which is also where the amount screen opens. Pluralising names ("2 slices · 70 g") is deferred to issue #306. (**Coordinator**: pluralising free-text names needs its own rule; the consistency part comes free with the last-used unit.) |
| Long names on the amount screen? (UX finding A11) | iOS uses an inline title, and the form's first row shows the full name, wrapping, with the brand when there is one. (**Coordinator**) |
| Which nutrients does the amount screen preview? (UX finding A12) | Energy, then protein, carbohydrate and fat for the entered amount, when the label has them, scaled by the same factor. (**Coordinator**: the finding's recommendation; all nutrients would crowd the form.) |
| The confirm button's verb? (UX finding A19) | "Log" in Add Food, "Save" when editing an entry or a recipe ingredient. (**Coordinator**: the glossary's verb for logging; recipe ingredients aren't logged.) |
| Reference rows' energy per portion, and the iPhone entry editor's extras? (UX findings A23, A17) | Deferred to issues #307 and #308; this plan only adds the nutrient preview, which the entry editor shares. (**Coordinator**) |
| (Refinement) Does the measured ratio change anything besides the amount screen? | Yes, deliberately: `canScale` feeds `RelogRule`, `IngredientMatcher`, stale-ingredient checks and the recipe calculator, which now accept g↔mL for foods with a measure. All of them only gain conversions; none that worked before changes. HealthCore tests cover a relog and an ingredient match through a ratio. (auto-resolved: callers found by grep for `canScale`/`factor(for:`) |
| (Refinement) Where is the "1 ×" text rule? | Siri's `SiriAnswers.amount` already reads one serving as its name; the app's `displayText` is changed to match. No new HealthCore type. (auto-resolved) |
| (Refinement) Does the reference food detail change? | No: it keeps listing portions with grams. (assumption: the user asked about logging, not the detail view) |
| Backward compatibility for foods copied from reference foods before this change? | Not needed: nobody uses the app yet (as in plan 60). Newly copied foods carry the mL measures. No migration or backfill. (**Coordinator**, following plan 60's user answer.) |

## Executive Summary

Plan 60 made every amount a number in grams or millilitres, with named sizes as preset buttons. That works for weighing, but not for "one and a half servings" or "a glass of milk": the user must convert in their head, and reference foods like CNF's "Milk, fluid, partly skimmed" offer only grams even though the source data says 250 ml of it weighs 257.819 g.

This plan puts every named size back in the unit picker next to g and mL, with a ½ stepper for named sizes so 1½ is one tap. It offers mL whenever a food's own data measures a volume against a weight, and converts using that measured ratio, never a guessed density. The reference catalogue's generator records the volume of portions named only by a volume ("250 ml", USDA's "1 cup"), so bundled foods gain mL without any hand-edited data. The default unit becomes the one last used for the food, else its label serving, else mL for liquids, else grams.

All of the rules (units offered, measured ratios, the default, the liquid signal, unit switching, the ½ step) live in HealthCore and are tested on Linux. The app's shared amount fields only draw them, so Add Food, the entry editor, the Log inspector and recipe ingredients change together, and Siri and the watch follow the same default. No SwiftData schema or backup format change is needed.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The unit picker offers g and/or ml, plus servings only for sizes with no weight or volume. | It offers g and/or mL, then every named size: the label's serving, the package, then the others ("Serving (30 g)", "Package (500 g)", "1 cup (244 g)"). Sizes named only by a metric amount are left out when that unit is offered. | The user wants to log 1.5 servings, or 1 cup, directly. |
| Named sizes are preset buttons below the field. | No preset buttons. A ½ stepper sits beside the number while the unit is a named size. | Presets would duplicate the picker; fractions should be easy. |
| `ServingScaler` converts g↔g or ml↔ml only. | It also converts g↔ml through the first size with both a weight and a volume (a measured ratio). | mL for milk, from the source's own measure. |
| The reference catalogue stores portions as `[name, grams]`, so CNF's "250 ml" loses its volume. | Portions named only by a volume store `[name, grams, ml]`, set by the mappers through `PortionRules`. | The catalogue must carry the measured volume. |
| Default: the last amount converted to g/ml, else the label serving in g/ml, else 100 g/ml. | The last amount in the unit it was logged in, else 1 × the label's serving, else 100 ml for liquids (or a per-100 ml label), else 100 g, else 100 ml, else 1 of the first serving. | The default unit should be the food's usual one. |
| Saving a named size isn't possible unless it has no weight. | A named size saves as servings of it. | Entries read as what was eaten ("1.5 × Serving"). |
| The Log inspector compares amounts after converting to g/ml. | It compares the stored and shown amounts as they are. | A unit change is a real change now. |

### Background

- `ServingSize(name, grams?, milliliters?, kind?)`, `LabelBasis`, `EntryAmount` and `ServingScaler` are in `Packages/HealthCore/Sources/HealthCore/Nutrition/Serving.swift`. Plan 60's `AmountRules`, `AmountUnit` and `AmountPreset` are in `Nutrition/AmountRules.swift`; `AmountPrefill.initialAmount` (in `QuickLogging/QuickLogging.swift`) wraps `AmountRules.defaultAmount`. HealthStore's `Food.suggestedAmount` (`QuickLogging.swift`), the watch snapshot and Siri's `SpokenFoodMatcher.amount` all use it.
- Reference foods are per 100 g. The catalogue (`ReferenceFood.swift`, `Portion` coding) stores portions as `[name, grams]`. `CNFMapper`, `FDCMapper` and `FNDDSMapper` build portions with grams only; `PortionRules` only drops meaningless names. CoFID has no portions. The barcode files and their mappers already store volumes for ml products and aren't regenerated here.
- `ReferenceFoodStore.food(for:in:)` copies portions into the user's `Food` as serving sizes, so new copies carry the volumes.
- `IngredientMatcher` (recipe import) checks fit with `ServingScaler.canScale`. With measured ratios, a "250 ml milk" line can now fit a reference milk; that is a source measure, consistent with its "never a guessed density" rule. Its comment and the README sentence change to say so.
- The amount UI is `AmountUnit` labels, `AmountOptions`, `AmountFields`, `AmountForm` and `EntryAmountEditor` in `HealthTracker/Log/EntryForm.swift`, `EntryInspector` in `HealthTracker/Log/LogInspector.swift`, and five `AmountForm`s in `HealthTracker/Foods/RecipeEditor.swift`. `AmountTests` (plan 60) drives the presets; `UITestSupport.swift` has `chooseUnit`, `setAmount` and a preset helper.
- Another agent is changing reference search ranking (plan 67) in `ReferenceCatalogue` scoring. This plan doesn't touch that code.
- `NumberField` already accepts two decimals.

## Architectural Approach

```mermaid
flowchart LR
    subgraph Generator[ReferenceFoodSources]
        PR[PortionRules.milliliters] --> MAP[CNF / FDC / FNDDS mappers]
        MAP --> JSON[ReferenceFoods.json: name, grams, ml]
    end
    subgraph HealthCore
        JSON --> RF[ReferenceFood portions]
        SC[ServingScaler: measured g/ml ratio]
        AR[AmountRules: units, labels data, default, switching, half step]
        LQ[Liquid name rule] --> AR
        SC --> AR
    end
    subgraph Uses
        AR --> UI[AmountFields: picker + stepper]
        AR --> AP[AmountPrefill / Food.suggestedAmount]
        AP --> W[Watch snapshot]
        AP --> S[Siri default]
    end
```

### Measured volume in the reference catalogue

**Objective**: Keep the source's volume for portions that are only a volume, so mL can be offered from measured data.

Add a rule to `PortionRules` that returns the millilitres a portion name states, or nil. It matches names that are only a number and a volume unit: "ml" for every source, and USDA's customary units (cup, fl oz, tbsp/tablespoon, tsp/teaspoon, pint, quart, and "1 cup (8 fl oz)") at their US definitions, applied only in the FDC and FNDDS mappers. It never matches a qualified, container or "amount to make" name. The CNF, FDC and FNDDS mappers set `milliliters` on those portions; grams and names are unchanged, and no nutrient value is touched. `ReferenceFood`'s portion coding writes a third array element when a portion has a volume and reads two or three elements; `formatVersion` stays 1 because the app and its catalogue ship together. Regenerate `ReferenceFoods.json` with `ReferenceFoodsGenerator` and check the diff only adds volumes to portions. Millilitres are rounded to three decimals.

### Measured ratios in scaling

**Objective**: Let grams and millilitres convert through a food's own measure.

`ServingScaler.factor` gains one fallback: when an amount's unit doesn't match the label (ml against per 100 g, grams against per 100 ml, or a per-serving label whose serving lacks that unit), it converts through the first size, label serving first, that has both a positive weight and a positive volume. Servings of a size with only the other unit convert the same way. Nothing else changes: with no such size, those amounts still throw `notConvertible`. `canScale` follows automatically, so `RelogRule`, `IngredientMatcher` and the recipe calculator gain the same conversions.

### Amount rules

**Objective**: One tested place for the units, the default, unit switching and the ½ step.

Rework `AmountRules`:

- **Units**: grams if they scale, millilitres if they scale, then every named size that scales, ordered serving, package, others (stored order), skipping a size whose name is only a metric amount when that metric unit is offered, unless it has a kind. A lookup returns each named unit's size and whether it is the serving or package, so the app can label it (the serving and package always by their kind, even when the size's own name is "30 g"; "Serving (30 g)", "Package (500 g)", "1 cup (244 g)", or the bare name when it already contains its amount). Weight is shown when the size has one, else volume.
- **Default** (`defaultAmount(lastAmount:)`, with the food's name passed to `AmountRules`): the last amount as logged, if it still scales; else 1 of the label's serving (the per-serving basis's serving, else a size of kind serving); else 100 ml for a per-100 ml label or a liquid; else 100 g; else 100 ml; else 1 of the first named size; else nil.
- **Liquid**: millilitres scale and the name has a drink word and no dry word (see Clarifications). Words are matched as whole words, ignoring case.
- **Switching**: the quantity to show after a unit change: 1 for a named size; the current amount converted to g or mL, rounded to a whole number, when it scales; otherwise the current quantity.
- **Half step**: the next and previous multiples of ½ from a quantity, never below ½.
- Remove `AmountPreset`, `presets`, `converted` and `isSameAmount`, which nothing needs once amounts are shown as stored.

`AmountPrefill.initialAmount` and `SpokenFoodMatcher.amount` take the food's name (optional), and `Food.suggestedAmount` passes it, so the watch, Siri and the app agree.

### Amount screen

**Objective**: Draw the new rules on every shared amount screen.

In `EntryForm.swift`, the unit picker lists the rules' units with their labels, and a user pick sets the quantity from the switching rule (through the picker's selection, so restoring a stored amount doesn't reset the number). The preset row goes. While the unit is a named size, a ½ stepper sits in the amount row (`amount-stepper`), labelled for VoiceOver with the amount and unit. `AmountForm` and `EntryAmountEditor` start at the default; saving stores what the fields show, servings included. `EntryInspector` shows the stored amount unchanged, saves only when the shown amount differs from the stored one, saves a unit change at once (as now) and saves a stepper tap at once as one "Change Amount" undo step (replacing the preset callback). Recipe ingredients get the same fields. The stepper and picker are controls inside a form row, not commands, so they need no menu item; macOS draws the stepper as its native up/down control, and undo works as for any inspector change. Text follows `docs/ui-text.md`.

### Amount screen details (UX findings A11, A12, A19, A22)

**Objective**: Make the same screen easier to read while it is being rewritten.

`AmountForm` shows the food's full name (and brand) as a wrapping first row and uses an inline title on iOS (A11). `AmountFields` previews protein, carbohydrate and fat under Energy for the entered amount, each only when the label states it, using `Nutrient.format` (A12); the inspector already lists nutrients, so it shows only Energy there. `AmountForm` takes its confirm title: "Log" from Add Food, "Save" from the entry editor and recipe ingredients, keeping the `entry-save` identifier (A19). `EntryAmount.displayText` drops "1 ×" for one of a named size (A22), matching what Siri already says (`SiriAnswers.amount`); the watch's amount text is checked to follow the same rule.

### Tests and callers

**Objective**: Keep HealthCore, HealthStore, HealthIntents and the UI tests consistent with the new default and units.

Update HealthCore tests (`AmountRulesTests`, `QuickLoggingTests`, `ServingScaler` tests, `SpokenFoodMatcher`, mapper and catalogue tests), add tests for the measured ratio, the volume names, the liquid rule, switching and the half step, and a bundled-catalogue test that CNF "Milk, fluid, partly skimmed, 2% M.F." offers mL and defaults to it. Update HealthStore (`QuickLoggingTests`, watch snapshot) and HealthIntents (`SiriActions`) expectations where the default for a per-serving food is now 1 × serving. Rewrite `AmountTests` for the picker and stepper (replacing preset helpers in `UITestSupport.swift`), and fix every UI test that relied on plan 60's default being grams. Add an evidence test of the amount screen with a named size and the stepper, and of a reference milk in mL.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A measured ratio from a misleading portion**: a portion name that looks like a plain volume but isn't the food as eaten.
    - **Mitigation**: The name rule is anchored (number and unit only) and tested against qualified, container and "amount to make" names. Review the regenerated diff's counts.
- **Floating-point amounts after switching**: converting 1.5 × 244 g to mL gives long decimals.
    - **Mitigation**: Switching rounds g and mL to whole numbers; scaling stores exact values and formats for display only.
- **The liquid rule guesses wrong** (rice pudding made with milk opens in mL).
    - **Mitigation**: Only the first log is affected; after that the last unit wins. The keyword list is in one tested HealthCore rule.

</details>

<details>
<summary>Implementation Risks</summary>

- **Many UI tests assumed a grams default**: per-serving foods now open at 1 × serving, so tests reading "30 g" in the Log break.
    - **Mitigation**: Grep UI tests for default-amount assertions, update them in this PR, and run `ios --changed` and `macos --changed` on a Mac VM before marking ready.
- **The picker's quantity reset fires on restore**: setting the unit from a stored amount (undo, other windows) must not reset the number.
    - **Mitigation**: Apply the switching rule only in the picker's selection setter, not in `onChange`.
- **Regeneration downloads several pinned files**.
    - **Mitigation**: Run the generator once, then `git diff --stat` and a script comparing old and new portions to confirm only volumes were added.
- **Conflict with plan 67** in `ReferenceCatalogue`.
    - **Mitigation**: Don't touch search or scoring; `ReferenceFoods.json` may conflict only if plan 67 regenerates it, in which case whoever merges second regenerates.

</details>

## Success Criteria

### Primary Success Criteria

1. Add Food for CNF "Milk, fluid, partly skimmed, 2% M.F." offers grams and millilitres (no "100 ml" or "250 ml" units) and opens at 100 ml; 250 ml logs 257.819 g worth of nutrients.
2. A barcode food with a 30 g serving and a 500 g package opens at 1 × "Serving (30 g)"; the picker offers grams, "Serving (30 g)" and "Package (500 g)"; the stepper moves 1 → 1.5 → 2; saving 1.5 stores 1.5 servings and the Log reads "1.5 × …" with 1.5 × the serving's energy.
3. After logging 45 g of that food, the next Add Food opens at 45 g; after 1.5 servings, it opens at 1.5 servings.
4. A reference food with USDA portions ("1 cup" 244 g) offers "1 cup (244 g)" and mL; a food with no volume measure (CNF cheddar's "250 ml shredded" only) offers no mL.
5. A per-100 g food with no sizes opens at 100 g; a per-100 ml food at 100 ml.
6. In the Mac inspector, selecting an entry adds no undo step; a unit change or a stepper tap saves one "Change Amount" step.
7. Siri's no-amount log and the watch's amount for a never-logged per-serving food are 1 × its serving.
8. The regenerated `ReferenceFoods.json` differs from the committed one only by added volumes on plain-volume portions.
9. `swift test` passes in `Packages/HealthCore`; the package tests, the build (no warnings) and the changed UI tests pass on a Mac VM or CI.
10. The amount screen shows the full food name in a wrapping row, previews protein, carbohydrate and fat, and its confirm button reads "Log" in Add Food and "Save" in the entry editor. One serving reads in the Log as the size's name alone.
11. Screenshots of the amount screen (named-size unit with the stepper, reference milk in mL, the unit picker open) on iOS and macOS, light and dark, and the Mac inspector, are embedded in the PR description, with a short video or screenshot sequence showing a stepper tap updating the amount and energy.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` on Linux; confirm the new tests (measured ratio, volume names, liquid rule, units, default, switching, half step, bundled milk) pass.
2. Run `swift run -c release ReferenceFoodsGenerator` in `Packages/HealthCore`, then a Python script (run with `-I`) comparing old and new `ReferenceFoods.json`: every food, name, group, nutrient and portion grams equal; only third portion elements added, and only on plain-volume names. Print the count per dataset.
3. Run `scripts/mac-vm/run.sh packages` and `scripts/mac-vm/run.sh build`; confirm both pass with no warnings (exit 75: push and rely on CI).
4. Run `scripts/mac-vm/run.sh ios --changed --evidence` and `scripts/mac-vm/run.sh macos --changed --evidence`; open the screenshots and check: the serving unit with the stepper, the picker's units, reference milk at 100 ml, the inspector; light and dark; no clipped labels at larger text.
5. In `AmountTests`, log a food at 1.5 servings with the stepper and assert the next Add Food opens at 1.5 of that unit; switch to grams and assert 45.
6. On macOS, select an entry in the inspector, move focus away, and assert Edit offers no undo; tap the stepper and assert Undo is enabled.
7. If a changed screen's UI test class didn't change, add the `ui-evidence` label and re-run CI.

## Documentation

- `README.md`: rewrite the amount screen description in "Recent and favourite foods" (units, stepper, default, mL from measured portions); update the recipe "Log" bullet (a recipe with a cooked weight offers grams and its serving, opening at 1 serving), the recipe import sentence about densities, the watch's amount wording, and Siri's no-amount default.
- `README.md` "Data sources and licences" / reference generation: note that portions named only by a volume record their volume (CNF names as published; USDA customary units at US definitions).
- `docs/ui-text.md`: add "Log" as the Add Food confirm button. Replace the "Serving, Package" preset glossary entry with unit-picker labels ("Serving (30 g)", "Package (500 g)").
- `CLAUDE.md`: update the `AmountRules` sentence (units, measured ratios, default, switching; no presets) and note that the reference volumes come from `PortionRules`. No AGENTS.md exists.

## Resource Requirements

### Development Skills

- Swift, SwiftUI on iOS and macOS, Swift Testing, XCUITest.
- The reference food generator and its source formats (CNF CSV, FDC JSON).

### Technical Infrastructure

- Linux VM for HealthCore and the generator (network for pinned downloads); `utm-mac-1`/`utm-mac-2` through `scripts/mac-vm/run.sh`; GitHub Actions CI.
- No new dependencies.

## Integration Strategy

HealthCore scaling and rules land first with tests, then the generator change and regenerated catalogue, then the app's amount fields and callers, then UI tests and docs, all in one PR because the amount types are shared.

## Notes

- Out of scope: renaming or dropping odd source portion names (issue #306), backfilling volumes onto previously copied reference foods, Siri's spoken-amount parsing, and reference search ranking (plan 67).
- No SwiftData schema change and no backup format change: `EntryAmount.servings` and `ServingSize.milliliters` already exist.

### Decision Log

- Presets removed: they would duplicate the picker (Coordinator).
- ½ stepper for named sizes (Coordinator).
- Plain-volume names only, USDA customary units at US definitions (Coordinator).
- Liquid rule from the name and a mL measure (Coordinator).
- Default with a label serving is 1 × serving (User, decision 4).

### Change Log

- 2026-12-16: Folded in UX findings A11, A12, A19 and A22 (A17, A23 and plurals deferred to #306, #307, #308). Refinement: recorded the measured ratio's effect on other `canScale` callers, the serving/package labels for metric-named sizes, and that the "1 ×" rule matches Siri's.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: HealthCore amount rules] --> 002[Task 2: Reference catalogue volumes]
    001 --> 003[Task 3: Amount screen]
    002 --> 004[Task 4: Package and UI tests]
    003 --> 004
    003 --> 005[Task 5: Documentation]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore rules
**Parallel Tasks:**
- ✔️ Task 1: Measured ratios and the new amount rules

### ✅ Phase 2: Data and screen
**Parallel Tasks:**
- ✔️ Task 2: Record measured volumes on reference portions (depends on: 1)
- ✔️ Task 3: Amount screen: named units, ½ stepper, details (depends on: 1)

### ✅ Phase 3: Tests and documentation
**Parallel Tasks:**
- ✔️ Task 4: HealthStore, HealthIntents and UI tests (depends on: 2, 3)
- ✔️ Task 5: Documentation (depends on: 3)

### Post-phase Actions
Commit each phase with a conventional commit (POST_PHASE).

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-16

### Results
The amount screen's unit picker offers grams, millilitres and every named size ("Serving (30 g)", "Package (500 g)", "1 cup (244 g)"), with a ½ stepper for named sizes; amounts are stored in the unit given. `ServingScaler` converts grams and millilitres through the first size that measures both. `AmountRules` starts at the last unit used, else one label serving, else 100 ml for drinks (first part of the name), else 100 g, and handles unit switching and half steps; presets and the g/ml conversion are gone. `PortionRules.milliliters` records the volume of portions named only by a volume (CNF ml; USDA customary units at US definitions), and the regenerated `ReferenceFoods.json` differs only by 15,276 added volumes (CNF 8,163, SR Legacy 3,139, Foundation 26, FNDDS 3,948). The amount screen also shows the full name (A11), previews protein, carbohydrate and fat (A12), confirms with Log in Add Food (A19), and one of a size reads as its name (A22). README, ui-text.md and CLAUDE.md are updated.

### Noteworthy Events
- Code review gate (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it writes a file in the workspace, which needs your approval first.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:b4cc2f64-5c8a-4ffd-b61d-fcb92ba859d6\\n' > strikethroo-readiness.txt\n```\n\n`printf` writes the exact bytes, with one trailing newline and nothing else. If you approve shell writes in this workspace, I'll run it again and check the bytes with `od -c`. You can also run it yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it writes a file in the workspace, which needs your approval first. This is the command I tried: ```bash printf 'strikethroo-readiness:b4cc2f64-5c8a-4ffd-b61d-fcb92ba859d6\\n' > strikethroo-readiness.txt ``` `printf` writes the exact bytes, with one trailing newline and nothing else. If you approve shell writes in this workspace, I'll run it again and check the bytes with `od -c`. You can also run it yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- Code Review: Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command because it writes a file in the workspace, which needs your approval first. This is the command I tried: ```bash printf 'strikethroo-readiness:b4cc2f64-5c8a-4ffd-b61d-fcb92ba859d6\n' > strikethroo-readiness.txt ``` `printf` writes the exact bytes, with one trailing newline and nothing else. If you approve shell writes in this workspace, I'll run it again and check the bytes with `od -c`. You can also run it yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.
- Independent review (fresh subagent on `git diff origin/main...HEAD`): nothing serious. Fixed: switching rounded small amounts to whole numbers or kept a stale number (now two decimals below 10); halfStep went up when stepping down from below ½; the drink rule matched words anywhere ("Cheese, ricotta, whole milk"), now only the name's first part; a serving or package with no weight read just "Serving"/"Package", now its own name; recipe amount forms lacked the brand; a redundant catch. Ignored: the inspector's second commit after a stepper tap (a no-op, as the reviewer noted).
- Verification: HealthCore `swift test` on Linux (453 + 34 tests); Mac VM `packages` passed; `build` passed with no warnings on macOS and iPhone; macOS UI: AmountTests, InspectorTests, QuickLoggingTests, ReferenceFoodsTests (17 tests) passed; iOS UI: AddFoodTests, AmountTests, QuickLoggingTests, RecipeTests, ReferenceFoodsTests passed after the stepper helper fix (its first run couldn't find the iOS stepper's arrows).
- `--changed` selects every gate test (shared package paths), so the VM runs were targeted with `-only-testing`; CI runs the full selection.
- The UX findings A11, A12, A19, A22 were folded in at the coordinator's request; A17, A23 and pluralised names went to #306, #307, #308.

### Necessary follow-ups
- #306 (odd portion names, plurals), #307 (reference row energy per portion), #308 (iPhone entry editor extras).
- CI must confirm the full UI selection, iPad, and larger-text appearance of the amount screen.
