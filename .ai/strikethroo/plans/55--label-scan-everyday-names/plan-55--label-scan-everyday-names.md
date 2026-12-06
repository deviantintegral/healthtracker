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

The plan was written and refined in autonomous mode while the user was away. Rows marked **Open — needs user** wait on the user; every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| How is a better name produced? | **Open — needs user.** Recommended (A): change the on-device model's field guide so `name` is "what a shopper would call it": the product line or brand name people say first, then the variety or flavour ("Doritos Nacho Cheese", "Cheerios Honey Nut"), never just a flavour; `brand` stays the brand as printed. One model call, as today. (B) Keep the scan as is and change how foods are shown: lists show "Brand Name" when the name alone is a flavour. That needs a rule for "a flavour", which isn't reliable. (C) A second model call that rewrites the name from the scanned text. Slower (#118 already finds scanning slow) for the same model. Until answered, the plan assumes (A). |
| Which model? | Auto-resolved from the work order ("a local model") and CLAUDE.md ("No network calls in the scanning pipeline unless a build-flagged model tier is chosen"): the on-device Foundation Models model `LabelScanner` already uses; no new model or network. |
| Is the brand removed from the name? | Assumption: no longer always. Today's guide says "without the brand". Under (A), the name may start with the product line even when it's also the brand (Doritos), but it never repeats a manufacturer printed separately (not "Frito-Lay Doritos Nacho Cheese"). The brand field is unchanged. |
| Is the name still in the app's language? | Auto-resolved from plan 37 (archived): yes; the instructions keep naming the app's language, and greedy sampling keeps it repeatable. |
| Is anything saved automatically? | Auto-resolved from CLAUDE.md ("Never auto-save AI output"): no. The name only pre-fills the food form, where the user can change it. |
| Do saved foods change? | Assumption: no. Foods already saved keep their names; only new scans change. |
| How is it measured? | Auto-resolved from `Packages/LabelScanning/Tests/` and plan 37: each fixture's `expected.json` gets the everyday name, and the evaluation (`LABEL_SCANNING_EVALUATION=1`, an Apple Intelligence Mac only; not a VM or CI) reports name matches before and after, with the repeat runs plan 37 added. A Doritos-style fixture is added if photos are available; otherwise the plan says it's unmeasured on that case. |
| Does duplicate matching change? | Auto-resolved from `DuplicateMatcher` (HealthCore): no code change. A new scan's name can now include the brand, so its matcher tests gain a case where one name contains the brand and the other doesn't, to check a duplicate is still suggested. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format change. |
| Does this overlap #175? (refinement) | Auto-resolved: #175 tracks scan accuracy (brand, Calories, missing nutrients) and also edits the model's instructions. This plan changes only the `name` guide and fixture names; whichever lands second rebases and re-runs the evaluation. |

## Executive Summary

A label scan names a food by what's printed as the product name, without the brand, so a bag of Doritos becomes "Nacho Cheese". People look for "Doritos". This plan changes the on-device model's instructions so the suggested name is the one a shopper would use (product line first, then variety), while the brand field stays as printed. It's still one on-device call with no network, and the name only pre-fills the form the user reviews.

The change is small (a field guide and its tests), but it can only be measured on an Apple Intelligence Mac with the label fixtures, so the plan updates their expected names and reports the evaluation before and after.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The name guide says "Product name from the front, without the brand". | It asks for the name a shopper would use, product line first, then variety. | #119. |
| Fixtures expect printed names. | Fixtures expect everyday names. | Measure the change. |

### Background

- `GeneratedLabel` (`Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift`) holds the `@Guide` descriptions.
- Plan 37 (archived) made scans repeatable and in the app's language; #175 tracks accuracy; #118 tracks scan speed.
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

Rewrite the `name` and `brand` `@Guide` descriptions (and any matching sentence in the instructions) per the clarifications, with one or two short examples. No new fields, no second call.

### Fixtures and Evaluation (LabelScanning Tests)

**Objective**: measure it.

Update `expected.json` names in the fixtures (only where the everyday name differs), add a Doritos-style fixture if photos are available, and record the evaluation report before and after in the PR.

### Duplicate Matching Check (HealthCore)

**Objective**: no lost duplicate suggestions.

Add `DuplicateMatcher` tests for "Doritos Nacho Cheese" (brand Doritos) against an existing "Nacho Cheese" (brand Doritos), and the reverse.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The model over-corrects**: it may prefix generic foods with brands ("Kirkland Almonds") or invent names.
    - **Mitigation**: the guide says to use only words printed on the package; the evaluation checks every fixture, not just snack foods.
- **No way to measure off an Apple Intelligence Mac**: CI and VMs can't run the model.
    - **Mitigation**: the PR states the evaluation result from a real Mac, or says it's unmeasured.
</details>

<details>
<summary>Implementation Risks</summary>

- **The Open row changes the approach**: (B) is a display change, (C) a second call.
    - **Mitigation**: don't execute until answered.
</details>

## Success Criteria

### Primary Success Criteria

1. Scanning a product whose printed name is only a variety (the Doritos example) suggests the everyday name ("Doritos Nacho Cheese"), with the brand unchanged.
2. Other fixtures' names don't get worse in the evaluation (match count before ≤ after), and repeat scans stay consistent.
3. `swift test` passes in `Packages/HealthCore` (matcher cases) and the stubbed `LabelScanning` tests pass in CI.
4. The PR includes the evaluation report before and after, from an Apple Intelligence Mac, or says it's unmeasured.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new `DuplicateMatcher` cases.
2. Run `swift test --package-path Packages/LabelScanning` (CI or `scripts/mac-vm/run.sh packages`) and confirm the stubbed tests pass.
3. On an Apple Intelligence Mac, run `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation` on `main` and on the branch, and attach both reports.
4. Scan the Doritos example (or the new fixture) in the app on that Mac, and screenshot the pre-filled food form.

## Documentation

- README.md, label scanning section: one sentence that the suggested name is the one a shopper would use (product line, then variety), and can be edited before saving.
- CLAUDE.md: no change.

## Resource Requirements

### Development Skills

Foundation Models guided generation (`@Generable`, `@Guide`), prompt writing, the project's label scanning evaluation.

### Technical Infrastructure

An Apple Intelligence Mac for the evaluation; CI for the stubbed tests; Swift on Linux for HealthCore. No new dependencies.

## Notes

### Ordering With Other Plans

- #175 (scan accuracy) edits the same instructions; no required order.

### Out of Scope

Renaming saved foods, names of foods created from barcodes (Open Food Facts or FDC data), and scan speed (#118).

## Change Log

- 2026-12-06: Created in autonomous mode from #119. One Open row (how the name is improved).
- 2026-12-06: Refined (autonomous baseline review). Added the "only printed words" guard, the duplicate-matcher check, the evaluation-only-on-real-Mac limit, and the overlap with #175.
