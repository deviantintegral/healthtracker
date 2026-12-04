---
id: 8
summary: "Detect likely duplicate Foods in the scan review (Use Existing, Update Existing or Save as New) and add a manual, undoable Merge Foods command"
created: 2026-12-03
---

# Plan: Duplicate Food Detection

## Original Work Order

> Duplicate-Food detection when scanning.

Context passed along with the work order: plan 05 puts duplicate-Food detection and merging out of scope. Scanning will create near-duplicates quickly: the same product scanned twice, or a scan of a Food already typed in by hand. Merging existing duplicates (repointing FoodEntries' optional Food link, with snapshots unchanged) was to be asked about, not decided. This plan depends on plan 05.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| When a scan matches an existing Food, what can the user do? | User: the scan review shows a "Possible duplicate" section with up to 3 likely matches. Each offers **Use Existing** (discard the scan) or **Update Existing** (overwrite that Food's label values, and its thumbnail, with the reviewed scan). **Save as New** stays available. |
| Is merging existing duplicates in scope? | User: yes, manual only. The user selects 2 or more Foods, chooses Merge Foods…, and picks the Food to keep. FoodEntries' optional Food links are repointed to it (snapshots unchanged), the other Foods are deleted, and the whole merge is one undo step. No automatic "Find Duplicates" view. |
| What counts as a likely duplicate? | User: a ranked score combining name and brand similarity (case-, accent- and word-order-insensitive, tolerant of a missing brand) with nutrient closeness after normalising to a common basis. Up to 3 candidates above a threshold. The logic lives in HealthCore and is tested on Linux. |
| Where does the duplicate check run? | User: in the scan review flow only, not on manual New Food or Edit Food. |
| Backwards compatibility? | User: none needed. |
| What does Update Existing overwrite? | User (refinement): keep the existing Food's name, brand and notes. Replace its label basis, serving sizes and nutrients with the reviewed scan, and set its thumbnail from the scan. |
| On merge, what happens to the merged Foods' fields? | User (refinement): the kept Food keeps its own values. Its empty fields (thumbnail, brand, notes) are filled from the merged Foods, most-logged first. Still one undo step. Serving sizes are not combined. |
| How is dark mode shown in the evidence? | User (refinement): the UI tests take every new screenshot in both light and dark appearance, on iOS Simulator and macOS. |
| How is iPad shown in the evidence? | User (refinement): a CI step takes screenshots on an iPad simulator, and runs only when app code changes. Several plans need it, so this plan adds the shared iPad screenshot CI step only if no earlier plan has added it yet. |
| What happens to another window's open sheet for a Food that a merge deletes? | Auto-resolved (existing app pattern: one enum-driven sheet per screen, `@Query`-driven lists): the sheet closes when its Food no longer exists, and the list's selection drops the deleted Foods. |

## Executive Summary

Plan 05 lets the user create Foods from photos. That makes duplicates easy to create: scanning a product twice, or scanning something already typed in by hand. This plan catches those at the moment they would happen. When a scan's review form opens, the app compares the draft with the existing Foods and, if any are likely the same product, shows up to three of them in a "Possible duplicate" section. The user can use the existing Food instead, update the existing Food's nutrition and photo from the scan (keeping its name), or save the scan as a new Food anyway. Nothing is merged or overwritten without the user choosing it.

Because duplicates can already exist (from scans before this plan lands, from typing, or from two synced devices), the plan also adds a manual Merge Foods… command. The user selects two or more Foods, picks the one to keep, and the app repoints every logged FoodEntry to it, fills any blank photo, brand or notes from the others, and deletes them. Logged history doesn't change: each FoodEntry keeps the name and nutrient snapshot it took when it was logged. The merge is a single undoable step.

The matching rules (name normalisation, brand handling, nutrient comparison across label bases, scoring and ranking) are deterministic and live in HealthCore, so they're unit-tested on Linux. HealthStore gets two small helpers (find candidates, merge), and the app adds the review section and the merge flow, with Mac menu commands, keyboard shortcuts, undo and multi-window support. No schema change is expected.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Saving a scan always creates a new Food (plan 05) | The scan review shows likely matches with Use Existing, Update Existing or Save as New | Scanning shouldn't silently create near-duplicates |
| No way to combine two Foods | Merge Foods… on 2+ selected Foods, keep one, repoint entries, one undo step | Clean up duplicates that already exist or arrive via sync |
| Food search is a substring match on name or brand | A HealthCore similarity score over name, brand and nutrients | Substring search misses reordered words, accents, missing brands and different label bases |
| Foods list selection supports edit and delete | It also supports Merge, on iPhone, iPad and Mac | Merge acts on a selection |

### Background

- **Plan 03 data model** (`Packages/HealthStore/Sources/HealthStore/SchemaV2.swift`): `Food` has a name, optional brand and notes, label basis, serving sizes and nutrients (stored as JSON), timestamps, and an inverse `entries` relationship with a nullify delete rule. `FoodEntry` snapshots the name, brand, basis, serving sizes and label nutrients at log time, and keeps an optional `food` link. Repointing that link changes nothing a FoodEntry displays or totals, so a merge never alters history.
- **Value types** in HealthCore (`LabelBasis`, `ServingSize`, `NutrientValues`, `ServingScaler`) are what the matcher compares. Converting per-serving values to per 100 g uses the serving's gram weight, which the existing scaling code already handles.
- **Plan 05** (in progress, PR #25, branch `feature/05--ai-nutrition-label-scanning`): its task 06 adds `ScanReviewSheet(front:panel:)`, which runs the scan and opens a pre-filled `FoodForm`, saving through `modelContext.edit(undoManager:)`. Its task 07 adds scan entry points in the Foods toolbar and in the "add FoodEntry" food picker. Its task 09 adds a UI test that uses a stubbed scanner (`-stub-label-scanner YES`). Its task 12 adds an optional Food thumbnail in a new schema version. This plan builds on all four and can't run until plan 05 is merged.
- **Existing app patterns** this plan reuses: one enum-driven sheet per screen (stacked sheets don't present reliably on macOS); File menu requests passed via focused values (`NewItemCommands`, `SectionCommands`); every edit wrapped in `modelContext.edit(undoManager:)` so the editing window's undo manager records it.
- **No schema change**: a merge only sets `FoodEntry.food` and deletes Foods. Update Existing writes fields that already exist (including plan 05's thumbnail). If execution finds that a schema change is needed after all, it goes in the next schema version after the ones plans 04 and 05 add, additive and CloudKit-safe, per CLAUDE.md.

## Architectural Approach

```mermaid
graph TD
  subgraph Core["HealthCore (Linux-tested)"]
    Norm[Name normalisation<br/>case · accents · punctuation · word order]
    Nut[Nutrient closeness<br/>common basis per 100 g / 100 ml]
    Score[DuplicateMatcher<br/>score, threshold, top 3]
    Norm --> Score
    Nut --> Score
  end
  subgraph Store["HealthStore"]
    Cand[Food candidates for a draft]
    Merge[Merge Foods: repoint entries, delete others]
  end
  subgraph App["HealthTracker app"]
    Review[Scan review: Possible duplicate section]
    MergeUI[Merge Foods sheet<br/>menu command · context menu · shortcut]
  end
  Cand --> Score
  Review --> Cand
  Review -->|Use Existing / Update Existing / Save as New| Store
  MergeUI --> Merge
```

### Matching Rules in HealthCore

**Objective**: Decide deterministically, and testably on Linux, which existing Foods are probably the same product as a scanned draft.

- A small value type describes a Food for matching: an opaque identifier, name, optional brand, label basis, serving sizes and nutrients. HealthCore never sees SwiftData.
- **Name and brand similarity**: fold case and diacritics, drop punctuation and filler, and compare token sets, so "Greek Yogurt, Plain" and "plain greek yogurt" match and word order doesn't matter. Brand is compared when both sides have one. A missing brand on either side (common for hand-typed Foods) is neutral, not a mismatch. A brand that appears in the other Food's name counts as present (for example, name "Cheerios" with brand "General Mills" versus name "General Mills Cheerios" with no brand).
- **Nutrient closeness**: convert both Foods to a common basis (per 100 g, or per 100 ml) using the label basis and serving weights. Then compare the core label nutrients (energy, fat, carbohydrate, protein, sugars, sodium) with a relative tolerance and a small absolute floor for near-zero values. When the bases can't be compared (grams versus millilitres, or a per-serving label with no weight), nutrient closeness is unknown and the score relies on the name.
- **Score and ranking**: the name and brand similarity must pass a floor before nutrients count. That prevents two unrelated foods with similar macros from matching. Close nutrients raise the score, and clearly different nutrients (for example "Cheerios" versus "Honey Nut Cheerios") lower it. Candidates above a threshold are returned, best first, at most 3, with a ranking that stays the same for equal scores. Each result also says why it matched (name, brand, nutrients), so the UI can explain it.
- Thresholds and tolerances are constants chosen with the tests, which use realistic label data, including bilingual Canadian names and per-100 g European labels.

### HealthStore Helpers

**Objective**: Keep data access and the merge logic out of the UI and covered by HealthStore tests.

- **Candidates**: given a draft's matching description, fetch all Foods (the list is small, as `Food.matching` already assumes), map them to the HealthCore type, and return the matched Foods with their scores and reasons.
- **Update Existing**: apply a reviewed draft's label basis, serving sizes and nutrients, and plan 05's thumbnail, to an existing Food and bump `modifiedAt`. The Food's name, brand and notes are kept (see Plan Clarifications). Its FoodEntries are untouched, so past log entries keep their snapshots.
- **Merge**: given the Food to keep and the Foods to merge into it, set `food` on every FoodEntry of each merged Food to the kept Food, fill the kept Food's empty thumbnail, brand and notes from the merged Foods (most-logged first), then delete the merged Foods. The kept Food's non-empty fields, label data and serving sizes are unchanged (see Plan Clarifications). It is a single function so the caller can wrap it in one `modelContext.edit(undoManager:)` call, which makes it one undo step.

### Possible Duplicate Section in the Scan Review

**Objective**: Show likely matches when the user would otherwise save a duplicate, and let them choose.

- When plan 05's review form shows a parsed draft, it asks HealthStore for candidates. If any score above the threshold, a "Possible Duplicate" section appears at the top of the form. If none do, the section doesn't appear at all (no empty placeholder). Candidates are recomputed when the user edits the name, brand or nutrients, so correcting a misread name can surface or hide a match.
- Each candidate row shows the thumbnail (if any), name, brand, energy per its label basis in the user's energy unit, the number of times it has been logged, and a short reason ("Same name and brand; nutrition within 5%", phrased for people). Rows are VoiceOver-labelled and don't rely on colour.
- **Use Existing**: discard the scan (photos and draft). If the scan started from the "add FoodEntry" food picker, continue to the amount step with the existing Food. If it started from the Foods list, close the review and select that Food in the list.
- **Update Existing**: confirm with a short summary of what changes ("Replaces the nutrition and photo of Cheerios. Its name stays the same, and past log entries don't change."), apply the update, close the review and select the Food. It is undoable in one step.
- **Save as New**: the form's normal Save. It's unchanged, and still undoable.
- When the scan fell back to a blank form (model unavailable), matching still runs on whatever the user types, using the same section.
- Manual New Food and Edit Food don't show this section.

### Merge Foods

**Objective**: Let the user combine duplicates that already exist, safely and undoably.

- **Entry points**: with 2 or more Foods selected in the Foods list, a context-menu item "Merge Foods…" (iPhone, iPad and Mac). On iPhone and iPad, the Foods list gains an Edit mode with multi-selection so a selection exists, and Merge appears in the bottom toolbar while editing. On the Mac, an Edit menu command "Merge Foods…" with a keyboard shortcut (⇧⌘M, checked against existing shortcuts) acts on the focused window's selection through a focused value, following the `NewItemCommands` pattern. It is disabled unless the focused window shows Foods with 2 or more selected.
- **Merge sheet**: lists the selected Foods with name, brand, energy, thumbnail and logged-entry count, with the most-logged Food pre-chosen as the one to keep. The user picks the Food to keep, and the sheet explains the result in plain words ("3 log entries will point to Cheerios. Their logged nutrition doesn't change. 1 Food will be removed."), including any blank fields that will be filled ("Cheerios gets the photo from Cheerios Original."). Merge applies it as one undoable step. Cancel changes nothing.
- Each window has its own selection and sheet, so two windows can merge independently. Undo uses the window's own undo manager, as everywhere else in the app. If another window has an edit sheet open for a Food that a merge deletes, that sheet closes, and the deleted Foods drop out of every window's selection.

### Tests and Evidence

**Objective**: Prove the rules on Linux, the data operations on macOS CI, and the UI with screenshots.

- **HealthCore (Linux and CI)**: name normalisation (case, accents, punctuation, word order, bilingual names), brand handling (missing, matching, brand inside the name), nutrient comparison across per-serving, per-100 g and incomparable bases, the name floor, the threshold, the top-3 limit and deterministic ordering, and near-miss non-matches (flavour variants, different brands of the same food).
- **HealthStore (macOS CI)**: candidates for a draft. Update Existing replaces the label data and thumbnail, keeps the name, brand and notes, and leaves its FoodEntries' snapshots unchanged. Merge repoints every entry, deletes the merged Foods, fills only the kept Food's empty thumbnail, brand and notes (most-logged donor first), leaves its other fields unchanged, and leaves daily totals unchanged before and after. Undoing a merge restores the Foods and their links.
- **UI test (iOS Simulator and macOS)**: it extends plan 05's stubbed scan test. A hand-typed Food is seeded with realistic data (for example "Cheerios", General Mills, per ⅔ cup (29 g)), and the stubbed scan returns the same product read from a label. The test asserts the Possible Duplicate section and takes screenshots. Use Existing, Update Existing and Save as New are each exercised. A separate test merges two realistic duplicates (for example "Plain Greek Yogurt" and "Greek yogurt, plain 0%", each logged once), asserts one Food remains and the Log still shows both entries with unchanged calories, then undoes and asserts both Foods are back. On macOS it drives Edit > Merge Foods… and its shortcut.
- **Light and dark**: every new screenshot is taken in both appearances, on iOS Simulator and macOS, by switching the app's appearance for the screenshot steps (see Plan Clarifications).
- **iPad**: add the shared iPad screenshot CI step if no earlier plan has added it yet. It runs the screenshot UI tests on an iPad simulator, only when app code changes (`HealthTracker/`, `HealthTrackerUITests/`, `Packages/`, `project.yml`), and its screenshots join the `ui-media` artifact. If an earlier plan already added it, only make sure this plan's screenshot tests run in it. Lint the workflow with `actionlint`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **False positives annoy, false negatives miss duplicates**: a threshold set too low flags flavour variants; set too high, it misses hand-typed Foods with different wording.
    - **Mitigation**: the name floor plus nutrient closeness, tests built from realistic near-miss pairs, and a UI that only suggests. Save as New is always one tap away.
- **Comparing different label bases**: per-serving Foods without a serving weight, or grams versus millilitres, can't be normalised.
    - **Mitigation**: treat nutrient closeness as unknown, not as a mismatch, and rely on name and brand. Covered by tests.
- **Merge while another device logs to a merged Food**: CloudKit may deliver a new FoodEntry pointing at a Food that this device deleted.
    - **Mitigation**: the nullify delete rule leaves that entry with no link and its snapshot intact, so history is still correct. Documented as a known limitation, and the user can re-merge if needed.
- **Undo persistence**: plan 04's branch records undo-persistence tests as known issues.
    - **Mitigation**: merge and update use the same `modelContext.edit(undoManager:)` path as every other edit, and the HealthStore tests check that undoing a merge restores links. Any remaining undo-persistence gap is reported as plan 04's existing known issue, not hidden.
</details>

<details>
<summary>Implementation Risks</summary>

- **Plan 05's review flow isn't built yet**: the hook point (`ScanReviewSheet` and its `FoodForm`) may differ from its task description.
    - **Mitigation**: this plan runs only after plan 05 merges, and its tasks read the real review code first.
- **App and UI code can't be built in the Linux VM**: it's verified only by CI or on a Mac.
    - **Mitigation**: keep the logic in HealthCore, push early, and report anything CI can't check (multiple iPad windows, a real Mac's shortcuts and undo) as unverified.
- **iOS multi-selection changes the Foods list**: adding Edit mode could disturb existing swipe-to-delete or row taps.
    - **Mitigation**: use the standard `EditButton` and `List(selection:)` behaviour, and keep the existing UI tests passing.
</details>

## Success Criteria

### Primary Success Criteria

1. HealthCore matching tests pass on Linux (`swift test` in `Packages/HealthCore`), covering every rule in "Matching Rules in HealthCore", including the near-miss non-matches.
2. HealthStore tests pass on macOS CI. They cover candidates, Update Existing (label data and thumbnail replaced, name, brand and notes kept, FoodEntry snapshots unchanged), merge (every entry repointed, merged Foods deleted, only empty fields filled, daily totals unchanged), and undo of a merge.
3. On iOS Simulator and macOS, a stubbed scan of a product that matches a seeded Food shows the Possible Duplicate section with that Food first. Use Existing, Update Existing and Save as New each behave as described, and each is undoable where it changes data.
4. Merge Foods… works from the context menu on iPhone, iPad and Mac, from Edit mode on iPhone and iPad, and from the Edit menu with its shortcut on the Mac. It acts on the focused window only, is one undo step, and leaves the Log's history and daily totals unchanged.
5. **Demo ready** (POST_EXECUTION "Demo Readiness"): every new or changed screen (the Possible Duplicate section, the Update Existing confirmation, the Foods list in Edit mode, the Merge Foods sheet and the Mac menu command) has real copy and no placeholder or debug UI. The section is absent, not empty, when there are no matches. Long names don't truncate badly. Energy uses the user's unit. Controls have VoiceOver labels. Each looks correct on iPhone, iPad and Mac, in light and dark mode, and at a larger Dynamic Type size on iOS. Anything CI can't show (a real Mac's shortcuts and undo, multiple iPad windows) is listed in the PR as unverified.
6. Screenshots of each of those screens on iPhone and iPad simulators and macOS, in light and dark mode, plus a video of the scan-to-Use Existing flow and of a merge followed by undo, are produced by XCUITest attachments with realistic sample data and embedded in the plan's PR description per POST_EXECUTION.
7. No schema change (or, if one proves necessary, a new additive, CloudKit-safe version listed in the migration plan), no new dependencies, and no network use.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0 with the duplicate-matching tests listed in the output.
2. Run `grep -rnE 'import (SwiftUI|SwiftData|UIKit|AppKit)' Packages/HealthCore` and confirm no matches. Run `git diff origin/main -- Packages/HealthStore/Sources/HealthStore/` and confirm no model or schema changes, or, if there are any, that they are a new `VersionedSchema` listed in `HealthStoreMigrationPlan`.
3. Push the branch, watch CI with `gh run watch`, and confirm the HealthStore tests and the new UI tests pass on macOS and the iOS Simulator. Inspect failures with `gh run view --log-failed`.
4. Run `actionlint` on the changed workflow. Confirm the iPad screenshot step exists once (added here or by an earlier plan), is skipped on a docs-only change, and ran on this branch. Download the `ui-media` artifact (`gh run download <run-id> -n ui-media`) and open every new screenshot. Confirm it shows the expected screen with realistic data, in both appearances, and passes each Demo Readiness item. Fix and re-run if not.
5. Embed the screenshots and videos in the PR with `gh pr edit --attach`, read the body back, and confirm every attachment URL returns HTTP 200.
6. In the PR description, list what couldn't be checked on CI (multiple iPad windows, a real Mac's ⇧⌘M and Edit > Undo, two windows merging independently, CloudKit behaviour of a merge) as unverified.

## Documentation

Yes:

- **README.md**: a short "Duplicate Foods" note in the label scanning section, covering what the review suggests, what Update Existing changes (and that past log entries don't), and how Merge Foods works, including the sync limitation.
- **CLAUDE.md**: a convention line saying that duplicate matching lives in HealthCore, that merging Foods goes only through the HealthStore merge helper (repoint entries, never edit snapshots), and that the scan review never merges or overwrites without the user's choice.

## Resource Requirements

### Development Skills

Swift string folding and tokenisation, nutrition label bases (per serving, per 100 g/ml), SwiftData relationships and undo, SwiftUI lists with multi-selection and Edit mode, macOS `Commands` with focused values, and XCUITest screenshots and recordings.

### Technical Infrastructure

Existing HealthCore, HealthStore and app targets, plus plan 05's LabelScanning stub. CI: the shared iPad simulator screenshot step in `.github/workflows/ci.yml` (added by this plan only if no earlier plan has). No new dependencies.

## Integration Strategy

The plan hooks into plan 05's scan review and its stubbed UI test, reads plan 05's Food thumbnail when it exists, and reuses plan 03's Food form, Foods list, focused-value command pattern and undo helper. It is independent of plan 04 apart from the schema-version ordering note above.

## Notes

- Out of scope: duplicate checks on manual New Food or Edit Food; an automatic "Find Duplicates" view; automatic merging; combining serving sizes or label data from several Foods (only the kept Food's empty thumbnail, brand and notes are filled); barcode or UPC matching; image-similarity matching; any external food database.
- Plan 05 must be merged before this plan runs.

### Change Log

- 2026-12-03: Refined. Update Existing keeps the name, brand and notes. Merge fills the kept Food's empty fields from the merged Foods. Screenshots are taken in light and dark mode, plus the shared iPad screenshot CI step if no earlier plan has added it. Other windows' sheets close for merged-away Foods.

## Task Dependencies

```mermaid
graph TD
    001[Task 01: Duplicate matching rules in HealthCore] --> 002[Task 02: HealthStore helpers]
    002 --> 003[Task 03: Possible Duplicate section]
    002 --> 004[Task 04: Merge Foods UI]
    003 --> 005[Task 05: UI tests and iPad CI]
    004 --> 005
    003 --> 006[Task 06: Documentation]
    004 --> 006
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Matching rules
**Parallel Tasks:**
- ✔️ Task 01: Duplicate matching rules in HealthCore

### ✅ Phase 2: Persistence
**Parallel Tasks:**
- ✔️ Task 02: HealthStore helpers: candidates, Update Existing and Merge (depends on: 01)

### ✅ Phase 3: App UI
**Parallel Tasks:**
- ✔️ Task 03: Possible Duplicate section in the scan review (depends on: 02)
- ✔️ Task 04: Merge Foods: selection, sheet and menu command (depends on: 02)

### ✅ Phase 4: Verification and documentation
**Parallel Tasks:**
- ✔️ Task 05: UI tests, light and dark screenshots, and the iPad screenshot step (depends on: 03, 04)
- ✔️ Task 06: Document duplicate Foods in README and CLAUDE.md (depends on: 03, 04)

### Post-phase Actions
After each phase: commit. Apple-only code (HealthStore, the app) compiles only on CI, so push after phase 4 (or earlier if a phase is risky) and confirm CI.

### Execution Summary
- Total Phases: 4
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
- **HealthCore**: `DuplicateMatcher` and `FoodNameTokens`. Deterministic name, brand and nutrition matching with explained reasons. Linux-tested (16 tests).
- **HealthStore**: `Food.duplicateCandidates`, `Food.replaceLabel` (Update Existing) and `FoodMerge`/`Food.merge`. A merge repoints entries, fills blank fields, keeps a favourite and deletes the others, as one undo step. Tested on macOS CI.
- **UI**:
  - A Possible Duplicate section in the scan review, with Use Existing, Update Existing (confirmed first) and Save as New.
  - Merge Foods… from the context menu, from Edit mode's bottom bar on iPhone and iPad, and from Edit > Merge Foods… ⇧⌘M on the Mac.
- **Tests and CI**: `DuplicateFoodTests` UI tests on Mac, iPhone and iPad in light and dark mode, with a `-seed-duplicate-foods` seed. The iPad screenshot step runs them.
- **Docs**: README and CLAUDE.md.

### Noteworthy Events
- **Review gate:** first run as `code-review.cjs 8 claude-code`, which is the wrong harness name and only printed usage. The second run, `code-review.cjs 8 claude`, printed:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode: Harness executable ... was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}`
  (repeated text shortened with "...": the nested reviewer couldn't write its readiness file without a permission approval.)
- **Independent review (instead of the gate, at the coordinator's request):** a fresh subagent reviewed `git diff origin/main...HEAD`. It found 3 minor issues and acted on all 3 in 7994483:
  1. A brand word was stripped from a name that didn't contain the whole brand, so "Orange Juice" by Simply Orange matched "Apple Juice". Now only a whole brand is stripped. A test fails without the fix and passes with it.
  2. Update Existing ignored form validation. It's now disabled while the draft is invalid.
  3. The scan review could read a food another window had merged or deleted. The section now uses a `@Query` and shows live matches only.
  It found these correct: merge relinking, undo and redo, Health sync (samples come from entry snapshots, so no tombstones or version bumps), thresholds and the CLAUDE.md rules. Nothing was ignored.
- **macOS:** Use Existing from the Foods list left the scan sheet open. Fixed in 145c28f: the presenter clears its sheet, and the section uses the form's `dismiss`.
- **Merges:** main was merged four times, bringing #43, #44 and #48, then #51, then plan 06 (#49), then plan 07 (#37).
  - Plan 06's SchemaV5 moved the duplicate helpers to `SchemaV5.Food`.
  - A merge now keeps `isFavorite` if any merged food was a favourite.
  - Update Existing from a starred scan stars the food.
  - A duplicated `selectedFoods` from the plan 06 merge broke the build (run 47316107544). Fixed in 47a78cc.
- **CI:**
  - Run 47291996585 had an iPad "Failed to launch" timeout. It was reported to the coordinator and fixed by #48 and #51.
  - I cancelled run 47289257894 early, which lost its log. Don't do that.

### Necessary follow-ups
- Run the code review gate where the reviewer harness can write files.
- Check on a real Mac: ⇧⌘M and undo outside XCUITest, and two windows merging.
- Check on two devices: a merge with CloudKit sync, where an entry logged to a merged-away food on another device keeps its snapshot but loses its link.
