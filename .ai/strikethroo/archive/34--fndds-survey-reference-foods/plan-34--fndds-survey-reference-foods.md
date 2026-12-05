---
id: 34
summary: "Add USDA FNDDS (FoodData Central Survey Foods, 5,431 foods as eaten, with household portions) to the reference foods catalogue as a new pinned CC0 dataset"
created: 2026-12-04
---

# Plan: FNDDS Survey Reference Foods

## Original Work Order

> Let's do three plans; Canadian, full generic, and FNDDS. If FDC works for us users that should be a fourth plan. I want to share my app with us isers.

This is the FNDDS plan. The others are plan 32 (Canadian barcode fast path), plan 33 (full generic sources) and plan 35 (US FDC Branded). In the research before this, FNDDS was raised as the source of mixed dishes "as eaten" ("chicken stir-fry"), which have no label to scan.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which FNDDS rows ship? | Auto-resolved from the user's choice in plan 33 ("drop every rule"): every Survey Food the mapper can express, which is 5,431 of 5,432 in the 2024-10-31 release (one, "Milk, human", has no nutrients). |
| Is backwards compatibility needed? | User (asked once for all four plans): **no BC needed**. The change is additive: a new dataset and new IDs, with no schema or backup change. |
| Which release? | Auto-resolved: the newest on the FoodData Central downloads page, `FoodData_Central_survey_food_json_2024-10-31.zip` (FNDDS 2021–2023), pinned by SHA-256 like the other files. |
| How is it tagged and ranked? | Auto-resolved: a new `ReferenceDataset` case under the existing `.fdc` source, tagged "USDA Survey" in search and "USDA FoodData Central, Survey (FNDDS)" in the Source row. Region ranking is unchanged, because it ranks by source and FNDDS is part of FDC (the US's own). |

## Executive Summary

FNDDS (the Food and Nutrient Database for Dietary Studies) is the part of USDA FoodData Central that describes food as Americans eat it. It has prepared and mixed dishes, sandwiches, restaurant-style meals and drinks, with household portions such as "1 cup" or "1 sandwich" in grams. It fills the gap the barcode and label paths can't: food with no package. It's CC0, like the FDC data the app already ships.

This plan adds it as a new pinned dataset in the reference foods generator, with a mapper for its JSON, IDs like `fndds:<foodCode>`, its portions as serving sizes, and nutrients per 100 g as published. Measured: 5,431 foods with energy. Every food has at least one portion with a gram weight. At today's 454 bytes per food, that adds about 2.5 MB to `ReferenceFoods.json` (estimated).

The credit joins the existing FoodData Central entry in Food Data Sources and the README. Values are never merged with SR Legacy or Foundation rows, even where they overlap.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No prepared or mixed dishes as eaten | 5,431 FNDDS foods with household portions | Fast logging of food with no label |
| FDC datasets: Foundation, SR Legacy | Plus Survey (FNDDS) | Same licence (CC0), same publisher |
| Search tags: Canada, USDA Foundation, USDA SR Legacy, UK | Plus "USDA Survey" | The user can see where a row came from |

### Background

- Structure (checked on the downloaded file): `SurveyFoods[]` with `foodCode`, `description`, `wweiaFoodCategory`, `foodPortions[]` (`portionDescription`, `gramWeight`, some "Quantity not specified" with 0 g), and `foodNutrients[]` using FDC nutrient IDs (1008 is kcal), per 100 g.
- The top categories are meat mixed dishes (233), pasta mixed dishes (174), chicken pieces (160), eggs and omelets (147) and other vegetables (147).
- The existing FDC mapper already reads FDC JSON nutrients and portions. FNDDS reuses its nutrient mapping and portion filtering (`isDroppedPortion`, which moves with plan 33).
- Plan 33 changes the same generator files. Implement this plan after it.

## Architectural Approach

```mermaid
flowchart LR
    Pin[PinnedSources.fdcSurvey] --> Map[FNDDS mapper: nutrients, portions]
    Map --> W[CatalogueWriter] --> J[ReferenceFoods.json]
    J --> UI[Search tag 'USDA Survey', Source row]
    Pin --> Credit[FDC credit lists Survey]
```

### Pin and credit

**Objective**: A reproducible, credited new dataset.

Add `PinnedSources.fdcSurvey` (URL, release, SHA-256) and list it in the FDC `ReferenceSourceInfo` files, version and attribution ("Foundation Foods, SR Legacy and Survey (FNDDS)"). Add `ReferenceDataset.fdcSurvey`, with its search tag and Source-row name.

### Mapper

**Objective**: FNDDS rows in app values, exactly as published.

Map `foodCode` to the ID `fndds:<foodCode>`, `description` to the name, the WWEIA category to the group, nutrients per 100 g through the existing FDC nutrient mapping, and portions with a gram weight above 0 to serving sizes (dropping the "Quantity not specified" and meaningless ones). Skip a row only when it can't be expressed (no energy), and report it. Test it with fixture rows (a mixed dish, a drink, the nutrient-less row).

### Regenerate and check search

**Objective**: A reproducible catalogue where dishes are findable.

Regenerate, extend `BundledCatalogueTests` with the FNDDS count, and add ranking tests for dish queries ("chicken stir fry", "cheeseburger", "latte") alongside plan 33's staple queries.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical risks</summary>

- **Near-duplicate rows across FDC datasets** ("Milk, whole" in SR Legacy and FNDDS).
    - **Mitigation**: both ship, tagged, never merged. Ranking tests make sure results stay readable.
- **Catalogue size and load time** grow by about 2.5 MB (estimated).
    - **Mitigation**: plan 33's load and search budget test covers it.

</details>

<details>
<summary>Data risks</summary>

- **FNDDS is US food as eaten**, and recipes differ by country.
    - **Mitigation**: the "USDA Survey" tag and the US ranking make the origin visible. That's acceptable for the user's aim of sharing the app with US users.

</details>

## Success Criteria

### Primary Success Criteria

1. The generator adds 5,431 FNDDS foods from the pinned file, and a re-run is byte-identical.
2. Searching "chicken stir fry" shows an FNDDS row tagged "USDA Survey", and its portions ("1 cup") log in grams.
3. Food Data Sources and the README credit FNDDS under the FDC entry.
4. XCUITest screenshots on the iOS Simulator and macOS of a dish search with the USDA Survey tag, and of a copied FNDDS food's Source row, are embedded in the PR per `POST_EXECUTION.md` and meet the Demo Readiness checklist.

## Self Validation

1. `cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator`. Confirm the FNDDS count in the output, re-run it, and confirm `git diff --exit-code` is clean.
2. `swift test` in HealthCore.
3. With a script, compare three FNDDS rows in `ReferenceFoods.json` (values and portions) against `surveyDownload.json`.
4. Run the reference search UI test on a Mac VM with `-only-testing:` (exit status 75 means push and rely on CI) and attach the screenshots.

## Documentation

- README "Reference foods" (count, size, the USDA Survey tag) and "Data sources and licences" (FNDDS release and citation).
- CLAUDE.md: no rule changes needed.

## Resource Requirements

### Development Skills

Swift, the reference foods generator, and FDC's JSON formats.

### Technical Infrastructure

The pinned FNDDS download (3.8 MB zip). No new dependency.

## Integration Strategy

Implement after plan 33, which edits the same generator files. Independent of plans 32 and 35.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: FNDDS dataset, pin, credit and mapper] --> 002[Task 2: Regenerate and check dish searches]
    002 --> 003[Task 3: UI test screenshots]
    002 --> 004[Task 4: Update the README]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Source
**Parallel Tasks:**
- ✔️ Task 1: Add the FNDDS dataset, pin, credit and mapper

### ✅ Phase 2: Catalogue
**Parallel Tasks:**
- ✔️ Task 2: Regenerate the catalogue and check dish searches (depends on: 1)

### ✅ Phase 3: UI test and docs
**Parallel Tasks:**
- ✔️ Task 3: Screenshot a dish search and an FNDDS Source row (depends on: 2)
- ✔️ Task 4: Update the README (depends on: 2)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results

- `ReferenceDataset.fdcSurvey` (tag "USDA Survey", Source row "USDA FoodData Central, Survey (FNDDS) · food code N") sits under the `.fdc` source. Its IDs are `fndds:<foodCode>`, because food codes stay the same across FNDDS releases and FDC IDs don't. `ReferenceFood.source(ofID:)` resolves the prefix through `ReferenceDataset.idPrefix`.
- `PinnedSources.fdcSurvey` pins `FoodData_Central_survey_food_json_2024-10-31.zip` (SHA-256 `dfb06ae7…77f3eb`). The FDC credit lists it in its version, attribution and files.
- `FNDDSMapper` reuses the FDC nutrient mapping. It names portions by `portionDescription` in FNDDS's `sequenceNumber` order, drops "Quantity not specified" and zero-gram portions, and keeps the WWEIA category as the group.
- `ReferenceFoods.json`:

  | | Foods | Bytes | Gzipped |
  | --- | --- | --- | --- |
  | Before | 17,012 | 7,577,253 | 1,121,385 |
  | After | 22,443 | 10,199,690 | 1,415,410 |

  - FNDDS adds 5,431 of its 5,432 rows; "Milk, human" has no nutrients.
  - Every FNDDS food keeps at least one portion.
  - All 17,012 earlier foods are byte-identical.
  - A re-run gives the same SHA-256 (`c41eec54…`).
  - Three FNDDS rows were compared by a script against `surveyDownload.json`, and their values and portions match.
- Search changes in `ReferenceCatalogue`:
  - Within a match quality and a source, FNDDS rows come after USDA's other datasets. Without that, FNDDS's many "Rice, brown, cooked, …" rows pushed USDA's white rice and plain apple out of the 50 results.
  - FNDDS category words are matched at a new lowest quality, 4. No FNDDS name says "stir fry"; its category "Stir-fry and soy-based sauce mixtures" does.
- Timings:

  | Build | Load, before → after | Slowest search ("p"), before → after |
  | --- | --- | --- |
  | Mac VM release | 0.74 s → 0.93–1.0 s | 5 ms → 7 ms |
  | Linux debug | (plan 33: 2.9–3.5 s) → 4.1–4.3 s | → 0.13–0.16 s |

  Both stay within the 15 s and 0.75 s budgets.
- Tests:
  - Mapper fixture test: a mixed dish, a drink, and "Milk, human".
  - Unit tests for the two search rules.
  - `BundledCatalogueTests` checks the FNDDS count and spot rows, and dish searches in the US and Canada ("chicken stir fry", "cheeseburger", "latte").
  - The UI test searches "chicken stir fry" and copies an FNDDS stir-fry, checking its Source row (screenshots Reference 13–15).
- README credits FNDDS and describes the tag and the search rules.

### Noteworthy Events

- Tasks were executed inline by the orchestrator, not by sub-agents, because each phase changed the same few files in sequence.
- Ranking: with the "after its source" rule, plan 33's staple queries are unchanged in Canada, the US and the UK.
  - Top 10s are identical for apple, milk, flour, chicken, rice, egg, bread and salad.
  - "sugar" keeps plan 33's top 3 (`fdc:170674`, `fdc:168833`, `fdc:169655`). FNDDS's sugars ("Sugar, white, granulated or lump") follow at 7 to 11.
  - "cheeseburger" and "burrito" now lead with FNDDS rows.
  - "latte" went from 3 results to 27.
  - "chicken stir fry" went from 1 result (CNF's) to 18.
  - In the US, "coffee" leads with FNDDS, because SR Legacy names coffee "Beverages, coffee".
  - The cost: FNDDS's plain staples ("Apple, raw", "Milk, whole") rarely make a generic query's 50 results, because USDA's other rows fill USDA's share.
- Code review gate JSON line, verbatim:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command can write files in this workspace, and the command was stopped before it ran.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:4215be83-1099-4caf-bf02-b828ac5eb099\\n' > strikethroo-readiness.txt\n```\n\n`printf` writes exactly that string plus one trailing newline (`\\n`), with no other bytes, so the file content would match what you specified.\n\nTo go ahead, approve the write when Claude Code asks and I'll run it again, or run it yourself. If you want Bash to write files here without asking each time, the `update-config` skill can add a permission rule for that. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command can write files in this workspace, and the command was stopped before it ran. This is the command I tried: ```bash printf 'strikethroo-readiness:4215be83-1099-4caf-bf02-b828ac5eb099\\n' > strikethroo-readiness.txt ``` `printf` writes exactly that string plus one trailing newline (`\\n`), with no other bytes, so the file content would match what you specified. To go ahead, approve the write when Claude Code asks and I'll run it again, or run it yourself. If you want Bash to write files here without asking each time, the `update-config` skill can add a permission rule for that. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- An independent reviewer sub-agent reviewed `git diff origin/main...HEAD`. It found no correctness bugs and no CLAUDE.md violations, re-implemented the search in Python against the committed catalogue, and confirmed the UI test's expected rows.
  - Not acted on: drop the "Guideline amount …" portions (in 192 foods). They're the only household amounts for 18 foods, such as 30 g of avocado on a regular sandwich, and they state a typical amount. They're kept, and this is listed as a decision for the user.
  - Noted only: category matching also matches filler words such as "and". It only adds quality-4 rows after every name match.
- Merged origin/main (#134, the build warnings gate) before the first push. The Mac VM `packages` preset (warnings as errors) passed. The macOS and iOS `ReferenceFoodsTests` passed on the Mac VMs with no compiler warnings.

### Necessary follow-ups

- If US users want FNDDS's plain staples ahead of SR Legacy's in the US, give the region a dataset preference. That's a product decision.
- Plan 35 (FDC Branded) also edits the FDC credit in `PinnedSources.swift`. Whichever lands second merges it.
