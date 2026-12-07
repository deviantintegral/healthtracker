---
id: 55
summary: "Have label scans suggest the name people use for a product (\"Doritos Nacho Cheese\", not \"Nacho Cheese\"), through the on-device model's instructions, measured against the label fixtures"
created: 2026-12-06
---

# Plan: Everyday Names From Label Scans

## Original Work Order

> **#119: Label scan naming isn't intuitive**
>
> For example, one item was "Nacho Cheese" Doritos. Normal people think of them as Doritos first. Perhaps we could use a local model to infer a better name from the scanned text?

(No comments.)

## Plan Clarifications

The plan was first written in autonomous mode. The user answered the open decisions on 2026-12-06 (interactive refinement). Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| How is a better name produced? | User (2026-12-06): change the on-device model's field guide so `name` is "what a shopper would call it": the product line people say first, then the variety or flavour ("Doritos Nacho Cheese", "Cheerios Honey Nut"), never just a flavour. One model call, as today. Rejected: showing "Brand Name" wherever a food is named, leaving scans alone (no flavour rule needed, but it changes every list and every food, not just scans); a second model call that rewrites the name (slower, and #118 already finds scanning slow). |
| What was wrong in the Doritos scan? | User (2026-12-06): the brand was right ("Doritos"); the name was the problem. So this is a naming fix, not brand accuracy (#175). |
| Does the name repeat the brand when the brand is the product line? | User (2026-12-06): yes. "Doritos Nacho Cheese" with brand "Doritos", "WowButter Creamy" with brand "WowButter". The Foods list then shows the brand again on the row's second line ("Doritos · 150 kcal"); that duplication is accepted, with no UI change. The name never adds a manufacturer printed separately from the product line (not "Frito-Lay Doritos Nacho Cheese"). The brand field stays the brand as printed. |
| Which model? | Auto-resolved from the work order ("a local model") and CLAUDE.md ("No network calls in the scanning pipeline unless a build-flagged model tier is chosen"): the on-device Foundation Models model `LabelScanner` already uses; no new model or network. |
| Is the name still in the app's language? | Auto-resolved from plan 37 (archived): yes; the instructions keep naming the app's language, and greedy sampling keeps it repeatable. |
| Is anything saved automatically? | Auto-resolved from CLAUDE.md ("Never auto-save AI output"): no. The name only pre-fills the food form, where the user can change it. |
| Do saved foods change? | Assumption: no. Foods already saved keep their names; only new scans change. |
| Who decides the fixtures' everyday names? | User (2026-12-06): Claude proposes them and lists each change (old name → new name) in the PR; the user confirms them there before merging. |
| Is there a Doritos-style fixture? | User (2026-12-06): the user will add front and panel photos of a Doritos-style product. Implementation waits for them, or asks the user, before the fixture task; it doesn't invent or download photos. |
| How is it measured? | Auto-resolved from `Packages/LabelScanning/Tests/LabelScanningTests/EvaluationTests.swift` and plan 37: the evaluation (`LABEL_SCANNING_EVALUATION=1`, an Apple Intelligence Mac only; not a VM or CI) scans each fixture in `LabelScanningEvaluation/Fixtures/` 3 times. Both runs (`main` and the branch) are scored against the same new `expected.json` names, so the before/after counts compare. Names match only exactly (ignoring case, spacing and punctuation), so a reasonable variant ("Doritos Nacho Cheese Chips") counts as a miss; the PR lists each name miss with what the scan said. |
| Does duplicate matching change? | Auto-resolved from `DuplicateMatcher` (HealthCore): no code change. It already removes a whole brand from either name before comparing (lines 142–147, test `aBrandInTheOtherNameCountsAsTheSameBrand`), so "Doritos Nacho Cheese" and "Nacho Cheese" (both brand Doritos) already match. New tests are regression cases, plus the one case not covered today: a manufacturer brand ("Frito-Lay") with the product line only in the new name. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format change. |
| Does this overlap #175? | Auto-resolved: #175 tracks scan accuracy (brand, Calories, missing nutrients) and also edits the model's instructions. This plan changes only the `name` guide and the fixtures' names; whichever lands second rebases and re-runs the evaluation. |

## Executive Summary

A label scan names a food by what's printed as the product name, without the brand, so a bag of Doritos becomes "Nacho Cheese" (with the brand correctly read as "Doritos"). People think of it as Doritos. This plan changes the on-device model's instructions so the suggested name is the one a shopper would use: product line first, then variety, even when the product line is also the brand. The brand field stays as printed. It's still one on-device call with no network, and the name only pre-fills the form the user reviews.

The code change is small (a field guide plus regression tests). Measuring it needs an Apple Intelligence Mac and the label fixtures, so the plan proposes everyday names for the fixtures (the user confirms them in the PR), adds a Doritos-style fixture from photos the user supplies, and reports the evaluation before and after against the same expected names.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The name guide says "Product name from the front, without the brand". | It asks for the name a shopper would use: product line first, then variety, repeating the brand when it is the product line, using only words printed on the package. | #119. |
| The four fixtures (`LabelScanningEvaluation/Fixtures/*/expected.json`, all `"status": "draft"`) expect printed names. | They expect everyday names the user confirmed in the PR; a fifth, Doritos-style fixture is added. | Measure the change. |
| The fixtures README says to enter values "as printed". | Its step 6 says `name` is the everyday name (product line, then variety); every other value is still as printed. | Keep new fixtures consistent. |
| README step 2 says the draft holds "name, brand … as printed". | It says the name is the one a shopper would use, and the brand is as printed. | Docs match behaviour. |

### Background

- `GeneratedLabel` (`Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift`) holds the `@Guide` descriptions; `FoundationModelLabelReader.instructions(for:)` holds the session instructions ("Give the product name in …").
- The transcribe-then-generate fallback's transcriber prompt only copies text, so it needs no change.
- Foods search already matches brand words (`Food.matches`, `Packages/HealthStore/Sources/HealthStore/Queries.swift`), and the Foods list shows the brand under the name (`HealthTracker/Foods/FoodsView.swift`). The problem is the name itself, wherever it's shown alone (the log, Siri, the watch, the form).
- Plan 37 (archived) made scans repeatable and in the app's language; #175 tracks accuracy and notes that the fixtures' values are still unverified drafts; #118 tracks scan speed.
- Vision OCR and Apple Intelligence don't work in a VM or on CI (CLAUDE.md), so CI runs only the stubbed `LabelScanning` tests.

## Architectural Approach

```mermaid
flowchart LR
    P[Photos] --> O[Vision OCR] --> M[Foundation Models: GeneratedLabel]
    M -->|name: everyday name, brand: as printed| N[HealthCore normaliser and checks]
    N --> F[Food form, user reviews and saves]
```

### Model Instructions (LabelScanning)

**Objective**: ask for the everyday name.

Rewrite the `name` `@Guide` description and the matching sentence in `instructions(for:)` per the clarifications: the product line shoppers say first, then the variety or flavour, never only a flavour; repeat the brand when it is the product line; never add a separately printed manufacturer; use only words printed on the package; in the app's language. Give one or two short examples. The `brand` guide stays the brand as printed. No new fields, no second call.

### Fixtures and Evaluation (LabelScanning Tests)

**Objective**: measure it.

- Propose an everyday name for each fixture in `LabelScanningEvaluation/Fixtures/` and change `expected.json` only where it differs from the printed name. Leave `status` as `draft`: names aren't the values #175 asks to verify. List each change in the PR for the user to confirm.
- Add a Doritos-style fixture from the user's photos, processed per the fixtures README (crop, resize, re-encode, strip metadata, GPS check). **Dependency:** wait for the photos or ask the user; don't start this step without them. If they don't arrive, the PR says the Doritos case is unmeasured.
- Update the fixtures README's step 6 for `name`.
- Run the evaluation on `main` and on the branch, both against the branch's `expected.json`, and put both reports in the PR.

### Duplicate Matching Regression Tests (HealthCore)

**Objective**: keep duplicate suggestions working.

Add `DuplicateMatcherTests` cases:
- "Doritos Nacho Cheese" (brand Doritos) against "Nacho Cheese" (brand Doritos), and the reverse: expected to match with the same brand (already true today; regression only).
- "Doritos Nacho Cheese" (brand Frito-Lay) against "Nacho Cheese" (brand Frito-Lay): expected to match. If it doesn't, stop and report; don't retune the matcher in this plan.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The model over-corrects**: it may prefix generic foods with brands ("Kirkland Almonds") or invent names.
    - **Mitigation**: the guide says to use only words printed on the package; the evaluation checks every fixture, not just snack foods.
- **Exact name matching undercounts**: everyday names vary ("Doritos Nacho Cheese Chips").
    - **Mitigation**: the PR lists every name miss with the scan's value, so the user can judge near misses.
- **No way to measure off an Apple Intelligence Mac**: CI and VMs can't run the model.
    - **Mitigation**: the PR states the evaluation result from a real Mac, or says it's unmeasured.
</details>

<details>
<summary>Implementation Risks</summary>

- **The Doritos photos aren't available**: the key case goes unmeasured.
    - **Mitigation**: ask the user before the fixture step; otherwise ship with the case marked unmeasured in the PR.
- **#175 changes the same instructions**: conflicting edits.
    - **Mitigation**: whichever lands second rebases and re-runs the evaluation.
</details>

## Success Criteria

### Primary Success Criteria

1. Scanning a product whose printed name is only a variety (the Doritos fixture) suggests the everyday name ("Doritos Nacho Cheese"), with the brand unchanged.
2. Scored against the same new `expected.json`, the branch has at least as many name matches as `main`, other fields don't get worse, and repeat scans stay consistent.
3. `swift test` passes in `Packages/HealthCore` (new matcher cases) and the stubbed `LabelScanning` tests pass in CI.
4. The PR includes both evaluation reports from an Apple Intelligence Mac (or says it's unmeasured) and the list of fixture name changes, which the user confirms.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new `DuplicateMatcher` cases pass.
2. Run `swift test --package-path Packages/LabelScanning` (`scripts/mac-vm/run.sh packages`, or CI) and confirm the stubbed tests and fixture checks (GPS metadata, `expected.json` shape) pass, including the new fixture.
3. On an Apple Intelligence Mac, copy the branch's `expected.json` files onto a `main` checkout, run `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation` there and on the branch, and attach both reports.
4. Scan the Doritos fixture's photos in the app on that Mac and screenshot the pre-filled food form. If no such Mac is available, say so in the PR.

## Documentation

- README.md, Label scanning step 2: change "name, brand … as printed" so the name is the one a shopper would use (product line, then variety) and the brand is as printed; the user can edit both before saving.
- `LabelScanningEvaluation/Fixtures/README.md`: step 6 says `name` is the everyday name.
- CLAUDE.md / AGENTS.md: no change.

## Resource Requirements

### Development Skills

Foundation Models guided generation (`@Generable`, `@Guide`), prompt writing, the project's label scanning evaluation.

### Technical Infrastructure

An Apple Intelligence Mac for the evaluation; CI for the stubbed tests; Swift on Linux for HealthCore. The user's photos for the new fixture. No new dependencies.

## Integration Strategy

- Only scan output changes; the food form, saving, duplicate review and barcode corrections are untouched. No schema, backup or HealthStore change.
- One PR (`Closes: #119`, `Refs: #175`) with the guide change, the fixtures and their README, the matcher tests and the README sentence.

## Notes

### Ordering With Other Plans

- #175 (scan accuracy) edits the same instructions; no required order.

### Out of Scope

Renaming saved foods, hiding the repeated brand in the Foods list, names of foods created from barcodes (Open Food Facts or FDC data), verifying the fixtures' nutrient values (#175), and scan speed (#118).

### Change Log

- 2026-12-06: Created in autonomous mode from #119. One Open row (how the name is improved).
- 2026-12-06: Refined (autonomous baseline review). Added the "only printed words" guard, the duplicate-matcher check, the evaluation-only-on-real-Mac limit, and the overlap with #175.
- 2026-12-06: Refined with the user's answers (interactive): the model's instructions change; the name repeats the brand when it is the product line, and the duplicated brand line in Foods is accepted; the Doritos scan's brand was right; Claude proposes fixture names for the user to confirm in the PR; the user supplies Doritos-style photos (recorded as a dependency). Fixed the fixture path, added the fixtures README step 6 change and draft status, scored both runs against the same new `expected.json`, reframed the matcher tests as regression plus the Frito-Lay case, edited README step 2 instead of adding a sentence, described the rejected display option accurately, and added Integration Strategy.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 1: Everyday name guide] --> 003[Task 3: Fixture everyday names]
    003 --> 004[Task 4: Doritos-style fixture]
    002[Task 2: Duplicate matcher regression tests]
```

### ✅ Phase 1: Instructions and Matcher Tests
**Parallel Tasks:**
- ✔️ Task 1: Ask the scan model for the everyday name
- ✔️ Task 2: Duplicate matcher regression tests for everyday names

### ✅ Phase 2: Fixture Names
**Parallel Tasks:**
- ✔️ Task 3: Everyday names for the existing fixtures (depends on: 1)

### ✅ Phase 3: New Fixture
**Parallel Tasks:**
- ✔️ Task 4: Doritos-style fixture from the user's photos (depends on: 3; needs the user's photos). Built from the user's photos as `doritos-nacho-cheese`.

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-07

### Results
- The `name` `@Guide` and `FoundationModelLabelReader.instructions(for:)` ask for what a shopper would call the product: the product line first, then the variety, never only a flavour, the brand repeated when it is the product line, no separately printed manufacturer, only printed words, in the app's language. The brand guide is unchanged. README "Label scanning" step 2 says so.
- `LabelScannerTests.theInstructionsNameTheScanLanguage` asserts the new wording.
- `DuplicateMatcherTests`: the everyday name matches the printed one under the product-line brand in both directions (`.same` name and brand), and under a manufacturer brand (Frito-Lay, `.similar` name, `.same` brand). No matcher change was needed.
- Fixture names (draft, for the user to confirm in PR #254): Dole "Pineapple Passion Mango Cocktail" → "Dole Pineapple Passion Mango Cocktail"; Just Soup "Creamy Broccoli & Cheese" → "Just Soup Creamy Broccoli & Cheese"; Old El Paso "Stand 'n Stuff Taco Dinner Kit" → "Old El Paso Stand 'n Stuff Taco Dinner Kit"; WowButter "Creamy Toasted Soy Spread" → "WowButter Creamy". Fixtures README step 6 describes the everyday name.
- New fixture `doritos-nacho-cheese` (front and panel from the user's photos, processed per the fixtures README): expects "Doritos Nacho Cheese", brand "Doritos", per package (28 g), values as printed, `draft`.

### Noteworthy Events
- Task 4 (Doritos-style fixture) waited for the user's photos, which arrived after the first pass; the fixture was then built from them. ImageMagick was installed with apt for cropping. Scanning it (success criterion 1) still needs an Apple Intelligence Mac.
- Self Validation 3 and 4 (the Apple Intelligence evaluation before and after, and scanning the Doritos photos in the app) need an Apple Intelligence Mac, which isn't available to the agent, VMs or CI. Unmeasured.
- Both Mac VMs were unreachable (run.sh exit 75), so the LabelScanning package tests ran only on CI.
- The app's UI-test stub scan (`LabelScanService`) keeps the printed name "Pineapple Passion Mango Cocktail": it stands in for the model, and UI tests (including the duplicate review's brand-in-name match) depend on it.
- Tasks were small, so the orchestrator executed them directly instead of dispatching sub-agents.
- Review gate JSON line, verbatim: `{"kind":"skipped","reason":"base-commit-absent","detail":"No base commit was recorded at /home/andrew/github.com/deviantintegral/healthtracker/.claude/worktrees/agent-aed284cd442be5448/.ai/strikethroo/plans/55--label-scan-everyday-names/review/base-commit.json, so the review had no anchored diff scope and the review gate was skipped.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No base commit was recorded at /home/andrew/github.com/deviantintegral/healthtracker/.claude/worktrees/agent-aed284cd442be5448/.ai/strikethroo/plans/55--label-scan-everyday-names/review/base-commit.json, so the review had no anchored diff scope and the review gate was skipped."}`
- Independent review (fresh sub-agent over `git diff origin/main...HEAD`): no significant findings. Fixed: the Frito-Lay test now also asserts the name is `.similar`. Ignored: putting the brand-repeat and manufacturer rules into `instructions(for:)` as well as the guide (the plan scopes those rules to the `name` guide; revisit if the evaluation shows the model adding a manufacturer); a comment on the UI-test stub name (not needed).

### Necessary follow-ups
- Run the evaluation on an Apple Intelligence Mac on `main` and on this change against the new `expected.json` names, and compare name matches.
