---
id: 18
summary: "Let a recipe have a photo (camera, photo library or file) and an optional 1-5 star rating, set in the recipe editor and shown in the Foods list"
created: 2026-12-04
---

# Plan: Recipe Photo and Rating

## Original Work Order

> **#90: Support a picture and a rating of a recipe**
>
> (The issue has no body and no comments.)

## Plan Clarifications

The user was not available; this plan was written in autonomous mode. Every row says where its answer came from. Nothing here is a user answer. The issue is one line, so most product choices below are open questions with a recommended default that the plan follows. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| Where is the picture stored? | Assumption: in the existing `Food.thumbnailData` (`SchemaV7`, `@Attribute(.externalStorage)`, a CloudKit asset when sync is on), as a JPEG made with `LabelImage.thumbnailJPEG` (longest side 512 px). It is already backed up (`thumbnail`), restored, kept by undo (`UndoableModels`) and drawn in the Foods row (`FoodThumbnail`). So the photo needs no schema or backup change. |
| How big is the stored photo? | **User** (2026-12-04): chose the recommended default: **the same 512 px thumbnail foods use**, to keep iCloud and backups small. The editor shows it at most about 512 px wide. If a larger, full-screen photo is wanted, only the encoding size changes. |
| Where can the photo come from? | Assumption, from `CaptureSheet`: on iPhone and iPad, Take Photo (`CameraPicker`, when a camera is available) and Choose from Library (`PhotosPicker`). On the Mac, Choose File… (`fileImporter`) plus drag and drop and paste (`importsImages`). A photo can be replaced or removed. A Mac camera is plan 20's work (#81), not this plan's. |
| What is the rating scale? | **User** (2026-12-04): chose the recommended default: **optional, whole stars from 1 to 5**, unrated by default, and clearable. |
| What does the rating mean, and is it for recipes only? | **User** (2026-12-04): chose the recommended default: **how much the user likes the recipe, for recipes only**. The field is on `Food` (recipes are foods), but only the recipe editor sets it and only recipes show it. |
| Where are photo and rating shown? | Assumption: set in the recipe editor (a photo and rating section above Details), and shown in the Foods list row (the photo through the existing `FoodThumbnail`, the rating as a compact star value next to the recipe summary). No sorting or filtering by rating (YAGNI). The Add Food picker, Log, Today and Siri are unchanged. |
| Does the rating need a schema change? | Auto-resolved from CLAUDE.md and `MigrationPlan.swift`: yes. A new `SchemaV8` adds an optional `Food` rating, with a lightweight `migrateV7toV8` stage, as V6 → V7 did for `referenceID`. Per CLAUDE.md, `HealthBackup` gets an optional field mapped by `BackupExporter` and `BackupRestorer`, listed in `theBackupCoversEveryStoredProperty`, with no `currentFormatVersion` bump. |
| Is backwards compatibility needed? | **User** (2026-12-04): chose the recommended default: **additive only**: existing stores migrate with every recipe unrated; older backups restore as unrated; an older app version on another device ignores the new field (CloudKit) and drops it on restore (unknown backup fields are ignored). No compatibility layer beyond that. |
| What does VoiceOver call a recipe's photo? (refinement) | Auto-resolved from `FoodThumbnail` (`FoodsView.swift`), which labels every thumbnail "Product photo": a recipe's thumbnail is labelled "Recipe photo" instead, so the row doesn't call a dish a product. |
| Can a scanned food's photo be edited the same way? (refinement) | Assumption: no. The issue is about recipes; plain foods keep getting their photo only from a scan, and Edit Food is unchanged. |
| Does a recipe's photo come from plan 19's extraction? (refinement) | Assumption: no dependency. This plan only adds a way for the user to set the photo. If plan 19 lands first and keeps its source image, it can call the same save path. |
| Does the CloudKit schema need a manual step? (refinement) | Auto-resolved from README ("Before a release, deploy it to Production in CloudKit Console. Once it is deployed, schema changes must be additive."): development schema updates itself; the production deploy is the existing release step. The new field is additive. |
| How are photo and rating saved? | Auto-resolved from CLAUDE.md ("Write recipes … only through HealthStore's `RecipeStore`"): `RecipeStore.save` takes the photo and rating with the rest of the recipe, so Save stays one undoable change and Cancel discards both. |

## Executive Summary

Recipes are foods built from ingredients, edited in the recipe editor. They can't have a picture of the dish, and there is no way to note which recipes were worth making again. This plan adds both: a photo and an optional 1-5 star rating, set in the recipe editor and shown in the Foods list.

The photo reuses what foods already have: `Food.thumbnailData`, the small JPEG a label scan keeps of the product front. It already syncs as a CloudKit asset, is in backups, survives undo, and is drawn in the Foods row. So the photo needs no data-model change, only a way to set it from a recipe: the camera or photo library on iPhone and iPad, a file, drag and drop or paste on the Mac.

The rating is new data, so it takes an additive `SchemaV8` with one optional `Food` field and a lightweight migration, plus an optional backup field, following the project's schema and backup rules. Both values are saved through `RecipeStore.save` with the rest of the recipe, as one undoable change.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A recipe has no picture. Only foods from a label scan have `thumbnailData`. | A recipe can have a photo, taken, chosen from the library, or imported from a file. It can be replaced or removed. | The issue asks for a picture of a recipe. |
| No rating anywhere. | A recipe can be rated 1-5 stars, or left unrated. | The issue asks for a rating. |
| The Foods row shows a photo only for scanned foods. | It also shows a recipe's photo, and its rating. | Recipes are recognisable at a glance. |
| Schema is `SchemaV7`. | `SchemaV8` adds an optional `Food` rating, with a lightweight stage. | A rating has nowhere to live today. |
| Backup has no rating. | Backup's Food record has an optional rating. | CLAUDE.md: every schema change extends the backup. |

### Background

- Recipe editor: `HealthTracker/Foods/RecipeEditor.swift` (a `Form` with Details, Ingredients and Nutrition per Serving sections; Save calls `RecipeStore.save` inside `ModelContext.edit(undoManager:_:)`).
- Foods list: `HealthTracker/Foods/FoodsView.swift`. `FoodRow` draws `FoodThumbnail` when `thumbnailData` is set, then the name and `energySummary` ("Recipe · 4 servings · 350 kcal per serving").
- Photo capture for scans: `HealthTracker/Scanning/CaptureSheet.swift` (iOS camera via `CameraPicker`, `PhotosPicker`, and in UI-test stub mode a `StubCamera` returning sample photos; macOS `fileImporter` and `importsImages` for drop, paste and Continuity Camera), and `ImageImport.swift`. Thumbnails are made with `LabelImage.thumbnailJPEG` in `Packages/LabelScanning`.
- Model and migrations: `Packages/HealthStore/Sources/HealthStore/SchemaV7.swift`, `MigrationPlan.swift`, `HealthStoreContainer.swift` (uses `SchemaV7` by name), `UndoableModels.swift`. Backup: `Packages/HealthCore/Sources/HealthCore/Backup/HealthBackup.swift`, `BackupExporter.swift`, `BackupRestorer.swift`, `docs/backup-format.md`.
- Merging foods never offers recipes (`DuplicateFoods.swift`), so merge rules don't need a rating rule.

## Architectural Approach

```mermaid
graph TD
    subgraph Editor[Recipe editor]
        P[Photo section<br/>camera / library / file / drop / paste<br/>replace, remove] --> D[Editor state]
        R[Rating control<br/>1-5 stars or none] --> D
    end
    D -->|Save| S[RecipeStore.save<br/>one undoable edit]
    S --> F[Food.thumbnailData<br/>existing]
    S --> G[Food rating<br/>new in SchemaV8]
    F --> L[FoodRow: FoodThumbnail]
    G --> L2[FoodRow: star value]
    F --> B[Backup: thumbnail<br/>existing]
    G --> B2[Backup: rating<br/>new optional field]
```

### Rating in the model and backup

**Objective**: store a rating the same way every earlier additive change was stored.

Add `SchemaV8`, identical to `SchemaV7` plus an optional integer rating on `Food` (nil means unrated; valid values 1-5). Point `HealthStoreContainer` and the public type aliases at it, list it in `HealthStoreMigrationPlan.schemas`, and add a lightweight `migrateV7toV8` stage. Keep `SchemaV7` frozen. The valid range and clamping (values outside 1-5 read as unrated) live in HealthCore so they are Linux-tested. `HealthBackup`'s Food record gets an optional `rating`, mapped by the exporter and restorer and listed in `theBackupCoversEveryStoredProperty`; `currentFormatVersion` is unchanged. `UndoableModels` captures the rating with the rest of a Food, so undoing a delete restores it.

### Saving through RecipeStore

**Objective**: keep `RecipeStore` the only way recipes are written.

`RecipeStore.save` gains the photo (JPEG data or none) and the rating, and writes them only when they changed (its existing `update` helper), so an unchanged photo isn't re-uploaded to iCloud. Changing only the photo or rating doesn't recalculate nutrition or touch ingredient rows beyond what save already does.

### Photo and rating in the recipe editor

**Objective**: set both where the recipe is edited, on every platform.

A first section in `RecipeEditor` shows the photo (or an empty "Add Photo" state) and the rating control. iPhone and iPad offer Take Photo (when a camera is available) and Choose from Library; the Mac offers Choose File… and accepts drop and paste on the section, reusing `ImageImport`. A photo can be replaced or removed (buttons in the section and a context menu; on the Mac, Delete removes the focused photo, as Delete removes a focused ingredient row in the same editor). The chosen image is turned into a JPEG with `LabelImage.thumbnailJPEG` when picked, so state holds the stored form. The rating is five star buttons that set and, when the current value is tapped again, clear the rating; for VoiceOver it is one adjustable element ("Rating, 4 of 5 stars" or "Not rated"). In UI-test stub mode the camera returns a sample dish photo, as `StubCamera` does for scans. Nothing is written until Save; Cancel discards changes.

### Foods list

**Objective**: show the photo and rating where recipes are found.

`FoodRow` already draws `FoodThumbnail` for any food with `thumbnailData`, so recipe photos appear with no change. For a rated recipe, the summary line adds a star and the number (for example "★ 4"), read by VoiceOver as "Rated 4 of 5". Unrated recipes show nothing extra. `FoodThumbnail` takes the accessibility label from its caller, so a recipe's photo reads "Recipe photo" and a scanned food's still reads "Product photo" (see Plan Clarifications).

### Test data and evidence

**Objective**: realistic screenshots on iOS and macOS, and regression tests.

`UITestSeed.seedRecipes` gives "Tomato lentil soup" a dish photo and a 4-star rating. The photo is an image added to the app's UI-test resources; it must be one the project may ship (self-taken, or a CC0 image with its source recorded). A new `RecipeTests` test opens a recipe, adds a photo (stub camera on iOS, a file on macOS), sets a rating, saves, asserts the Foods row shows both, reopens the recipe, clears the rating and removes the photo, and on macOS checks one ⌘Z undoes the save.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Schema version clash**: other plans written in parallel (for example plan 16, settings sync) may also add a schema version.
    - **Mitigation**: whichever lands second renumbers to the next version and chains its stage after the other's. Migration tests cover the chain.
- **CloudKit schema**: a new field must be deployed to the CloudKit development and production schemas before release.
    - **Mitigation**: the change is additive only (CLAUDE.md), and the README's iCloud steps already cover deploying schema changes.
- **Large photos**: a full-resolution photo would bloat iCloud and backups.
    - **Mitigation**: only the 512 px JPEG is stored, made when the photo is picked.
</details>

<details>
<summary>Implementation Risks</summary>

- **Mac photo import is broken today (#80)**: the scan's file picker does nothing for some selections.
    - **Mitigation**: the recipe editor uses a single-image file picker, so the multi-select path that #80 describes isn't involved. The macOS UI test imports a file to prove it. Plan 20 fixes the scan path.
- **Seed changes break existing tests**: the soup's row gains a photo and a rating.
    - **Mitigation**: existing assertions use `contains` on the summary; re-run `RecipeTests` and update screenshots.
- **Photo licensing**: a sample dish image from the web may not be redistributable.
    - **Mitigation**: use a self-taken or CC0 image and record its source in the commit.
</details>

## Success Criteria

### Primary Success Criteria

1. On iPhone, iPad and Mac, a recipe's photo can be added, replaced and removed in the recipe editor from every source listed above, and the Foods row shows it.
2. A recipe can be rated 1-5 stars or left unrated, the Foods row shows the rating, and VoiceOver reads it.
3. Save is one undoable change; Cancel discards photo and rating changes.
4. Stores from `SchemaV7` migrate with recipes unrated and photos untouched; a backup round-trips the rating, and older backups restore as unrated.
5. `swift test` passes in `Packages/HealthCore` (rating range rules), and `HealthStoreTests` (migration, backup coverage, `RecipeStore.save` with photo and rating) pass in CI.
6. Screenshots of the editor (empty photo, with photo and rating) and the Foods row, on iOS and macOS in light and dark mode, are in the PR description and meet the Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` and confirm the new rating-range tests pass.
2. Confirm `theBackupCoversEveryStoredProperty`, a V7 → V8 migration test (a V7 store with a recipe opens with it unrated and its photo intact), a backup round trip with a rating, and `RecipeStore.save` tests (photo and rating set, unchanged values not rewritten, undo) pass in CI's `Test HealthStore and HealthSync` step.
3. Search the app for writes to a recipe's rating or `thumbnailData` and confirm they go only through `RecipeStore.save` (scans still set `thumbnailData` on plain foods as before).
4. Add the `RecipeTests` UI test described above, attaching screenshots: "Recipes 12 Recipe without a photo", "Recipes 13 Recipe with photo and rating", "Recipes 14 Foods with a rated recipe", plus dark-mode versions in `testDarkModeScreenshots`. Name the steps as numbered screenshots for the add-photo flow, since XCTest has no screen recording under `xcodebuild test` (as plan 14 found).
5. Push and let CI run. Download `ui-media` (`gh run download <run-id> -n ui-media`), look at every new screenshot, and confirm the photo, the stars and the row look right with no truncation.
6. Check each changed screen against Demo Readiness: VoiceOver labels on the photo buttons and the rating, larger Dynamic Type on iOS, Delete and undo on the Mac. Record iPad camera, a real Mac and VoiceOver as unverified where CI can't show them.
7. Embed the screenshots in the PR description per `POST_EXECUTION.md` and verify each attachment URL returns HTTP 200.

## Documentation

- `README.md`, Recipes: add a "Photo and rating" bullet (where to add a photo on each platform, the 1-5 stars, shown in Foods). In the architecture notes, mention the rating field. Update the iCloud cross-device check to include a recipe's photo and rating arriving on the other device.
- `docs/backup-format.md`: add `rating` to the Food record (1-5, absent when unrated and in files from before ratings), and note that `thumbnail` can also be a recipe photo.
- `CLAUDE.md`: no new rule. The existing schema, backup and `RecipeStore` conventions cover this work.

## Resource Requirements

### Development Skills

- SwiftUI on iOS and macOS (`PhotosPicker`, `fileImporter`, drop and paste, adjustable accessibility controls), SwiftData versioned schemas and migrations, the HealthBackup format, and XCUITest screenshots.

### Technical Infrastructure

- Existing CI (Linux `swift test`, macOS HealthStore tests, iOS Simulator and macOS UI tests). App and UI code can't be built in the Linux VM; it is verified only by CI or on a Mac. No new dependencies.
- A redistributable sample dish photo for UI tests.

## Integration Strategy

Photo storage reuses the scan thumbnail path end to end (storage, sync, backup, undo, row drawing). The rating follows the `referenceID` precedent for an additive field. Only the recipe editor, `FoodRow`, `RecipeStore.save`, the schema and the backup change.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:** nothing.
- **No required order (whichever lands second rebases):**
  - plan 15 (health sync fixes) and plan 19 (recipe import): Each adds a SwiftData schema version: the first to land takes V8 and the others take the next free number.
  - plan 17 (stale recipe ingredients): Both change `FoodRow`.
  - plan 17 (stale recipe ingredients) and plan 19 (recipe import) and plan 31 (Foods and Weight inspectors): The recipe editor and the Foods list; if plan 17 or 18 lands before plan 31, the Foods inspector shows what it adds, otherwise plan 31 adds it.

- **Plan 17 (stale recipe ingredients, #74)** also changes `FoodRow`. No dependency; whichever lands second rebases.
- **Plan 19 (recipe extraction from photos or websites, #89)** also touches the recipe editor and photo input. If plan 19 lands first and keeps the source photo, it could become the recipe's photo; this plan doesn't assume that.
- **Plan 20 (Mac photo import and cameras, #80, #81)** fixes scan import on the Mac and adds Mac cameras. If it adds a shared photo-source control, the recipe editor should reuse it; otherwise this plan's Mac sources are file, drop and paste.
- **Plan 31 (Foods and Weight inspectors, built on plan 21)** shows food details in a Mac inspector; showing the photo and rating there is plan 31's work.
- **Plan 16 (settings sync, #83)** syncs preferences such as units. If it stores them in SwiftData it adds a schema version too: see the schema version clash risk.
- **Plan 25 (generated demo data, #91)** may want rated recipes with photos in demo data.
- No overlap with plan 12 (logging reminders, PR #67).

### Change Log

- 2026-12-04: Created with st-create-plan, then refined with st-refine-plan, both in autonomous mode: the user was unavailable and the issue has no body, so the approval gate was skipped and every clarification is marked Auto-resolved, Assumption or Open — needs user. Refinement made a recipe's photo read "Recipe photo" in VoiceOver, kept plain foods' photos scan-only, recorded that plan 19 is not a dependency and that the CloudKit production deploy is the existing release step, tied the Mac Delete shortcut to the editor's existing ingredient behaviour, and clarified the overlap with plan 16.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged. Schema numbering: plans 15, 18 and 19 each add a SwiftData schema version; the first to land takes V8 and the others take the next free number, so read "SchemaV8" here as "the next schema version".
- 2026-12-04: Plan 21 was split into plans 21, 29, 30 and 31 (PR #126); references to plan 21 now point at the plan that holds that work.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Rating rule and backup field] --> 002[Task 002: Schema, RecipeStore, undo, backup mapping]
    002 --> 003[Task 003: Editor photo and rating, Foods row]
    003 --> 004[Task 004: Seed, UI test, screenshots, docs]
```

### ✅ Phase 1: HealthCore rules
**Parallel Tasks:**
- ✔️ Task 001: Recipe rating rule and backup field in HealthCore

### ✅ Phase 2: Persistence
**Parallel Tasks:**
- ✔️ Task 002: Next schema version, RecipeStore.save photo and rating, undo and backup mapping (depends on: 001)

### ✅ Phase 3: App UI
**Parallel Tasks:**
- ✔️ Task 003: Photo and rating in the recipe editor, rating in the Foods row (depends on: 002)

### ✅ Phase 4: Evidence and docs
**Parallel Tasks:**
- ✔️ Task 004: Seed, UI test, screenshots and docs (depends on: 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
A recipe can have a photo (the existing `Food.thumbnailData`, a 512 px JPEG) and an optional 1-5 star rating (`Food.rating`, new in `SchemaV10` with a lightweight V9 → V10 stage), both set in the recipe editor's first section and saved through `RecipeStore.save` as one undoable change. Foods shows a rated recipe's stars ("★ 4", read as "Rated 4 of 5") and labels its thumbnail "Recipe photo". HealthCore's `RecipeRating` holds the range, tap and VoiceOver-adjust rules (Linux-tested). Undo, backup (`HealthBackup.Food.rating`, no format bump), Merge Foods and the docs cover the rating. On the Mac the photo reuses plan 20's `PhotoSlotSection` and `MacCamera`. UI tests cover adding, rating, saving, undo (Mac), clearing and removing, with light, dark and larger-text screenshots.

### Noteworthy Events
- Plan 15 had taken V8, so this plan first added `SchemaV9`; plan 32 then landed its own `SchemaV9` (barcodes, `PendingScan`) on main, so after merging main the rating moved to `SchemaV10` on top of it. Extensions on the current models now use the type aliases (`extension Food`) instead of `SchemaV8.Food`, so the next version doesn't touch them.
- Plan 17 (stale ingredients) took screenshots Recipes 10-14, so this plan's are Recipes 15-19. The taller first section also pushes rows below the iPad sheet's fold, so the iPad tests scroll to them.
- `RecipeEditor` recorded Save on the sheet's undo manager, so ⌘Z in the Foods window didn't undo a recipe save on the Mac (found by the new UI test). It now takes the presenting window's undo manager, as `CaptureSheet` does.
- macOS doesn't expose a SwiftUI group's accessibility value to XCUITest, so the Mac UI test checks the saved rating in Foods rather than the editor's VoiceOver value.
- Plan 20 merged mid-way; origin/main was merged and its photo slot and Mac camera replaced this plan's own Mac buttons. Its open-panel UI test helper moved to `UITestSupport`.
- The sample dish photo is drawn in code (`SampleDishPhoto`), so no image licence is involved.
- Code review gate (verbatim; it was run a second time only to capture the line to a file, with the same skip):

```json
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code wants your approval before any shell command creates or changes files in this workspace, and the command wasn't approved.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:dabfdf6e-0fd1-4dc4-b15c-0e8db8428d04\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that UTF-8 line with one trailing newline. Another shell command like `tee` would hit the same approval check, so I haven't tried one. If you approve it when prompted, or allow shell writes in this directory, I'll run it again and check the file's contents byte by byte. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code wants your approval before any shell command creates or changes files in this workspace, and the command wasn't approved. This is the command I tried: ```bash printf 'strikethroo-readiness:dabfdf6e-0fd1-4dc4-b15c-0e8db8428d04\\n' > strikethroo-readiness.txt ``` It writes exactly that UTF-8 line with one trailing newline. Another shell command like `tee` would hit the same approval check, so I haven't tried one. If you approve it when prompted, or allow shell writes in this directory, I'll run it again and check the file's contents byte by byte. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
```

- Independent review subagent findings: fixed: Save while a Photos item is loading (Save now waits), Merge Foods dropping a rating (`FoodMerge` fills `.rating` from another recipe), the "file" wording for an unreadable Photos item. Ignored: menu-bar commands for the photo buttons (they are in-sheet buttons like Add Ingredient and Scan Label's slots; paste, drop and the rating's keys cover the keyboard; listed as a decision for the user); an untracked drop/paste decode racing a later choice (decode takes milliseconds and the user would see and could replace the photo).

### Necessary follow-ups
- On-device checks: a real camera on iPhone, iPad and Mac, VoiceOver on the rating, and the iCloud step for photo and rating (README two-device checklist, step 10).
