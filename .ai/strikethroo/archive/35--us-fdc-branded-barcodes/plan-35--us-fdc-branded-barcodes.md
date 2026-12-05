---
id: 35
summary: "Bundle USDA FDC Branded Foods (443k UPCs, one row per UPC) as a second barcode file for US users, looked up alongside the Canadian file with the device region's file first"
created: 2026-12-04
---

# Plan: US FDC Branded Barcodes

## Original Work Order

> Let's do three plans; Canadian, full generic, and FNDDS. If FDC works for us users that should be a fourth plan. I want to share my app with us isers.

This is the fourth plan, for US users. It builds on plan 32 (Canadian barcode fast path). Plans 33 and 34 change the reference foods catalogue.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Does FDC Branded "work" for US users? | Measured on the 2026-10-29 release against the 2026-12-04 Open Food Facts dump: 46% of the top 25k US products (by Open Food Facts unique scans) are in FDC Branded, about 42–43% of their scans. That's partial but useful. Misses fall back to plan 32's background scan. |
| Which rows ship? | User: **all FDC Branded**: one row per UPC (the latest `available_date`), 443,369 products. Measured at 149 MB of JSON, 29 MB zlib, 20 MB xz. Not ranked by Open Food Facts scans, which avoids an ODbL question, and not combined with a US Open Food Facts file. |
| How are barcodes looked up with two files? | User: **both files, region first**. Every user's barcodes are looked up in both. The device region's file is tried first, and if both match, the region's file wins. Values are never merged. Both files ship in every build. A region other than CA or US uses the Canadian file first (the app's home market). |
| Is backwards compatibility needed? | User (asked once for all four plans): **no BC needed**. This plan adds a file and a lookup order, and no schema change beyond plan 32's `Food.barcode`. |

## Executive Summary

The user wants to share the app with US users. Plan 32's Canadian Open Food Facts file barely covers US shelves, and FDC Branded barely covers Canadian ones (0.9–1.8%). FDC Branded is USDA's database of manufacturer-supplied US labels, CC0 like the FDC data the app already ships, with a UPC on every row. It matches about 46% of popular US products, so the fast path works about half the time, and the background scan covers the rest.

This plan bundles all of FDC Branded's 443k UPCs, one row (the latest) per UPC, as a second barcode file in plan 32's format family. At about 20–29 MB compressed, it can't be decoded whole like the reference foods. The file is built for lookup by code: decoded on demand, without loading the rest. Barcode lookups try the device region's file first and fall back to the other.

The credit extends the FoodData Central entry ("Branded Foods"). Plan 32's `BarcodeFoodStore` and review flow are reused unchanged.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| (After plan 32) one barcode file, Canadian Open Food Facts top 25k | Plus FDC Branded, 443k US UPCs | US users (the user's goal) |
| Lookup in one file | Both files, the device region's first, no merging | Each region gets its best source |
| FDC credit: Foundation, SR Legacy (plus Survey after plan 34) | Plus Branded Foods | Attribution |

### Background

- Measurements (`~/data/healthtracker-food-dumps/analysis-scripts/fdc_branded.py`, `fdc_size.py`): `branded_food.csv` has 2,010,212 rows and 443,369 distinct GTINs (after stripping leading zeros). Market country is United States for 99.9%. Matching against Open Food Facts US popularity: 47.9% of the top 1k, 46.3% of the top 10k and 45.8% of the top 25k.
- FDC Branded nutrients are per 100 g or 100 ml, with `serving_size`, `serving_size_unit` and `household_serving_fulltext`.
- Pinned download: `FoodData_Central_branded_food_csv_2026-10-29.zip` (452 MB zip, 1.5 GB `food_nutrient.csv`). The generator streams it.

## Architectural Approach

```mermaid
flowchart TD
    Pin[PinnedSources.fdcBranded] --> Gen[Generator: latest row per GTIN, app nutrients]
    Gen --> File[Barcode file: FDC Branded, indexed by GTIN]
    Scan[Barcode] --> Own{User's Food with barcode?}
    Own -- no --> Order[Region order: US -> FDC then CA OFF; else CA OFF then FDC]
    Order --> File
    Order --> CA[CA OFF file, plan 32]
```

### Generate the FDC Branded barcode file

**Objective**: A reproducible, lookup-friendly US barcode file.

Add `PinnedSources.fdcBranded`. The generator keeps one row per normalised GTIN (the latest `available_date`, then the highest `fdc_id`), maps the name (`description`), brand (`brand_name`, else `brand_owner`), serving size and household serving, and the app's nutrients per 100 g or 100 ml through the existing FDC nutrient mapping, with values as published. The output uses plan 32's barcode format, sharded or indexed so one lookup decodes a small part. The exact layout is chosen in task generation, under these constraints: HealthCore-only, works on Linux, reproducible byte for byte, and no new dependency without a licence check. Whether the large output is committed to the repo or stored with Git LFS is decided then too, keeping in mind that the repo is public and CI clones it.

### Region-ordered lookup

**Objective**: Each user gets their region's best source.

HealthCore's barcode lookup takes the region (as `ReferenceSource.ranking(forRegion:)` does) and the available files, and returns the first match in order: US uses FDC Branded then Canadian Open Food Facts, and everyone else uses Canadian Open Food Facts then FDC Branded. The user's own Food with that barcode is still checked first (plan 32). Tests cover the order, a code in both files, and a code in neither.

### Credit and source display

**Objective**: Attribution and visible origin.

The FDC `ReferenceSourceInfo` adds Branded Foods to its files, version and attribution. A Food created from FDC Branded shows its source in the read-only Source row, like reference foods.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Size risks</summary>

- **App size grows by about 20–29 MB**, and repo size by more.
    - **Mitigation**: a compressed, sharded format, and a measured size budget in the PR. If it's too large, a later plan can trim by recency (`available_date`) instead of popularity.

</details>

<details>
<summary>Data and licence risks</summary>

- **Stale or discontinued products**: FDC keeps old rows.
    - **Mitigation**: the latest row per GTIN. The background scan corrects mistakes.
- **Terms**: FDC is CC0 overall, but Branded Foods comes from industry partners.
    - **Mitigation**: confirm on FDC's site that Branded Foods carries no extra terms before pinning, and record it in the README.

</details>

<details>
<summary>Technical risks</summary>

- **Generator memory and time** with a 1.5 GB CSV.
    - **Mitigation**: stream it and filter to the app's nutrient IDs. It runs off CI, as the reference foods generator does.

</details>

## Success Criteria

### Primary Success Criteria

1. The generator reproduces the FDC Branded barcode file byte for byte from its pin, with 443,369 GTINs (or the generator's reported count, minus rows it can't express).
2. On a US-region device, a barcode in both files resolves to FDC Branded, and on a Canadian device to Open Food Facts. A code in one file resolves to it on either.
3. Food Data Sources and the README credit FDC Branded Foods.
4. XCUITest screenshots on the iOS Simulator and macOS of a US barcode hit (a realistic US product) and its Food's Source row, plus a short video of the US hit flow, are embedded in the PR per `POST_EXECUTION.md` and meet the Demo Readiness checklist.

## Self Validation

1. `cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator` (the barcode mode) with the cached zip. Confirm the GTIN count, re-run it, and confirm `git diff --exit-code` is clean. Record the output size in the PR.
2. `swift test` in HealthCore, including the lookup-order tests.
3. With a script, compare five random GTINs between the generated file and `branded_food.csv` and `food_nutrient.csv`.
4. Run the barcode UI tests with a US region launch argument on a Mac VM with `-only-testing:` (exit status 75 means push and rely on CI) and attach the screenshots and video.

## Documentation

- README: the barcode section (US coverage, lookup order) and "Data sources and licences" (Branded Foods).
- CLAUDE.md: the lookup order rule lives in HealthCore's barcode lookup, and the generated FDC Branded file is never edited by hand.

## Resource Requirements

### Development Skills

Swift, streaming CSV processing, compact indexed file formats, and the reference foods generator.

### Technical Infrastructure

The pinned FDC Branded zip. Possibly Git LFS (to be decided).

## Integration Strategy

Requires plan 32: `Food.barcode`, `BarcodeFoodStore`, the barcode format and the review flow. Independent of plans 33 and 34, except for small edits to the FDC credit (merge whichever lands second).

## Task Dependencies

```mermaid
graph TD
    001[Task 1: Compressed format and region order] --> 002[Task 2: FDC Branded generator]
    002 --> 003[Task 3: Generate the US file]
    003 --> 004[Task 4: US hit in the app, UI evidence]
    003 --> 005[Task 5: README and CLAUDE.md]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore format
**Parallel Tasks:**
- ✔️ Task 1: Compressed barcode format and region-ordered lookup

### ✅ Phase 2: Generator
**Parallel Tasks:**
- ✔️ Task 2: FDC Branded mapper and generator mode (depends on: 1)

### ✅ Phase 3: Generated file
**Parallel Tasks:**
- ✔️ Task 3: Generate and check the bundled US barcode file (depends on: 2)

### ✅ Phase 4: App and docs
**Parallel Tasks:**
- ✔️ Task 4: US barcode hit in the app, with UI test evidence (depends on: 3)
- ✔️ Task 5: README and CLAUDE.md (depends on: 3)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- Barcode file format 2: products in raw-DEFLATE blocks of 256 behind a sorted index, read with a pure-Swift DEFLATE (`Deflate.swift`, no dependency). The Canadian JSON Lines file is unchanged and still reads.
- Region-ordered lookup in `BarcodeCatalogue.searchOrder`: the device region's own file first, then the rest; regions without a file search Canada first. `origin(of:named:)` credits a saved food to the file whose product name matches.
- `ReferenceFoodsGenerator --barcodes --region US` builds `Barcodes-US.bin` from the pinned FDC Branded Foods CSV zip (October 2026) through `FDCBrandedMapper` and a streaming CSV reader. Output: 423,079 products in 1,653 blocks, 21,632,255 bytes. Three runs were byte-identical, the generator reads the file back, and a Python zlib check read every block and matched 5 random GTINs against the CSVs.
- App: a US scan of Fruity Cheerios shows FDC's name and a Source row, saves, and the food's Source row reads FoodData Central Branded Foods; a Canadian-region run gets Open Food Facts. Food Data Sources credits FDC Branded Foods. A UI-testing-only `-barcode-region` argument pins the region.
- README and CLAUDE.md document both files, the lookup order, the licence and regeneration.

### Noteworthy Events
- The CSVs unzip to 3 GB; unzipping to /tmp (tmpfs) filled it. The generator streams them out of the zip with `unzip -p` instead.
- 423,079 GTINs, not the plan's 443,369: rows with invalid check digits, in-store codes or no energy are left out.
- The credit is a separate barcode-file credit read from the file's header rather than an extension of the FDC reference credit, which would have misstated the reference catalogue.
- Review gate result (verbatim):

```json
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command creates a file in this workspace, and the command was stopped before it ran.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:57242bcb-ee53-484b-906b-cff5c1aac744\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that string followed by a single newline. If you approve shell writes in this directory, I'll run it again and check the bytes. You can also run it yourself in the workspace. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code requires approval before a shell command creates a file in this workspace, and the command was stopped before it ran. This is the command I tried: ```bash printf 'strikethroo-readiness:57242bcb-ee53-484b-906b-cff5c1aac744\\n' > strikethroo-readiness.txt ``` It writes exactly that string followed by a single newline. If you approve shell writes in this directory, I'll run it again and check the bytes. You can also run it yourself in the workspace. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- The gate skipped, so an independent reviewer subagent reviewed the cumulative diff. Acted on:
  - The saved food's Source row was recomputed from the device's current region, so it could name the wrong source. It now uses `BarcodeCatalogue.origin(of:named:)`, matching the food's name.
  - Barcodes with more than 14 digits including extra leading zeros were refused. Zeros are now stripped before the length check (test added; regenerated output unchanged).
  - A misleading comment on `unzipped(_:from:)`.
  - A missing `waitUntilSettled` before the macOS credit screenshot.
- Not acted on:
  - Checking a format-2 file's product count at load: it would mean inflating every block at launch; the generator's read-back covers it.
  - More hash bits in the encoder: affects only the compression ratio, and would change the committed file.
  - `Int32` positions in the encoder: blocks are about 85 KB.

### Necessary follow-ups
- The user to confirm the FDC Branded Foods licence reading (CC0; USDA asks to be cited as the source).
- Regenerate when FDC publishes a new Branded Foods release (change the pin, then `--region US`).
- The app grows by about 21.6 MB; revisit if size becomes a concern.
