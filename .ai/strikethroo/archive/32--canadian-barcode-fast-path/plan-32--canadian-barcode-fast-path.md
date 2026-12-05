---
id: 32
summary: "Barcode fast path: a bundled top-25k Canadian Open Food Facts file saves a Food from its barcode at once, and label scans move to a synced background review queue that offers corrections afterwards"
created: 2026-12-04
---

# Plan: Canadian Barcode Fast Path

## Original Work Order

> User testing showed that we need a "fast" path. I'm thinking we can do the upc version, and then offer to correct it after. This would let us move scanning to an asynchronous background operation. I'm old wondering if the license and sizes would let us pull in a small database of top products
>
> […]
>
> Let's do three plans; Canadian, full generic, and FNDDS. If FDC works for us users that should be a fourth plan. I want to share my app with us isers.

This is the "Canadian" plan. The other three are plan 33 (full generic sources), plan 34 (FNDDS) and plan 35 (US FDC Branded, which builds on this plan).

## Plan Clarifications

| Question | Answer |
| --- | --- |
| What happens on a barcode hit, and when does the correcting scan run? | User: **save now, scan later**. A hit creates (or reuses) the Food at once from the bundled values. The user also takes the panel photo then, and the label scan runs in the background. When it finishes, any differences are offered as a correction applied through `Food.replaceLabel`, or can be dismissed. Nothing changes without the user's choice. |
| What happens on a barcode miss? | User: **background scan**. The user takes the front and panel photos, and the existing label scan runs in the background. The draft waits for review and saving. No network lookup. |
| Licence: ship ODbL data? | User: **accept, verify in plan**. Ship it as a separate generated ODbL file with attribution, and commit the generated file to the public repo (ODbL §4.7: a DRM-restricted copy, such as an App Store build, needs an unrestricted copy alongside it). The ODbL reading is a risk to re-check before release. It isn't legal advice. |
| How many products, and are data-quality-flagged rows kept? | User: **top 25k by unique scans, drop flagged rows**. Measured on the 2026-12-04 dump: about 7.5 MB of JSON, 1.5 MB zlib, 1.05 MB xz, covering about 91% of Open Food Facts' Canadian unique scans. |
| Where do finished background scans show up for review? | User: **synced review list**. Pending scans, with their photos, are a new SwiftData model mirrored through CloudKit, so any device can review them. That's a schema change, and they go into backups. |
| Is backwards compatibility needed? | User: **no BC needed** beyond what CLAUDE.md requires. The backup must still decode every earlier version (the committed fixtures keep passing), and SwiftData changes stay additive and CloudKit-compatible. |
| Barcode lookups across regions (with plan 35's US file) | User: look up every bundled barcode file for every user, the device region's file first, and the region's file wins when both match. Values are never merged. This plan has only the Canadian file. Plan 35 adds the ordering. |
| Does a Food remember its barcode? | Auto-resolved from the fast path's purpose: yes. `Food` gets an optional `barcode`, so a second scan of the same product finds the user's own Food (and their edits) before the bundled data, and a Food created from a missed barcode is a hit next time. This mirrors `Food.referenceID` and `ReferenceFoodStore.food(for:in:)`, including taking the oldest when sync makes duplicates. |
| Which device runs a background scan? | Auto-resolved: the device that took the photos, which is the one with them in memory and the user waiting. The result syncs. Other devices show the pending scan as "Scanning on another device" and can review it once the result arrives. A scan whose device never finishes it can be rescanned from the list on any device with Apple Intelligence. |

## Executive Summary

Logging a packaged food means two photos and an on-device AI scan, all before the user can save. User testing found this too slow. This plan adds a fast path. The user scans the product's barcode, and when it's one of the 25,000 most-scanned Canadian products in Open Food Facts, the Food is saved straight away. The user still takes the Nutrition Facts photo, but the label scan runs in the background, and if the label disagrees with the database, the app offers the correction later. When the barcode isn't known, the user takes the usual two photos and goes back to what they were doing. The draft waits in a review list.

The bundled data is a new generated file, built the same way as `ReferenceFoods.json`: a pinned Open Food Facts dump, reproducible rules (Canada, has calories, no data-quality errors, top 25k by unique scans) and a byte-for-byte reproducible output. It stays a separate ODbL file, never mixed with the Canadian Nutrient File, FDC or CoFID data, and is credited in Food Data Sources. About 1–1.5 MB compressed, it's smaller than the reference foods file.

Background scans become a synced `PendingScan` model, so a scan taken on the iPhone can be reviewed on the Mac. This reverses two current rules: "No barcode or UPC features", and the privacy promise that the panel photo is never stored. Both are updated in CLAUDE.md and the README. AI output is still never saved on its own: a correction or a draft always waits for the user.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A Food comes from typing, a reference food, or a scan the user waits for | A known barcode saves a Food at once, and a scan runs in the background | User testing: scanning is too slow |
| CLAUDE.md: "No barcode or UPC features"; the README says barcode databases are unreliable | Barcodes are a first-class entry point, with a scan correcting the database afterwards | The fast path needs them, and the scan covers the database's errors |
| Open Food Facts rejected for ODbL (plan 11) | A separate generated ODbL file, credited, committed to the public repo | Separating the files keeps share-alike off the app's code and the other data sources |
| Scans run in the foreground, and the photos are dropped when the form closes | Pending scans, with their photos, sync in a review list until reviewed, then the photos are deleted | Background review across devices (user choice) |
| `Food` has no barcode | `Food.barcode` (optional), matched before the bundled data | Repeat scans reuse the user's own Food |

### Background

- Measurements (2026-12-04 dump, `~/data/healthtracker-food-dumps/`, scripts in `analysis-scripts/`): Open Food Facts has 128,717 non-obsolete Canadian products, 111,687 of them with kcal per 100 g. Ranked by `unique_scans_n`, the top 1k cover 25% of Canadian unique scans, the top 10k 62%, and the top 25k 91%. The scan signal is thin: about 52k unique scans in total, and beyond the top ~5k most products have 1–2 scans. About 4.6% of the top 25k carry `data_quality_errors_tags`. The source is the official Parquet export, `openfoodfacts/product-database` `food.parquet` on Hugging Face (7.8 GB). Hugging Face rate-limits range requests from unauthenticated clients, so the generator downloads the whole file once and caches it.
- FDC Branded doesn't cover Canada: only 0.9–1.8% of Canada-only top products are in it (plan 35 covers the US).
- `ReferenceFoodsGenerator`, `ReferenceFoodSources` (pins, mappers, `CatalogueWriter`) and `ReferenceFoodStore` are the patterns to follow for generating, crediting and copying bundled foods.
- The label scan path is `HealthTracker/Scanning` (`CaptureSheet`, `LabelScanService`, `ScanReviewSheet`), `Packages/LabelScanning` (`LabelScanner`) and HealthCore's `LabelScanning` rules. Duplicates go through `DuplicateMatcher`, `Food.replaceLabel` and `Food.merge`.
- Plans 18 and later may add schema versions first. This plan adds the next `VersionedSchema` after whatever is latest when it runs.

## Architectural Approach

```mermaid
flowchart TD
    A[Scan barcode] --> B{User's own Food with this barcode?}
    B -- yes --> F[Use it]
    B -- no --> C{In bundled CA Open Food Facts file?}
    C -- yes --> D[Create Food from bundled values, save] --> E[Take panel photo]
    E --> G[PendingScan: correction for that Food]
    C -- no --> H[Take front + panel photos] --> I[PendingScan: new draft, barcode attached]
    G --> J[Background label scan]
    I --> J
    J --> K[To Review list, synced]
    K -- correction --> L[Compare; user applies via Food.replaceLabel or dismisses]
    K -- draft --> M[Food form prefilled; user saves; barcode stored]
```

### Bundled Open Food Facts file

**Objective**: A reproducible, credited, separately licensed barcode file for Canada.

Add a pinned Open Food Facts source to `ReferenceFoodSources`, a new generator mode (or a sibling executable, decided in task generation) and a new HealthCore resource, separate from `ReferenceFoods.json`. Rules, each a pure function tested on fixture rows:

- `countries_tags` contains `en:canada`
- not obsolete
- kcal per 100 g present
- no `data_quality_errors_tags`
- the top 25,000 by `unique_scans_n`, with ties broken by code

Each record keeps the code (normalised as below), name (`main`, else English), brand, serving size and quantity, and the app's `Nutrient` values per 100 g or 100 ml, mapped like the other sources. Values are kept as published. The pin is a dated snapshot with its SHA-256. Open Food Facts publishes a moving dump, so the generator documents how to re-pin, and the committed output is what the build uses. The credit (Open Food Facts contributors, ODbL 1.0 for the database, DbCL for its contents, a link, and no endorsement) is added to `PinnedSources.sources`, Food Data Sources and the README. No product images ship (they're CC BY-SA).

### Barcode rules in HealthCore

**Objective**: Linux-tested barcode logic.

- Normalise UPC-A, UPC-E, EAN-8 and EAN-13 to GTIN-14, and check digits (a bad check digit is a miss, not a lookup).
- Look up the bundled file by normalised code, decoding only what a lookup needs.
- Compare a scanned label with a Food to list the differences worth offering: nutrients, serving sizes and basis, reusing `LabelChecks` and `DuplicateMatcher`'s per-100 g comparison and tolerances.

### Barcode on Food and the PendingScan model (HealthStore)

**Objective**: Remember barcodes, and keep background scans synced and reviewable.

- A new schema version adds the optional `Food.barcode`, plus a `PendingScan` model. Its fields are: created date, the capturing device's identifier, barcode, the optional target Food (for corrections), front and panel JPEGs (external storage), state (waiting, scanning, ready, failed), and the scanned result as stored JSON. Every property is optional or defaulted, no relationship is required, and there are no unique constraints, as CloudKit needs. A migration stage is listed in `HealthStoreMigrationPlan`.
- A `BarcodeFoodStore.food(for:in:)` helper, modelled on `ReferenceFoodStore.food(for:in:)`, returns the user's oldest Food with that barcode, or else creates one from the bundled record. Callers wrap it in `ModelContext.edit(undoManager:_:)`. Saving goes through `RecipeStore`'s Food rules where they apply.
- Applying a correction goes only through `Food.replaceLabel`. Saving a draft sets `Food.barcode`. Reviewing either one deletes the `PendingScan` and its photos, in one undoable edit.
- `UndoableModels` covers `Food.barcode` and `PendingScan`, and `ModelUndoTests.undoCoversEveryStoredProperty` passes.
- Backup: `HealthBackup` gains optional `barcode` on Food and an optional list of pending scans (photos base64, as with `thumbnail`), mapped in `BackupExporter` and `BackupRestorer` and listed in `BackupTests.theBackupCoversEveryStoredProperty`. `currentFormatVersion` stays the same. `docs/backup-format.md` is updated.

### Capture and background scanning (app)

**Objective**: The user is never blocked on the AI scan.

- iOS: a Scan Barcode entry point next to Scan Label (Foods toolbar and the Log's Add Food picker) uses a live barcode scanner (VisionKit's data scanner), then asks for the panel photo (a hit) or both photos (a miss).
- Mac: barcodes are read with Vision from the front photo in the existing photo, drop, paste and Continuity Camera flows, with menu commands and shortcuts per the Mac rules.
- A hit from the Log's Add Food picker goes straight to the amount, like Use Existing.
- `LabelScanService` runs queued scans on the capturing device: in the foreground, and on iOS as a background task when the app leaves the foreground (a continued-processing task, if Foundation Models can run there; see Risks). Results are written to the `PendingScan`. The stubbed scanner (`-stub-label-scanner`) drives it in UI tests.

### To Review list

**Objective**: One place to finish background work, on any device.

The Foods section shows a To Review entry with a count when there are pending scans. A draft opens today's prefilled `ScanReviewSheet`, including Possible Duplicate, with the barcode attached. A correction shows the Food's current values beside the scan's, with Apply (through `Food.replaceLabel`, confirming as Update Existing does) and Dismiss. On iOS, a local notification fires when a background scan finishes. On the Mac, the list has menu commands with shortcuts, works with undo, and works in multiple windows.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Licence risks</summary>

- **The ODbL reading may be wrong** (whether a bundled subset is a derivative database, and whether §4.7 is satisfied by the public repo).
    - **Mitigation**: before release, re-check against the ODbL 1.0 text and Open Food Facts' licence page, and record the result in the README's "Data sources and licences". This is not legal advice. Keep the file separate and never merge values, so it can be removed cleanly if needed.
- **The Hugging Face dataset card lists AGPL-3.0 alongside ODbL.**
    - **Mitigation**: confirm the AGPL applies to Open Food Facts' code, not the data, before pinning.

</details>

<details>
<summary>Technical risks</summary>

- **Foundation Models may not run in an iOS background task**, and Vision OCR and Apple Intelligence don't work in VMs or on CI.
    - **Mitigation**: unverified until tried on a device. Scans run in the foreground while the app is open in any case, and a task's expiry leaves the scan waiting until next launch. CI drives the stubbed scanner. Report a device check as unverified in the PR.
- **Synced photos are large**, and CloudKit asset limits and quota apply.
    - **Mitigation**: JPEGs scaled down as for the model's input, external storage, and deletion as soon as the scan is reviewed.
- **Popularity ranking is thin past the top ~5k.**
    - **Mitigation**: the cutoff is a rule, so it's easy to change. A miss falls back to the scan.

</details>

<details>
<summary>Privacy and product risks</summary>

- **Panel photos are now stored and synced until reviewed**, reversing the README's promise.
    - **Mitigation**: update the README privacy text, delete photos on review, and leave them out of CSV export.
- **Volunteer-entered values are saved without review on a hit.**
    - **Mitigation**: that's the user's chosen trade-off. The background scan and correction is the check, and the Food form shows a read-only source row for bundled foods.

</details>

## Success Criteria

### Primary Success Criteria

1. The generator reproduces the committed Canadian Open Food Facts file byte for byte from its pin, and its rule tests pass on Linux.
2. Scanning a bundled barcode creates a Food in one step, and scanning it again reuses that Food.
3. A miss and a hit's panel photo both produce a `PendingScan` that finishes in the background (stubbed in tests), appears on another device's To Review list, and is resolved only by the user's choice.
4. `undoCoversEveryStoredProperty`, `theBackupCoversEveryStoredProperty`, the migration test and the committed backup fixtures pass.
5. Food Data Sources and the README credit Open Food Facts under ODbL, and CLAUDE.md no longer forbids barcodes.
6. XCUITest screenshot attachments are captured on both the iOS Simulator and macOS for the barcode entry point, a hit saved, the To Review list (empty, one draft, one correction, a failed scan, "Scanning on another device"), the correction view and Food Data Sources. iOS also has a camera-denied state and an Apple Intelligence-off notice. A video records the hit-then-correction flow. All are embedded in the PR following `POST_EXECUTION.md`, and each screen meets its Demo Readiness checklist. UI tests seed realistic Canadian products (real names and brands from the bundled file) and the stubbed scanner's canned label.

## Self Validation

1. `cd Packages/HealthCore && swift run -c release ReferenceFoodsGenerator` (or the new mode) with the cached dump, then `git diff --exit-code` on the new resource. Spot-check five known Canadian barcodes with a small script against the dump.
2. `swift test` in HealthCore, then `scripts/mac-vm/run.sh packages` (exit status 75 means no VM: push and rely on CI).
3. Run the affected UI tests on a Mac VM with `-only-testing:` (scan barcode hit, miss, To Review apply and dismiss, stubbed) on both macOS and the iOS Simulator. Export their screenshot attachments for every state in success criterion 6, record the hit-then-correction video, and embed both in the PR description.
4. `grep -rn "No barcode" CLAUDE.md README.md` returns nothing, and the README's privacy text mentions stored panel photos.
5. State in the PR that background scanning on a real iPhone, and CloudKit sync of pending scans, are unverified unless tried on a device.

## Documentation

- README: Label scanning (barcodes, the background review list, privacy), Reference foods or a new Barcodes section, Data sources and licences (Open Food Facts, ODbL, how to regenerate), and Backup and export.
- CLAUDE.md: replace "No barcode or UPC features" with the barcode rules (GTIN rules in HealthCore, `BarcodeFoodStore` as the only way to create a Food from bundled barcode data, corrections only through `Food.replaceLabel`, no network lookup), and mention the new generated file under "never edit by hand".
- `docs/backup-format.md`: `barcode` and pending scans.

## Resource Requirements

### Development Skills

SwiftData with CloudKit, VisionKit and Vision barcode reading, iOS background tasks, Foundation Models, and the reference foods generator.

### Technical Infrastructure

The pinned Open Food Facts Parquet dump. The generator needs a Parquet reader. Choosing one is a new dependency, which needs a GPLv3 and App Store compatibility check, and the generator isn't part of the app. The other route is Open Food Facts' JSONL or CSV export with no new dependency, which is the preferred route if it's practical. A Mac VM or CI covers the app, and a real iPhone covers background scanning.

## Integration Strategy

Plan 35 adds a second barcode file and the region ordering through the same lookup and `BarcodeFoodStore`. Plans 33 and 34 change only the reference foods catalogue and don't depend on this plan.

## Notes

The 2026-12-04 dumps and the analysis scripts used for the figures above are in `~/data/healthtracker-food-dumps/` in the development VM, which isn't committed.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: Barcode rules in HealthCore] --> 002[Task 2: Open Food Facts generator]
    001 --> 003[Task 3: Schema, PendingScan, BarcodeFoodStore]
    003 --> 004[Task 4: Backup]
    002 --> 005[Task 5: Barcode capture and entry points]
    003 --> 005
    003 --> 006[Task 6: Background scan runner]
    003 --> 007[Task 7: To Review list]
    006 --> 007
    005 --> 008[Task 8: UI tests and evidence]
    006 --> 008
    007 --> 008
    002 --> 009[Task 9: Docs and credits]
    003 --> 009
```

### ✅ Phase 1: HealthCore rules
**Parallel Tasks:**
- ✔️ Task 1: Barcode rules in HealthCore

### ✅ Phase 2: Data and persistence
**Parallel Tasks:**
- ✔️ Task 2: Open Food Facts Canada generator and bundled file (depends on: 1)
- ✔️ Task 3: Schema: Food.barcode, PendingScan and BarcodeFoodStore (depends on: 1)

### ✅ Phase 3: Backup, capture, runner and docs
**Parallel Tasks:**
- ✔️ Task 4: Backup: barcode and pending scans (depends on: 3)
- ✔️ Task 5: Barcode capture and entry points (depends on: 2, 3)
- ✔️ Task 6: Background scan runner (depends on: 3)
- ✔️ Task 9: CLAUDE.md, README and Food Data Sources credit (depends on: 2, 3)

### ✅ Phase 4: Review list
**Parallel Tasks:**
- ✔️ Task 7: To Review list and correction view (depends on: 3, 6)

### ✅ Phase 5: Evidence
**Parallel Tasks:**
- ✔️ Task 8: UI tests and screenshots (depends on: 5, 6, 7)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 9

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- HealthCore: `GTIN`, `BarcodeCatalogue` (JSON Lines, binary search, region-first), `BarcodeFileWriter`, `LabelCorrection` and `PendingScanResult`, with barcode, mapper and bundled-file tests.
- Generator: `ReferenceFoodsGenerator --barcodes` with an Open Food Facts pin (Hugging Face commit 30a64a1, SHA-256 checked) and DuckDB extraction through `uv`. `Barcodes-CA.jsonl` holds 25,000 products (7,615,389 bytes; 1,447,293 with gzip -9; 968,196 with xz -9), covering 73.6% of unique Canadian scans. The output is reproducible byte for byte.
- HealthStore: `SchemaV8` (`Food.barcode`, `PendingScan`), `BarcodeFoodStore` and `PendingScan` helpers, with undo, merge and backup coverage.
- App: Scan Barcode in Foods and Add Food, `PendingScanRunner`, To Review (drafts, corrections, failed and other-device scans), a Barcode row in the food form and the Open Food Facts credit. New commands: File > New Food from Barcode Photo… (⌥⌘O), Food > Review Scan… (⇧⌘R) and Food > Rescan (⌥⌘R).
- Docs: CLAUDE.md barcode rules; README sections on barcodes, privacy, the ODbL and regenerating the file; the backup format.
- UI tests: `BarcodeTests` pass on the Mac VM on iOS (7) and macOS (5), with `ScanFlowTests` and `DuplicateFoodTests`.

### Noteworthy Events
- Code review gate result (the gate ran twice because the first run's output wasn't kept; both runs skipped): {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create the file. Claude Code asked for approval before the shell could write `strikethroo-readiness.txt` into the workspace, and the command didn't run.\n\nThis is the command I tried:\n\n```\nprintf 'strikethroo-readiness:db5dc09e-5a8f-4672-8b68-b2994be04bd7\\n' > strikethroo-readiness.txt\n```\n\nIf you approve it, I'll run it again and check the bytes with `od -c`. You can also allow shell writes in this directory through your Claude Code permission settings. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create the file. Claude Code asked for approval before the shell could write `strikethroo-readiness.txt` into the workspace, and the command didn't run. This is the command I tried: ``` printf 'strikethroo-readiness:db5dc09e-5a8f-4672-8b68-b2994be04bd7\\n' > strikethroo-readiness.txt ``` If you approve it, I'll run it again and check the bytes with `od -c`. You can also allow shell writes in this directory through your Claude Code permission settings. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
- Instead, a fresh general-purpose subagent reviewed `git diff origin/main...HEAD`. Fixed:
  - After undo or restore, a scan for this device could stay on "Reading the label…". The runner now runs whenever the scans change.
  - iPad's Scan Barcode command opened the file picker.
  - Deleting scans and foods together took two undo steps.
  - Apply dropped the food's serving sizes. It now keeps them and adds the new ones.
  - UPC-E codes that a reader had already expanded to UPC-A were rejected.
  - Escape on a found product saved it. The step now has a real Cancel, plus Save or Check Label.
  - Rescan had no menu command. Added Food > Rescan (⌥⌘R).
- Not changed: merging foods with different barcodes keeps only one barcode. That's a limit of the single `barcode` field, and the PR notes it.
- The seeded correction first fell within the duplicate matcher's 15% tolerance, so it showed no difference. The seed now uses 250 kcal per 32 g.
- A macOS sheet shows only one primary toolbar item, so Add Food's Scan Barcode hid Scan Label. On the Mac, both now share one item.
- `BackupTests.recipesRoundTripWithIngredientsLinkedToTheRestoredFoods` failed in two full HealthStore runs on the Mac VM, but passed six times in a row on its own. It's a timing issue that predates this plan: the backup keeps dates to the millisecond, so foods created within the same millisecond can sort differently after a restore. This plan doesn't touch the test or the sort.
- Coverage of Canadian scans is 73.6%, below the plan's estimate of about 91%.

### Necessary follow-ups
- Re-check the ODbL reading against the licence text and Open Food Facts' licence page before release.
- Test on a real iPhone: the live scanner, panel reading in the background, background time and the notification, and pending scans syncing between devices.
- Make the backup's food sort survive the millisecond rounding (the flaky recipe round-trip test).
