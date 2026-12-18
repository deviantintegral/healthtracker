---
id: 72
summary: "On iPhone and iPad, offer Undo in a banner after every delete and destructive edit, confirm deleting a food that recipes or the log use, and ask before discarding unsaved changes in the food form, recipe editor, scan review and recipe import"
created: 2026-12-16
---

# Plan: Undo and Unsaved Changes on iPhone

## Original Work Order

> Write Strikethroo plan 72, "Undo and unsaved changes on iPhone", from findings D1, D2 (findings-D-crosscutting.md), B3, B11 (findings-B-foods.md) and A9 (findings-A-logging.md). Coordinator judgements in triage.md: Undo banner everywhere on iPhone after deletes/destructive edits; confirmation only for deleting a meal or a food in use; discard confirmation for food, recipe, scan review and import forms (not meal, weight, amount). Plan 70 (Faster Add Food, being written now) adds an Undo banner for one-tap logging: share one banner component — whichever plan lands first builds it; say so. Undo must go through ModelContext.edit(undoManager:) (CLAUDE.md).

The findings, in short (UX review of `origin/main` at a40ac8c, 2026-12-16; screenshots and code reading, nothing run on a device):

- **D1 (High):** a swipe deletes a food, a weight or a logged food at once. Nothing on screen offers Undo; iPhone has no Edit menu, so the app's undo is shake-only. Deleting a meal asks first. Suggested: a banner like `LogAgainBanner` ("Deleted Rolled oats" + Undo) after any delete on iOS, announced to VoiceOver; keep the meal confirmation and add one for a food in use.
- **D2 (High):** no editing sheet guards against swipe-to-dismiss or Cancel with unsaved changes. Suggested: one shared modifier that disables interactive dismiss while dirty and makes Cancel ask "Discard Changes?".
- **B3 (High):** the same for the food form, the recipe editor and a scan in Add Food (the reading and photos are thrown away).
- **B11 (Medium):** one swipe deletes a food logged 200 times; Edit mode shows delete controls and a select circle on every row; Merge is a bare icon in Edit mode's bottom bar.
- **A9 (Medium):** deleting a logged food is immediate with no visible undo on iPhone, while deleting a meal asks first. Reuse the `LogAgainBanner` pattern.

## Plan Clarifications

The user delegated product questions to the coordinator (triage.md, 2026-12-16). **User** rows come from triage.md "User decisions", **Coordinator** rows from its "Coordinator judgements" or were decided while writing this plan, with the reasoning given.

| Question | Answer |
| --- | --- |
| Banner, confirmation, or both, after a delete? | **Coordinator** (triage, D1): an Undo banner after every delete and destructive edit on iPhone; a confirmation only for deleting a meal (exists today) and for deleting a food in use (B11). |
| Which forms guard unsaved changes? | **Coordinator** (triage, D2): the food form, the recipe editor, scan review and recipe import. Not the meal form, the weight form or the amount form: they hold one or two values and are quick to redo. |
| Where does the shared banner come from, given plan 70 also needs one? | **Coordinator** (2026-12-16, superseding the first draft): plan 70 (PR #314) is implemented first and builds the shared banner: `LogAgainBanner` generalised into one banner view (message, symbol, one action, Dismiss; planned as `HealthTracker/Log/ActionBanner.swift`) plus an app-side undo guard that hides an Undo banner when its undo manager closes another group, undoes or redoes. This plan reuses both and builds no second banner or guard. It moves the file to `HealthTracker/Shared/` (the banner is no longer Log-only) and adds the small things it needs for screens outside the Log (task 2). If plan 70 hasn't landed when this plan runs, task 2 builds the banner and guard to plan 70's specification (its task 3) so 70 can reuse them. |
| Who owns which banner? | **Coordinator** (2026-12-16): plan 70 owns A9: the Undo banner after deleting logged foods in the Log, plus the Undo after a one-tap log. This plan covers every other delete and destructive edit (meals, foods and recipes, scans, merges, weights, Clear Weight Goal). It adds the Log's logged-food delete banner only if it isn't on `main` when this plan runs. |
| Does the banner also show on iPad? | **Coordinator:** yes, on iOS as a whole (`#if os(iOS)`). An iPad without a keyboard has no Edit menu either, and one code path is simpler than splitting by size class. The Mac shows no banner: it has Edit > Undo (⌘Z) and Undo's action names. |
| How long does the banner stay? | **Coordinator:** until the user acts on it (Undo or Dismiss), the screen goes away (another tab, the Log moves to another day, the Settings sheet closes), or the action it offers to undo is no longer the latest one (another undoable edit, or undo or redo by another route such as shake). No time-out: `LogAgainBanner` already chose this so VoiceOver and Switch Control users can reach it, and the same reasoning applies. Hiding on the next edit is what keeps Undo from undoing something else. |
| What does Undo do? | **Coordinator** (CLAUDE.md): it calls `undo()` on the same undo manager the delete was recorded on through `ModelContext.edit(undoManager:_:)`. No second undo mechanism; the banner only offers the top of the existing undo stack, and only while it is still the banner's action. |
| Which actions get a banner? | **Coordinator**, from a search of every delete in `HealthTracker/` (see Background): deleting meals (Log; logged foods are plan 70's), deleting foods and recipes, dismissing scans and merging foods (Foods), deleting weights (Weight), and Clear Weight Goal (Settings > My Goals). Not in-form removals (a serving size, an ingredient, a photo in an unsaved form), which the discard guard covers; not Fresh Start or Restore, which have their own safety copy and can't be undone. |
| What counts as a food "in use"? | **Coordinator** (B11's recommendation): a food or recipe that is an ingredient of a recipe not being deleted with it, or has been logged at least once. Nothing numeric is lost (recipes keep the deleted food as a deleted ingredient with its values; logged foods keep theirs), but Recents, Favourites and Log Again lose it, and its recipes can no longer pick up label changes. Deletes are rare enough that a confirmation for most foods is acceptable alongside the banner. |
| Does the food-in-use confirmation also apply on the Mac? | **Coordinator:** yes, for every route (swipe, context menu, Edit > Delete, ⌫). The meal confirmation already applies on every platform, and one rule is simpler to explain and test. The Mac still has Edit > Undo afterwards. |
| What does swiping down a dirty sheet do? | **Coordinator:** nothing: `interactiveDismissDisabled` makes the sheet spring back, and Cancel asks. SwiftUI has no "attempted to dismiss" callback; showing the dialog on a swipe would need a UIKit representable for one gesture. Simple first; revisit if it confuses in use. |
| When is a form "dirty"? | **Coordinator:** when it differs from what it opened with. Two forms open with unsaved work already in them and count as dirty from the start: Add Food's scan review (closing it throws away the label reading and the photos) and a recipe editor opened from Import Recipe (closing it throws away the import). A scan reviewed from To Review is dirty only after an edit, because closing it keeps the scan in To Review. A new, blank food or recipe closes at once. |
| Does the guard apply on the Mac? | **Coordinator:** yes. The forms are shared code, and Cancel or Escape on the Mac loses the same work. |
| B11's other parts (Merge button, Edit mode controls)? | **Coordinator:** the Merge button in Edit mode's bottom bar shows its title with the count ("Merge 2 Foods…"), in this plan: B11 is assigned here and it is one line. Hiding the per-row delete controls in Edit mode is dropped: they are iOS's standard Edit mode affordance, and with in-use deletes confirmed and every delete undoable the accident B11 describes is covered. Plan 75 owns the rest of the Foods screen's structure. |
| Should deletes without an action name get one? | **Coordinator:** yes, as part of making each delete undoable from the banner: "Delete Food", "Delete Weight" and "Dismiss Scan" set `setActionName`, so the Mac's Edit menu reads "Undo Delete Food" as it already reads "Undo Delete Meal". |
| Backwards compatibility? | **Coordinator:** nothing to keep. No schema, backup or stored setting changes. |
| Refinement: how does the banner know which undo group is its own, when an edit can register nothing (a failed save, an empty edit)? | **Coordinator** (auto-resolved from `ModelUndo.swift`: `perform` registers nothing when the edit is empty or a save fails; updated 2026-12-16 for plan 70's guard). Plan 70's guard subscribes after the edit returns and hides on any later group close, undo or redo. This plan adds one check where it offers a banner: offer only if the edit registered an undo (`undoManager.canUndo` and the action name just set is `undoActionName`), so a failed edit shows no banner whose Undo would reverse an older change. If plan 70's guard already does this, nothing is added. |
| Refinement: how does a scan dismissed from its review sheet reach the Foods banner? | **Coordinator** (auto-resolved from `PendingScanReview`, which has only `onChoose`): `PendingScanReview` gains an `onDismissScan` callback, called after its edit; Foods offers the banner then. The edit stays on the window's undo manager the sheet is handed today. |
| Refinement: the welcome's goal step reuses `WeightGoalSettingsSection` (plan 62). Does Clear Weight Goal show a banner there? | **Coordinator** (auto-resolved: `WelcomeView.swift:206` and `MyGoalsSettingsView.swift:13` both host it): the section reports a clear through a callback; My Goals hosts the banner, the welcome passes none and shows no banner. Undo there stays reachable by shake, as today. |
| Refinement: where does `FoodDeletionImpact` live? | **Coordinator:** `Packages/HealthCore/Sources/HealthCore/Recipes/FoodDeletionImpact.swift`, beside `RecipeGraph`, since recipes are most of what it answers. (The first draft's HealthCore `UndoOffer` is dropped: plan 70's app-side guard does that job, and a second rule would be duplication.) |
| Task generation: is a recipe started from a meal (Log's Save as Recipe, `RecipeStart`) dirty from the start? | **Coordinator:** yes, like an import: it opens with prefilled ingredients that closing would lose. |
| Refinement: what about the scan review's Use Existing and Update Existing (`Food.replaceLabel`)? | **Coordinator:** out of scope. They are deliberate saves the user chose in a review, not deletes, and they already undo through the Mac's Edit menu and shake. |

## Executive Summary

On iPhone a swipe deletes a logged food, a food (with consequences for recipes and Recents) or a weight at once, and the only way back is shaking the phone, which most people never discover. Editing sheets have the opposite problem: brushing a half-filled food form or a five-minute recipe downward closes it and loses everything, with no question asked. This plan makes both forgiving, following the coordinator's judgements on findings D1, D2, B3, B11 and A9.

After every delete or destructive edit on iOS, the screen shows a small banner at the bottom, "Deleted Rolled oats" with Undo and Dismiss, reusing the shared banner and undo guard plan 70 builds for Log Again, one-tap logging and deleting logged foods (A9, plan 70's). Undo calls the window's existing undo manager, so it reverses exactly what `ModelContext.edit(undoManager:_:)` recorded, including Apple Health tombstones and recipe links. Plan 70's guard hides the banner as soon as anything else changes the undo stack, so Undo can never reverse a later, different change. Deleting a food that a recipe contains or that has been logged now asks first, naming what's affected, on every platform; deleting a meal keeps its existing question.

The food form, recipe editor, scan review and recipe import get one shared modifier: while they hold unsaved changes, swipe-to-dismiss is off and Cancel (or Escape on the Mac) asks "Discard Changes" or "Keep Editing". A blank form still closes at once. The rules that can be tested on Linux (the banner's hide rule, what makes a food "in use") live in HealthCore; HealthStore counts a food's uses; the app draws the banner and dialogs. A new `UndoTests` UI test class covers both on iPhone and the Mac.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| After plan 70: the Log offers Undo after deleting logged foods; elsewhere on iOS, deleting a meal, food, recipe, scan or weight, merging foods or clearing the weight goal shows nothing, and undo is shake-only. | A banner names what changed and offers Undo and Dismiss, on iPhone and iPad, for every one of them. | D1: an accidental swipe should be one tap to reverse. |
| Plan 70's banner and undo guard live in `HealthTracker/Log/` and serve the Log and Add Food. | The same banner and guard, in `HealthTracker/Shared/`, used by Foods, Weight and My Goals too. | One look and one accessibility behaviour for every banner; no second implementation. |
| Deleting a food or recipe never asks. | Deleting a food in use (in a recipe, or logged) asks, naming the recipes and log; other foods delete at once with the banner. | B11: losing a food used 200 times deserves a question; rule 9 of `docs/ui-text.md`. |
| Logged-food, food, weight and scan deletes set no undo action name (Mac shows a bare "Undo"). | Each sets one ("Undo Delete Food"). | Consistent with "Undo Delete Meal"; the banner's undo is the same action. |
| No form disables interactive dismiss or asks before discarding. | Food form, recipe editor, scan review and recipe import do both while dirty, through one modifier. | D2, B3: work is lost with one brush of the thumb. |
| Edit mode's Merge button may draw as a bare icon. | It reads "Merge 2 Foods…" with the selected count. | B11. |

### Background

**Findings verified against the code** (worktree at a40ac8c):

- D1/A9 confirmed. Immediate deletes: `FoodsView.swift` `.onDelete` (line 173) and the context menu's Delete (581) call `delete(_:)` (720) with no confirmation; `WeightView.swift:43` and its menu (137); `LogView.swift:966` (swipe) and 1030/876 (menus) call `delete(_:)` (375). The meal goes through `confirmationDialog` (`LogView.swift:142`). Scans: `PendingScansSection.swift:22` (swipe), `FoodsView.swift:543` (menu) and the review's Dismiss (`PendingScansSection.swift:411`). Clear Weight Goal (`WeightGoalSettingsSection.swift:105`) and Merge Foods (`FoodsView.swift:362`, after its sheet) are also destructive and undoable. Every one already goes through `ModelContext.edit(undoManager:_:)`, so undo works today; only the UI to reach it is missing. Only Delete Meal and Clear Weight Goal set an action name.
- D1's "which also changes recipes that contain it" is only half right: `RecipeStore.delete` keeps a deleted food in its recipes as a deleted ingredient with its values, so recipe nutrition doesn't change. What the recipe loses is the link (no recalculation from later label changes). The confirmation text says this plainly.
- D2/B3 confirmed: only `FreshStartSheet`, `RestoreSheet` and the developer sheet use `interactiveDismissDisabled`; no discard handling exists. `FoodDraft` is `Equatable`. `RecipeEditor.hasUnsavedChanges` exists but is true for every new recipe (it gates Share), so it can't be the dirty check as is.
- B11's Merge claim can't be confirmed from code (`.labelStyle(.titleAndIcon)` is set; iOS 26 bottom bars may still draw icon-only). Putting the count in the title and keeping the style is harmless either way.
- A9 is plan 70's (Coordinator, 2026-12-16). Its open question (does shake-to-undo reach the window's undo manager?) doesn't change the plan: the banner is needed for discoverability regardless.

**Undo plumbing.** `ModelContext.edit(undoManager:_:)` (HealthStore `ModelUndo.swift`) saves, runs the edit, records inserts, changes and deletes (cascades and nullified links included) and registers one undo on the given manager. On iOS, views read the window's manager from `@Environment(\.undoManager)`; sheets are handed the presenting window's manager (`RecipeEditor`, `ScanReviewSheet`, `PendingScanReview`) because a sheet's environment can hold a different one. The banner must call `undo()` on the manager the action used. `UndoManager` has no public count, so "is the top of the stack still mine?" is answered by watching its notifications (`NSUndoManagerDidCloseUndoGroup`, `DidUndoChange`, `DidRedoChange`) through the HealthCore rule.

**Other plans.** Plan 70 (Faster Add Food, PR #314, implemented before this plan) builds the shared banner and undo guard and uses them for Log Again, the Undo after a one-tap log in Add Food, and the Undo after deleting logged foods in the Log (A9). Plans 73 (food form), 74 (scan and barcode), 75 (Foods screen and detail view) and 76 (recipes) change the same forms and screens later in the triage's order (70, 83, 72, 71, 75, 74, …); this plan's changes are small (a modifier and a dirty flag per form, a confirmation and banner per screen) so they rebase easily. Plan 75's detail-first view (B5) moves Edit behind a detail screen; the guard stays on the editors, wherever they are opened from. Plan 82 owns the watch's undo (W1). Plans 67, 68 and 69 are being implemented now and don't touch these paths beyond `EntryForm` (68) and Today (69).

## Architectural Approach

```mermaid
flowchart LR
    subgraph HealthCore [HealthCore, Linux-tested]
        FU[FoodDeletionImpact:\nin use? recipes, times logged]
    end
    subgraph HealthStore [HealthStore, macOS-tested]
        RS[RecipeStore.deletionImpact]
    end
    subgraph App [HealthTracker app]
        AB[banner view and undo guard\nfrom plan 70, moved to Shared/]
        UB[undo banner modifier\nfor any screen]
        CD[food-in-use confirmation]
        GU[guardsUnsavedChanges modifier]
    end
    RS --> FU
    UB --> AB
    FU --> CD
    CD -->|edit undoManager| UB
    GU --> Forms[Food form, recipe editor,\nscan review, recipe import]
```

### Shared banner, reused from plan 70

**Objective**: every screen uses the one banner and undo guard plan 70 builds, so its Undo reverses only its own action.

- **Reuse** (Coordinator, 2026-12-16): plan 70's task 3 turns `LogAgainBanner` into a general banner (message, symbol, one action button, Dismiss; `ViewThatFits` stacking; no time-out; VoiceOver announcement) and adds an undo guard that hides an Undo banner when its manager closes another group, undoes or redoes. This plan builds neither again.
- **Move and generalise** (task 2): move the banner file from `HealthTracker/Log/` to `HealthTracker/Shared/`, and make the Undo banner usable from any screen as a small iOS-only modifier (`.undoBanner(…, undoManager:)`, a no-op on macOS) that owns the guard, hides when the screen disappears, and offers only when the edit registered an undo (Clarifications). Log Again's and plan 70's identifiers and behaviour don't change. Identifiers for the new screens' banners: `undo-banner`, `undo-banner-undo`, `undo-banner-dismiss`.
- **If plan 70 hasn't landed**, task 2 builds the banner and guard to plan 70's task 3 specification, in `HealthTracker/Shared/`, so plan 70 reuses them.
- **Messages** (app, `String(localized:)`, rule 14 whole sentences with inflection, matching plan 70's "Deleted Banana" / "Deleted 2 Foods"): "Deleted Oikos Yogurt" / "Deleted 3 Foods" (foods and recipes), "Deleted Breakfast" (a meal, by its type name), "Deleted Weight" / "Deleted 3 Weights", "Dismissed Scan" / "Dismissed 2 Scans", "Merged 2 Foods into Oikos Yogurt", "Cleared Weight Goal". Final casing follows whatever plan 70 settled on and `docs/ui-text.md`; the PR lists them for review.

### Undo after every destructive action (iOS)

**Objective**: every delete or destructive edit on iPhone and iPad is one tap from undone.

Call sites, each already wrapped in `ModelContext.edit(undoManager:_:)`; each sets an undo action name if it doesn't yet, then offers the banner:

- **Log**: deleting a meal (after its existing confirmation), in the same banner slot plan 70 uses, so only the newest banner shows; changing day hides it. Deleting logged foods is plan 70's (A9); add it here only if it isn't on `main` when this plan runs.
- **Foods**: deleting foods and recipes (swipe, context menu; after the in-use confirmation when it applies), dismissing scans (swipe, context menu, and the review sheet's Dismiss, which calls a new `onDismissScan` callback so Foods offers the banner after the sheet closes; the edit stays on the window's manager the sheet is given), and Merge Foods (after the merge sheet).
- **Weight**: deleting weights (swipe, context menu).
- **Settings > My Goals**: Clear Weight Goal. `WeightGoalSettingsSection` reports the clear through a callback; `MyGoalsSettingsView` hosts the banner, which hides when the pane closes. The welcome's goal step, which reuses the section, passes no callback and shows no banner.

The Mac keeps Edit > Undo and shows no banner. No new menu commands are needed: every action here already has one (or is a confirmation inside one), and the Mac's undo already covers them; the new action names improve its Edit menu.

### Confirm deleting a food in use

**Objective**: a food that recipes or the log depend on isn't lost to one swipe.

- **`FoodDeletionImpact`** (HealthCore, `Recipes/FoodDeletionImpact.swift`): built from, per food being deleted, the recipes containing it (identifiers) and how many times it's been logged. It drops recipes that are in the same deletion, and answers `needsConfirmation`, `recipeCount` (distinct recipes) and `loggedCount` for the whole selection. Tested on Linux.
- **`RecipeStore.deletionImpact(of:in:)`** (HealthStore): reads `usedIn` (live, undeleted ingredients and their recipes) and `entries` for each food and builds the impact. Tested in `RecipeStoreTests` on macOS.
- **App**: every Foods delete route (swipe, context menu, macOS Edit > Delete and ⌫ through `onDeleteCommand`) calls one `requestDelete(_:)` that deletes at once when nothing is in use, else presents a `confirmationDialog` on the Foods view (not on a row: issue #256's undo bug). Text, following rule 9: title "Delete Oikos Yogurt?" (or "Delete 3 foods?"), message naming what's affected ("It's in 2 recipes and has been logged 14 times. The recipes and your log keep its nutrition values."), button "Delete Food" / "Delete 3 Foods" (destructive) and Cancel. The ⌫ route that also dismisses selected scans keeps them in the same undoable edit. Deleting a meal keeps its existing dialog.

### Guard unsaved changes

**Objective**: long forms can't be lost by a stray swipe or an unthinking Cancel.

- **`guardsUnsavedChanges(_ isDirty: Bool)`** (`HealthTracker/Shared/UnsavedChanges.swift`): applies `interactiveDismissDisabled(isDirty)` and gives the form a `cancel` action (through the environment or a returned closure the form's Cancel button calls) that dismisses at once when clean and otherwise presents a `confirmationDialog`: "Discard Changes" (destructive, dismisses) and "Keep Editing" (cancel). The dialog's title names what's lost: "Discard this new food?", "Discard your changes to this food?", "Discard this new recipe?", "Discard your changes to this recipe?", "Discard this scan?" (message: "The label reading and photos will be lost."), "Discard this import?". The Mac's Escape triggers the Cancel button (it's the `cancellationAction`) and so asks too.
- **Dirty checks**:
  - `FoodForm`: `draft != initialDraft`, plus a `startsDirty` input for Add Food's scan review (`ScanReviewSheet`). From To Review (`PendingDraftReview`, `CorrectionReview`) it starts clean.
  - `RecipeEditor`: a new comparison of the form's state against what it opened with (name, servings, cooked weight, ingredients and amounts, method, link, photo, rating), dirty from the start when opened with an import or from a meal (`RecipeStart`). The existing `hasUnsavedChanges` (Share gating) stays as it is.
  - `ScanReviewSheet` while reading: dirty (closing cancels the reading; the photos were just taken).
  - `RecipeImportSheet`: dirty once a link, text or photo is entered, or while reading; when it hands over to the recipe editor, the editor's rule applies.
  - `RecipeImportReviewSheet` (a shared `.htrecipe` file): dirty once the user changes a food choice. The file itself is still there, so an untouched review closes at once.

### Merge button title

**Objective**: Edit mode's bottom bar says what it does (B11).

The iOS bottom-bar button reads "Merge \(count) Foods…" (inflected), keeping its identifier `merge-foods-bar`, and stays disabled below two.

### Tests and CI selection

**Objective**: the behaviour is covered on every push, cheaply.

- **HealthCore** (Linux): `FoodDeletionImpactTests` (unused, recipe only, logged only, recipe deleted together with its ingredient, several foods).
- **HealthStore** (macOS): `RecipeStoreTests` for `deletionImpact` against an in-memory store (deleted ingredients and deleted entries don't count).
- **UI gate tests**, new `UndoTests` class, one launch per seed, several flows per test to fit the gate time budget (plan 65):
  - iOS: delete a meal (after its dialog), see "Deleted Breakfast", Undo, the meal is back; delete a weight and undo; delete an unused food (no dialog) and undo; delete a used food: the dialog names its recipes and log, Cancel keeps it, Delete Food deletes; after a delete, favouriting another food hides the banner.
  - iOS: type in New Food, swipe the sheet down (it stays), Cancel asks, Keep Editing keeps the text, Cancel then Discard Changes closes and saves nothing; an untouched New Food closes at once on Cancel. The same once for the recipe editor.
  - macOS: ⌫ on a used food asks, Delete Food deletes, Edit > Undo Delete Food restores it; Escape in a dirty food form asks.
  - Scan review and recipe import get one assertion each in their existing classes (`ScanFlowTests`, `RecipeImportTests`), where their seeds and stubs already are.
- **Evidence test** (`testEvidenceUndoAndDiscard` in `UndoTests`): the banner on Log, Foods and Weight, the food-in-use dialog and the discard dialog, light and dark through `setAppearance(_:in:)`, and one at AccessibilityXXXL (launch argument), so the banner's wrapping at large text is seen.
- **Existing tests**: tests that delete a used food (for example `RecipeSharingTests.delete`) or Cancel an edited form must now answer the dialog; update them rather than weaken the new rule. Plan 70's banner identifiers are kept, so its tests pass unchanged.
- **Selection map** (`.github/scripts/ui-test-selection.sh`): add `UndoTests` to the lines for `HealthTracker/Log/`, `HealthTracker/Foods/` (through `$log`/`$foods` or explicitly), `HealthTracker/Weight/` and `HealthTracker/Settings/`; add file entries for the moved banner file in `HealthTracker/Shared/`, `UndoBanner.swift` and `UnsavedChanges.swift` naming `UndoTests` and the classes of the screens that use them (including plan 70's Log and Add Food classes for the banner), before the `HealthTracker/Shared/ core` line; add `UndoTests` to `ui-test-durations.txt` with an estimate (about 120 s on iPhone), replaced by the measured time from the first CI run. Run `--check`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The banner's Undo reverses the wrong action**: SwiftUI groups undo by event, so the delete's own group closes after the banner appears, and other edits can follow. An edit that registers nothing (a failed save) would leave no group of its own.
    - **Mitigation**: plan 70's guard subscribes after the edit returns and hides on any later group close, undo or redo; this plan offers only when the edit registered an undo (Clarifications). A gate test favourites another food after a delete and checks the banner is gone.
- **`@Environment(\.undoManager)` is nil, or a sheet's own, on iPhone**: the banner would have nothing to undo, or the wrong stack.
    - **Mitigation**: task 1 confirms on the Mac VM's iOS job that the Log's and Foods' environment manager is non-nil and that the delete registered on it (the gate test's Undo proves it). Sheets keep being handed the window's manager, as they are today.
- **A dialog presented from a row breaks the Mac's undo** (issue #256).
    - **Mitigation**: the food-in-use dialog is attached to the Foods view, like the meal dialog on the Log.
- **`interactiveDismissDisabled` on a `NavigationStack` inside the sheet doesn't take effect, or Escape on the Mac bypasses Cancel.**
    - **Mitigation**: the modifier is applied to the sheet's root view; the iOS and macOS gate tests check both the swipe and Escape.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with plan 70's banner**: both plans touch the same component.
    - **Mitigation**: plan 70 owns it and the Log's logged-food deletes (Coordinator); task 2 starts from what's on `main`, moves it to `Shared/` and only generalises it.
- **Later plans (73–76) reshape the same forms**: merge conflicts.
    - **Mitigation**: changes per form are a modifier and one dirty flag; the rule lives in one shared file.
- **Gate time**: a new class adds minutes to every run that selects it.
    - **Mitigation**: one launch per seed, several flows per test, scan and import checks folded into their existing classes; the budget script from plan 65 reports the cost.
- **Existing tests break on the new dialogs.**
    - **Mitigation**: run `ios --changed` and `macos --changed` on the Mac VM before marking the PR ready; fix tests to answer the dialog.
</details>

## Success Criteria

### Primary Success Criteria

1. On iPhone and iPad, deleting a meal, food, recipe, scan or weight, merging foods and clearing the weight goal each show a banner naming the change; its Undo restores exactly that change (rows, links and Health tombstones, via the existing undo record), and VoiceOver announces the banner.
2. The banner disappears on Dismiss, on Undo, when the screen goes away and after any later undoable change, undo or redo; it never undoes a different action (gate test).
3. Deleting a food or recipe that a recipe contains or that has been logged asks first on iPhone, iPad and Mac, naming the recipes and log; Cancel keeps it. Unused foods delete at once with the banner. Meals keep their confirmation.
4. The food form, recipe editor, scan review and recipe import can't be swiped away while dirty, and Cancel (Escape on the Mac) asks "Discard Changes" / "Keep Editing"; untouched forms close at once. Meal, weight and amount forms are unchanged.
5. Every banner in the app (plan 70's Log Again, one-tap log and logged-food delete, and this plan's) is the one shared banner view with one undo guard; deleting logged foods in the Log still offers Undo.
6. `swift test` passes in `Packages/HealthCore`; HealthStore tests, the Mac VM `build` and `ios --changed` / `macos --changed` pass; CI is green with no new warnings; `ui-test-selection.sh --check` is clean.
7. The PR shows screenshots of the banner (Log, Foods, Weight), the food-in-use dialog and the discard dialog on iPhone (light and dark, and larger text) and the Mac dialogs, plus a short recording of delete-then-Undo on iPhone.

## Self Validation

After all tasks are done:

1. `cd Packages/HealthCore && swift test` on Linux; confirm `FoodDeletionImpactTests` ran and passed.
2. `grep -rln "regularMaterial, in: .capsule" HealthTracker` lists only the shared banner file (no second capsule implementation), and `grep -rn "interactiveDismissDisabled" HealthTracker` shows the new uses only through `guardsUnsavedChanges` (plus the three existing sheets).
3. `grep -rn "setActionName" HealthTracker/Foods/FoodsView.swift HealthTracker/Weight/WeightView.swift HealthTracker/Log/LogView.swift` lists the new delete action names.
4. `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed`. If it exits 75, push, mark the PR ready and rely on CI.
5. `scripts/mac-vm/run.sh ios --evidence` restricted to `UndoTests` (or CI with the `ui-evidence` label): open the attachments and check each screen in the Demo Readiness list below looks right in light, dark and AccessibilityXXXL; check the banner doesn't cover the last row.
6. Record the iPhone delete-then-Undo flow (XCUITest screen recording or simulator capture) and attach it to the PR.
7. `.github/scripts/ui-test-selection.sh --check` reports no unmapped path, and `ui-test-selection.sh ios` with the shared banner file's path includes `UndoTests`.

**Demo readiness** (seed: the existing UI test seed with Rolled oats, Banana, Oikos Yogurt in a recipe and logged, and a few weights):
- Log with the banner after deleting a meal; Foods with the banner after deleting an unused food; Weight with the banner after deleting a weight.
- The food-in-use dialog for a food in two recipes and logged several times.
- The discard dialog on New Food and on the recipe editor.
- Mac: the food-in-use dialog and Edit > Undo Delete Food.

## Documentation

- **README**: a short paragraph (near the iOS shell description, line 11) saying that on iPhone and iPad a banner offers Undo after a delete, that deleting a food a recipe or the log uses asks first, and that the food form, recipe editor, scan review and recipe import ask before discarding changes. Update "To Review" (line 406) to mention the banner after a dismiss.
- **CLAUDE.md**: one convention line: on iOS, every delete or destructive edit offers Undo through the shared banner and `.undoBanner` (plan 70's undo guard), recorded through `ModelContext.edit(undoManager:_:)` with an action name; forms holding more than a value or two use `guardsUnsavedChanges`; delete foods through the Foods view's confirmation when in use.
- **docs/ui-text.md**: add "Discard Changes" / "Keep Editing" and the banner's "Undo" to the glossary or examples, and the "Deleted …" message pattern.
- No change to `docs/backup-format.md` or the schema.

## Resource Requirements

### Development Skills

SwiftUI on iOS and macOS (sheets, `confirmationDialog`, `safeAreaInset`, accessibility announcements), `UndoManager` notifications and grouping, SwiftData relationships for the impact count, XCUITest.

### Technical Infrastructure

The Linux VM for HealthCore; the Mac VMs (`scripts/mac-vm/run.sh`) or CI for HealthStore tests, the app build and UI tests. No new dependency.

## Integration Strategy

Land after plan 70 (Coordinator: 70 is implemented first), reusing its banner and undo guard. If 70 somehow hasn't landed, task 2 builds them to plan 70's specification. Open the PR as a draft, iterate on the Mac VMs, then mark it ready.

## Notes

- Findings verified as above; the one correction is that deleting a food does not change recipe nutrition (D1).
- B11's "hide Edit mode delete controls" is deliberately left out (see Clarifications).
- The watch's undo (W1) is plan 82's.
- 2026-12-16 (refinement): pinned how the banner recognises its own undo group (`groupingLevel`/`canUndo`, replacing an unconditional "ignore the first close"), the scan review's `onDismissScan` callback, Clear Weight Goal's banner host (My Goals only, not the welcome), `FoodDeletionImpact`'s location, the `UndoTests` duration estimate, and left the scan review's Use/Update Existing out of scope.
- 2026-12-16 (coordinator update): plan 70 (PR #314, implemented first) owns A9 (Undo after deleting logged foods in the Log) and builds the shared banner and undo guard. This plan reuses them (moved to `Shared/`), drops its own HealthCore `UndoOffer`, and covers every other delete and destructive edit; it adds the Log's logged-food delete banner only if it isn't on `main` when it runs. The Mac food-in-use confirmation stays.

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    002[Task 2: Reuse plan 70's banner on any screen] --> 003[Task 3: Undo banner call sites]
    001[Task 1: HealthCore FoodDeletionImpact]
    001 --> 004[Task 4: Confirm deleting a food in use]
    003 --> 004
    005[Task 5: Unsaved-changes guard, food form, scan review] --> 006[Task 6: Guard recipe editor and imports]
    003 --> 007[Task 7: UndoTests and selection map]
    004 --> 007
    006 --> 007
    003 --> 008[Task 8: Docs]
    004 --> 008
    006 --> 008
```

### ✅ Phase 1: Rule, banner reuse and the form guard
**Parallel Tasks:**
- ✔️ Task 1: HealthCore rule: FoodDeletionImpact
- ✔️ Task 2: Reuse plan 70's banner and undo guard on any screen
- ✔️ Task 5: Unsaved-changes guard, food form and scan review

### ✅ Phase 2: Recipe forms
**Parallel Tasks:**
- ✔️ Task 6: Unsaved-changes guard, recipe editor and recipe import (depends on: 5)

### ✅ Phase 3: Banner call sites
**Parallel Tasks:**
- ✔️ Task 3: Offer Undo after every delete and destructive edit on iOS (depends on: 2)

### ✅ Phase 4: Food-in-use confirmation
**Parallel Tasks:**
- ✔️ Task 4: Confirm deleting a food in use (depends on: 1, 3)

### ✅ Phase 5: Tests and docs
**Parallel Tasks:**
- ✔️ Task 7: UndoTests, existing test fixes and the selection map (depends on: 3, 4, 6)
- ✔️ Task 8: Document Undo, the confirmation and the discard guard (depends on: 3, 4, 6)

### Post-phase Actions

Open the PR as a draft, run the Mac VM `packages`, `build`, `ios --changed` and `macos --changed`, add the `ui-evidence` label for screenshots, then mark it ready.

### Execution Summary
- Total Phases: 5
- Total Tasks: 8

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
- HealthCore `FoodDeletionImpact` (with Linux tests) and HealthStore `RecipeStore.deletionImpact` count the recipes and logs that use foods being deleted. Foods deletes (swipe, context menu, Mac ⌫) ask first when a food is in use, on iOS and macOS.
- `UndoOffer.after` and `.undoBanner` (`HealthTracker/Shared/UndoBanner.swift`) reuse plan 70's `ActionBanner` and `expiresOnUndoChange`. On iOS they offer Undo after Foods deletes, merges and scan dismisses, Weight deletes, Clear Weight Goal, and the Log's food and meal deletes.
- `guardsUnsavedChanges` and `CancelButton` (`HealthTracker/Shared/UnsavedChanges.swift`) ask Discard Changes or Keep Editing in the food form, the scan review, the recipe editor and recipe import, and stop a dirty sheet being swiped away.
- New `UndoTests` (gate and evidence), updated tests that cancel dirty forms, the selection map, and the README, CLAUDE.md and `docs/ui-text.md`.

### Noteworthy Events
- Review gate JSON (the first call passed the harness as `claude-code` and was rejected by its usage check; the call below used `claude`):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. …","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. …"}`
- An independent review subagent reviewed the diff instead.
  - Acted on:
    - Name the action only while the edit's undo group is open (`groupingLevel > 0`), so a failed edit can't rename or offer an older change.
    - Count only the weights actually deleted.
    - Capture the food-in-use title when the question opens.
    - Widen the `UnsavedChanges.swift` map entry.
    - Make the "These foods are…" plural wording accurate.
    - Make no VoiceOver announcement where no banner shows (welcome screen).
    - Correct the scan-reading discard message.
    - Tighten the swipe-down assertion.
  - Ignored:
    - "Delete 3 foods?" against "Delete 3 Foods": sentence-case titles and title-case buttons follow `docs/ui-text.md`.
    - A question vanishing when a reading finishes beneath it: the next Cancel asks again.
    - The macOS `sheets.buttons["Cancel"]` fallback: it's only used where no form is open.
- FoodsView hit a type-check timeout. The fix was to move its banner and dialog onto `foodList`.
- iOS shows confirmation dialogs as popovers with no Cancel button. The tests close them by tapping clear of the popover.

### Necessary follow-ups
None.
