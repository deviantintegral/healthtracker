---
id: 33
summary: "Ship every row of the Canadian Nutrient File, USDA SR Legacy and Foundation Foods, and CoFID in the reference foods catalogue by dropping the row subset rules"
created: 2026-12-04
---

# Plan: Full Generic Reference Sources

## Original Work Order

> I also wonder if we import the full databases we already did and not just raw ingredients
>
> […]
>
> Let's do three plans; Canadian, full generic, and FNDDS. If FDC works for us users that should be a fourth plan. I want to share my app with us isers.

This is the "full generic" plan. The others are plan 32 (Canadian barcode fast path), plan 34 (FNDDS) and plan 35 (US FDC Branded).

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which of today's subset rules stay? | User: **drop every rule**. Every row of all four sources ships: mixed dishes, fast and restaurant foods, snacks, cereals, baked goods, soups and sauces, baby foods, alcoholic drinks, CNF's manufacturer-supplied (branded) rows, USDA rows with brand names, the deny-listed brands, and CoFID rows "weighed with" inedible parts. |
| Is backwards compatibility needed? | User: **no BC needed**. Reference IDs come from the sources' own IDs (`cnf:1696`), so existing copies keep matching anyway. No schema or backup change. |
| Do the portion rules count as "rules"? | Auto-resolved: no. `SubsetRules.isDroppedPortion` drops meaningless portion names ("100 g", RACC and NLEA reference amounts) within a row. It decides servings, not which rows ship, so it stays. It moves out of `SubsetRules` to sit with the mappers' portion handling. |
| Do CoFID "weighed with" rows need special handling? | Auto-resolved: no value changes (values are never modified). Their names already say "weighed with bones" or "weighed as whole fruit", which tells the user what the 100 g covers. |

## Executive Summary

The reference foods catalogue ships 10,530 of the 17,097 rows in its four sources: raw staples only. The rest were left out by `SubsetRules` to keep search focused. Users also eat mixed dishes, cereals, baked goods and drinks that have no label to scan. This plan removes the row rules so the whole of each source ships.

Measured on today's pins, that's 17,097 rows (CNF 5,993, SR Legacy 7,793, Foundation 424, CoFID 2,887). At the current 454 bytes per food, that's about 7.8 MB, up from 4.8 MB. Values stay exactly as published, nothing is merged across sources, and the generator stays reproducible byte for byte.

The work is: delete the row rules and their tests, keep the portion rule, regenerate, update the bundled catalogue tests, check search speed and ranking with the larger catalogue, and update the README and CLAUDE.md.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| 10,530 staple rows, 4.8 MB | 17,097 rows, about 7.8 MB (estimated) | Cover foods that have no label to scan |
| `SubsetRules.swift`: group allow-lists, sweets, alcohol, brand and deny-list rules | No row rules, and portion rules kept with the mappers | User: drop every rule |
| README lists what's left out | README says the whole of each source ships | Accuracy |
| CLAUDE.md: generated "from the pins … and the rules in `SubsetRules.swift`" | Generated from the pins and the mappers | The rules file is gone |

### Background

- Row counts were measured on the pinned files (`~/data/healthtracker-food-dumps/`, `analysis-scripts/full_counts.py`). The size is extrapolated from today's bytes per food, not generated.
- `BundledCatalogueTests` asserts the subset rules against the shipped file. Those assertions go, and the per-source counts become the new checks.
- `ReferenceCatalogue.search` returns up to 50 matches and shares places between sources. Branded and dish rows will compete with staples ("apple" now also matches apple pies and juices).
- CNF values must never be modified (Health Canada's terms). This plan only changes which rows ship.

## Architectural Approach

```mermaid
flowchart LR
    P[PinnedSources: unchanged pins] --> M[Mappers: no row rules, portion rule kept]
    M --> W[CatalogueWriter] --> J[ReferenceFoods.json: all rows]
    J --> T[BundledCatalogueTests: counts per source]
    J --> S[ReferenceCatalogue.search: ranking check]
```

### Remove the row rules

**Objective**: Every source row with usable nutrient data ships.

Remove `includesFDC`, `includesCNF`, `includesCoFID` and their helpers (category and group allow-lists, sweets, alcohol, FDC brand detection, the deny-list, CNF manufacturer sources, CoFID excluded names) and their tests. Keep the existing technical guards: a row the mapper can't express in app values (no energy, no usable basis) is still skipped, and that's reported in the generator's output. Move `isDroppedPortion` next to the mappers' portion code, keeping its tests. Delete `SubsetRules.swift` once it's empty.

### Regenerate and test

**Objective**: A reproducible, larger catalogue with honest checks.

Regenerate `ReferenceFoods.json` from the unchanged pins. `BundledCatalogueTests` checks the per-source counts against the generator's report, checks that every food has energy, and keeps the existing format checks. A HealthCore test measures loading and a typical search over the full catalogue, with a budget (the current behaviour as the baseline), so a slowdown shows up in CI.

### Search ranking

**Objective**: Staples still come first for plain queries.

Check the ranking on a fixed list of queries ("apple", "milk", "flour", "chicken", "rice", "sugar"). Where branded or dish rows push the raw food out, adjust only the existing ranking rules in `ReferenceCatalogue` (match quality, then region), not the data. The query list and expected top results become tests.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical risks</summary>

- **Load time and memory**: the catalogue is decoded as a whole.
    - **Mitigation**: the timing test above. If it's over budget, the catalogue loads lazily off the main thread (decided in task generation).
- **Search noise**: brand and dish rows crowd out staples.
    - **Mitigation**: the ranking tests above.

</details>

<details>
<summary>Data risks</summary>

- **Branded rows are old manufacturer data** (CNF sources 6 and 26, USDA's capitalised brands).
    - **Mitigation**: they ship as published, tagged with their source like every row. The README says so.

</details>

## Success Criteria

### Primary Success Criteria

1. The generator ships 17,097 rows, minus only rows it can't express (listed in its output), and `git diff --exit-code` passes on a re-run.
2. `SubsetRules.swift` and the row rules are gone, and the portion rule and its tests remain.
3. The ranking tests pass, and the catalogue load and search test stays within budget.
4. An XCUITest captures screenshots on both the iOS Simulator and macOS of a Reference Foods search showing a previously excluded food (for example "pizza", with realistic results), embedded in the PR per `POST_EXECUTION.md` and meeting the Demo Readiness checklist.

## Self Validation

1. `cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator && git diff --stat`. Confirm the new per-source counts in the output, run it again, and confirm `git diff --exit-code` is clean.
2. `swift test` in HealthCore.
3. With a short script, confirm that five previously excluded rows (a CNF manufacturer row, a USDA fast food, a CoFID "weighed with" row, a beer, a breakfast cereal) are present with unchanged values from the source files.
4. Run the reference foods search UI test on a Mac VM (`scripts/mac-vm/run.sh` with `-only-testing:`; exit status 75 means push and rely on CI) and attach the screenshots to the PR.

## Documentation

- README "Reference foods": the count, size, and what's included (everything), and remove the "Left out" list. In "Data sources and licences", "Regenerating" no longer mentions subset rules.
- CLAUDE.md: the `ReferenceFoods.json` line no longer names `SubsetRules.swift`.

## Resource Requirements

### Development Skills

Swift, the reference foods generator and mappers, and Swift Testing.

### Technical Infrastructure

The existing pinned downloads. No new dependency.

## Integration Strategy

Plan 34 (FNDDS) adds a source to the same generator and should be implemented after this plan to avoid conflicting edits. Plan 32 doesn't touch this catalogue.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: Remove the row rules] --> 002[Task 2: Regenerate and test the catalogue]
    002 --> 003[Task 3: Keep staples first in search]
    002 --> 004[Task 4: UI test screenshots]
    002 --> 005[Task 5: Update the docs]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Row rules
**Parallel Tasks:**
- ✔️ Task 1: Remove the row subset rules

### ✅ Phase 2: Catalogue
**Parallel Tasks:**
- ✔️ Task 2: Regenerate the catalogue and update its tests (depends on: 1)

### Phase 3: Search, UI test and docs
**Parallel Tasks:**
- Task 3: Keep staples first in search (depends on: 2)
- Task 4: Screenshot a search for a previously excluded food (depends on: 2)
- Task 5: Update the README and CLAUDE.md (depends on: 2)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 5
