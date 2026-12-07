---
id: 40
summary: "Share a recipe, with its nested recipes and the user's own ingredient foods, as a file through the share sheet, and import a received recipe file after a review that reuses the recipient's matching foods"
created: 2026-12-05
---

# Plan: Share Recipes

## Original Work Order

> **#154: Support sharing recipes**
>
> Users should be able to share a recipe with another user to import.

(The issue has no other text and no comments.)

## Plan Clarifications

The plan was first written and refined in autonomous mode. The user answered its open question and made one further decision on 2026-12-05 (rows marked "User (2026-12-05)"). Every other row says where its answer came from.

| Question | Answer |
| --- | --- |
| How does a recipe get from one person to another? | Auto-resolved from the "no SaaS lock-in" memory note and README "Backup and export" ("Nothing goes to a server"): as a file, through the system share sheet (`ShareLink` with a `Transferable` file: AirDrop, Messages, Mail, Files, iCloud Drive). No server, account, link service or fee. iCloud sharing (CloudKit `CKShare`) is out: CloudKit is off in every build and there is no paid developer account (CLAUDE.md). |
| What is in the file? | Auto-resolved from the work order ("to import") and the recipe rules in CLAUDE.md: everything the recipient needs to rebuild the recipe without the sender's library. The recipe, every recipe nested in it (at any depth), and every food its ingredients use, each with its label, serving sizes and nutrients. An ingredient whose food the sender deleted keeps only its snapshot, as in a backup. |
| Which food fields are shared, and which stay private? | Assumption, kept minimal: shared are name, brand, label basis, serving sizes, nutrients, barcode, `referenceID`, and for recipes their servings, cooked weight, incomplete nutrients and ingredients (amount and label snapshot), plus a recipe's own photo (`thumbnailData`, the dish photo from plan 18). Not shared: notes (the user's free text), favourite, created and modified dates, logged entries, ingredient foods' product photos (they only add size), and plan 18's star rating (the sender's opinion; the recipient starts unrated). If plan 19 has landed, a recipe's method and source link are shared, since they are needed to cook it. |
| What does the file look like? | User (2026-12-05): the same zip container as plan 36's `.htbackup` (PR #173): a JSON entry plus photo files instead of base64. Assumption for the details, following plan 36's layout: a `recipe.json` entry (deflated) and a `photos/` folder of stored JPEG entries named after their record (`photos/food-3.jpg`), with each photo field holding its archive path, read and written by plan 36's HealthCore zip writer, reader and photo-path handling. If plan 36's final layout differs, this file follows it. `recipe.json` has its own marker, `"format": "healthtracker-recipe"`, `formatVersion` 1, the root recipe's `id`, and a `foods` array of the backup's own `HealthBackup.Food` records (with their `RecipeIngredient`s), written with the backup's date and key conventions. Reusing the records means a field added to foods for backups is available to sharing too, and `docs/backup-format.md` already documents them. A separate marker means a shared recipe can never be mistaken for a backup, which a restore would treat as the user's whole library. |
| What file type and name does it use? | Assumption, following plan 36: a new exported type, `ca.furrypaws.healthtracker.recipe`, conforming to `public.zip-archive` and `public.data`, with the extension `.htrecipe`, declared in `HealthTracker/Info.plist` next to plan 36's `ca.furrypaws.healthtracker.backup` and registered as a document type the app opens. The file is named after the recipe ("Lentil Soup.htrecipe", with characters files can't hold replaced). Declaring a type needs no entitlement, so it works with a free personal team. |
| Is the file JSON or a zip? | User (2026-12-05): a zip, the same container as plan 36's `.htbackup`, so photos are plain JPEG files rather than base64. Any unzip tool still shows readable JSON and viewable photos. The first recipe format version is already the zip, so there is no older JSON recipe format to keep reading. (Replaces the earlier assumption of a single JSON file.) |
| How does the app open `.htrecipe` and `.htbackup` files? | User (2026-12-05): plan 36 registers `.htbackup` as a document type that opens in the app, so the file-opening approach is shared. Assumption for the split: plan 36 adds the document-type declarations and one app-level open handler (`onOpenURL`, the iOS Inbox copy, security-scoped access, which window gets the file); this plan adds `.htrecipe` to the same declarations and a recipe route to that handler, which picks the route by the file's content (`recipe.json` or `backup.json` marker) rather than its extension. A `.htbackup` goes to plan 36's restore confirmation; a `.htrecipe` to the import review. |
| How are the recipient's existing foods reused on import? | User (2026-12-05): chose (A), the recommendation. Options were: (A) Exact matches are reused automatically (a reference food through `ReferenceFoodStore`, a barcoded food through the recipient's oldest food with that barcode, as a barcode scan already does). For every other food, the import review shows the best `DuplicateMatcher` suggestion, and the user picks "Use My Food" or "Add as New" for it; Add as New is selected by default. (B) Only exact matches are reused; every other food is added as new, and the user tidies up later with Merge Foods (⇧⌘M). The review lists foods but asks nothing. (C) Like A, but the suggestion is preselected, so one Import reuses every likely match. A was recommended because it never changes a recipe's nutrition without the user's choice, as the scan review never merges without one (CLAUDE.md), while saving the duplicate clean-up that B leaves. Always adding everything as new is not an option: CLAUDE.md makes `ReferenceFoodStore` the only way to copy a reference food, and it reuses an existing copy. |
| Are nested recipes matched against the recipient's recipes? | Auto-resolved from CLAUDE.md ("Recipes are never duplicate candidates"): no. Every recipe in the file is added as a new recipe. If the recipient already has a recipe with the same name, the review says so ("You already have a recipe named Tomato Sauce."), so a second import of the same file is noticed. Nothing is renamed or skipped. |
| When is a suggested match offered? | Assumption: only when every ingredient amount that uses the food converts against the recipient's food (`StaleIngredients.isStale` is false for each), for example a "1 cup" amount needs a "1 cup" serving or a weight. Otherwise the recipe couldn't be calculated, so the food is added as new and no suggestion is shown. |
| What if the reference food isn't in the recipient's catalogue? | Assumption: an older or newer app may bundle a different catalogue. If the recipient's catalogue has the `referenceID`, the food comes from `ReferenceFoodStore.food(for:in:)` (the recipient's copy, or a new copy of their catalogue's values). If not, or if that food's servings can't convert the recipe's amounts, the shared label is added as an ordinary food without a `referenceID`. Keeping the ID would make a reference copy outside `ReferenceFoodStore`, which CLAUDE.md forbids. The same amount check applies to a barcode match: if it fails, the food is added as new. (Refinement: tightened from "keeps the `referenceID`".) |
| Is the imported recipe's nutrition kept or recalculated? | Auto-resolved from CLAUDE.md ("Write recipes … only through `RecipeStore`"): recalculated. Nested recipes are saved first, innermost first, then the root, each through `RecipeStore.save` with drafts that point at the chosen foods, so reused foods' labels flow into the totals. An ingredient with no food (deleted at the sender) uses its snapshot, as an existing recipe's deleted ingredient does. |
| Does the user review an import, or is it saved at once? | Assumption: a review sheet first, then Import saves everything in one undoable change ("Import Recipe"). The sheet shows the recipe's name, servings and nutrition per serving, then each nested recipe and food with what will happen to it. Plan 19 opens imports in the recipe editor instead, but one editor can't hold nested recipes, and nothing here is AI output that needs correcting. After import the recipe opens like any other, so it can be edited. |
| What does an unreadable file do? | Auto-resolved from `HealthBackupCodec`'s rules: the whole file is refused with a plain message, and nothing is imported. Reasons: not a zip or not a recipe file; damaged (the root recipe, a required field from the backup's table, or an ingredient's food missing from the file; a recipe that contains itself, checked with `RecipeGraph`); or a newer `formatVersion` ("This recipe was shared from a newer version of HealthTracker. Update the app to import it."). A partial recipe would have wrong nutrition, so a damaged file is never imported in part. A backup opened as a recipe gets "This is a HealthTracker backup. To use it, choose Restore from Backup…", and a recipe file picked in Restore from Backup gets the reverse message. |
| Where are Share and Import? | Assumption, following existing patterns and CLAUDE.md's "Mac-assed" rule. **Share**: "Share…" in a recipe's context menu in Foods (iOS and Mac), and a Share button in the recipe editor's toolbar for a saved recipe with no unsaved changes; on the Mac also File > Share Recipe…, enabled when one recipe is selected in Foods, as a share submenu. **Import**: opening a `.htrecipe` file from Files, Messages, Mail, AirDrop or the Finder opens the review in the app; and File > Import Recipe File… (⌘O, free today) and an Import Recipe File… item in the Foods toolbar's menu use the file picker. If plan 19 lands first, its Import Recipe sheet gets a "Choose File…" row that opens the same picker. Shortcuts are checked against `NewItemCommands.swift`, `QuickLogCommands.swift` and other open plans when implemented. |
| Which window gets an opened file on the Mac? | Assumption: the frontmost window switches to Foods and shows the review. If no window is open, one opens. |
| Is backwards compatibility needed? | Auto-resolved from the backup rules in CLAUDE.md: this is new, so there is nothing to migrate. No schema change, no backup change, and stores are untouched. Going forward, recipe files follow the backup's version rules: optional fields don't bump `formatVersion`, every earlier version keeps importing (a committed fixture keeps it honest), and a newer version is refused. An older app version doesn't know the type and can't open the file, which is expected. |
| Does a new food field have to be decided for sharing? (refinement) | Auto-resolved, following `BackupTests.theBackupCoversEveryStoredProperty`: a test lists every `HealthBackup.Food` and `RecipeIngredient` field as shared or private, and fails when a field is added without a decision, so plans 18 and 19 (or later ones) can't leak a private field or drop one a recipient needs. |
| Can a recipe that needs fixing be shared? (refinement) | Assumption: no. Share is disabled, with the reason as its help text, while the recipe or a recipe nested in it has an ingredient whose amount no longer converts ("Check amount", `RecipeStore.staleIngredients`) or the stored recipes contain a loop (`RecipeStore.containsLoop`). Such a recipe's stored nutrition doesn't match its ingredients' labels, so the recipient's recalculation would fail or differ. Import validation refuses the same cases in a received file. |
| What happens to the received file on iOS? (refinement) | Auto-resolved from how iOS opens documents, and shared with plan 36's handler: with `LSSupportsOpeningDocumentsInPlace` NO, the system copies the file into the app's `Documents/Inbox`. The app reads it, then deletes the copy after Import or Cancel. On the Mac and with `fileImporter`, the file is read in place with security-scoped access and left alone. If plan 36 chose a different setting, this plan follows it. |
| Where does the code live? | Auto-resolved from CLAUDE.md: the file format, its codec, validation and import order in HealthCore (Foundation only, tested on Linux); building the file from a recipe and importing it in HealthStore (next to `BackupExporter` and `RecipeStore`), reusing the backup's food mapping; the type declaration, share and import UI in the app. |
| Does this overlap other plans? | Auto-resolved, see Notes: plan 18 (recipe photo and rating, PR #143), plan 19 (recipe import from links and photos, PR #144), plan 36 (zip backups, PR #173, required first), plan 31 (Foods inspector) and plan 23 (Add Food dialog, PR #147). |

## Executive Summary

Recipes live only in one person's library (or their own iCloud). This plan lets a user send a recipe to someone else, who can import it into their own HealthTracker. The sender chooses Share on a recipe; the app writes a small `.htrecipe` file and hands it to the system share sheet, so it goes by AirDrop, Messages, Mail or Files. There is no server, account or fee.

The file is complete on its own. It holds the recipe, every recipe nested in it, and every food its ingredients use, in the backup's documented records inside the same zip container as a `.htbackup` (photos as JPEG files), minus the sender's private fields (notes, favourites, logs, ratings). Opening it on the recipient's device shows a review: the recipe's nutrition, and for each food whether the recipient's own copy will be used or a new food added. Reference foods and barcoded foods match exactly; other foods get a duplicate suggestion the user can accept. Import then saves the foods and recipes through `RecipeStore`, recalculated against the foods actually used, as one undoable change.

The format logic and validation are Foundation-only HealthCore code, tested on Linux, built on plan 36's zip container and file-opening handler, so plan 36 lands first. The share and import UI are SwiftUI, verified only in CI and on a Mac. No schema or backup change is needed.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A recipe can't leave the user's library except inside a full backup, which replaces the recipient's data on restore. | Share… on a recipe writes a `.htrecipe` file and opens the share sheet. | #154. |
| The app opens no files from outside; it declares no document types. | The app declares and opens `.htrecipe` files from Files, Messages, Mail, AirDrop and the Finder, and File > Import Recipe File… (⌘O) picks one. | A recipient must be able to import what they receive. |
| — | An import review shows the recipe, nested recipes and foods, reuses exact matches, and offers duplicate suggestions; Import saves it all as one undoable change. | Complete recipes without duplicating foods the recipient has (Open row on matching). |
| Restore from Backup says only that a non-backup file isn't a backup. | A recipe file in Restore, or a backup in Import, gets a message pointing to the right command. | Both are HealthTracker zips, so a user can pick the wrong one. |

### Background

- A recipe is a `Food` with `recipeServings` set and ordered `RecipeIngredient` rows. Each row links to a food (another recipe, a reference copy, a barcoded food or a typed food) and keeps a snapshot of its label. `RecipeStore.save` is the only recipe write path; it copies reference foods through `ReferenceFoodStore`, checks loops with `RecipeGraph` and recalculates with `RecipeCalculator`. `RecipeIngredientDraft` has initialisers for a food, a reference food and an existing row, but none for a snapshot alone.
- `HealthBackup.Food` and `HealthBackup.RecipeIngredient` already encode every food and recipe field, with file-local `id`s and `foodID` links, and `HealthBackupCodec` already fixes the date and key conventions. `BackupExporter` maps models to records.
- `DuplicateMatcher` scores a `FoodMatchDescription` against foods (`Food.duplicateCandidates(for:in:)` in HealthStore); recipes are never candidates. `BarcodeFoodStore` reuses the user's oldest food with a barcode.
- Today backups use the plain JSON type through `fileExporter`/`fileImporter`, with no custom type, document type or `onOpenURL`. Plan 36 (PR #173), which lands first, changes that: `.htbackup` becomes a zip (`backup.json` plus `photos/`) read and written by a dependency-free HealthCore zip writer and reader on `Deflate`, declared in `HealthTracker/Info.plist`, and opened from Files and the Finder through an app-level handler.
- UI tests replace system panels with a temporary folder (`-ui-test-backups`), and `-seed-recipes YES` seeds foods and recipes.

## Architectural Approach

```mermaid
flowchart LR
    subgraph Sender
        R["Recipe in Foods"] --> X["RecipeShareExporter<br/>(HealthStore)"]
        X --> F["SharedRecipe<br/>(HealthCore codec)"]
        F --> S["ShareLink: .htrecipe file"]
    end
    S -->|"AirDrop, Messages, Mail, Files"| O
    subgraph Recipient
        O["Open file / Import Recipe File… ⌘O"] --> D["Decode and validate<br/>(HealthCore)"]
        D --> P["Import plan: exact matches,<br/>suggestions, new foods (HealthStore)"]
        P --> V["Import review sheet"]
        V -->|Import| W["Foods, then recipes innermost first,<br/>through RecipeStore, one undo"]
    end
```

### Shared Recipe Format (HealthCore)

**Objective**: A versioned, self-contained file format that can be tested on Linux and never confused with a backup.

- `SharedRecipe`: `format` (`"healthtracker-recipe"`), `formatVersion` (1), `exportedAt`, `appVersion`, `recipeID` (the root's `id`), and `foods` (`[HealthBackup.Food]`). `id`s are unique within the file only.
- `SharedRecipeCodec` writes a zip with plan 36's HealthCore zip writer: `recipe.json` (the backup's conventions: sorted, pretty-printed keys, millisecond UTC dates) and `photos/` entries, using the same photo-to-path handling as `HealthBackupCodec` rather than a copy. Decoding reads the zip with plan 36's reader (its bounds checks and CRC apply), then the JSON. It throws a small error enum: not a recipe file (with a distinct case when the zip holds `backup.json`), damaged, or newer version. A missing photo entry reads as no photo, as in a backup.
- Validation, as part of decoding: the file is under a fixed size cap (checked before parsing); the root exists and is a recipe; every food has the backup's required fields; every ingredient's `foodID`, when present, names a food in the file; ingredient amounts are above zero and convert against their food's label in the file; and the file's recipes contain no loop (`RecipeGraph`). Foods nothing in the recipe uses are ignored.
- A pure preview calculation: given, for each food, the label that will be used (the file's, or a reused food's), it computes every recipe's nutrition innermost first with `RecipeCalculator`, so the review can show the root's nutrition per serving before anything is written.
- An import order: the file's recipes sorted so each comes after every recipe it contains, ending with the root.
- A committed fixture, `shared-recipe-v1.htrecipe` (the codec's own output, so re-encoding reproduces its bytes, as plan 36's fixture does), with a recipe photo, a nested recipe, a reference food, a barcoded food and a deleted ingredient, keeps version 1 importable.

### Building the File (HealthStore)

**Objective**: Turn one recipe into a complete `SharedRecipe` without leaking private fields.

- `RecipeShareExporter` walks the recipe's ingredients depth-first, collecting each food once, and maps each with the same function `BackupExporter` uses, then clears the private fields (Plan Clarifications). Only recipes keep their photo. It refuses a recipe that needs fixing (stale ingredient or loop, see Plan Clarifications), and the UI disables Share for it.
- A test lists each `HealthBackup.Food` and `RecipeIngredient` field as shared or private and fails when one is unlisted.
- The app wraps the result in a `Transferable` (`FileRepresentation` with the exported type and a suggested name from the recipe), built when the share sheet asks for it.

### Importing (HealthStore)

**Objective**: Decide, then write, the recipient's copy, through the existing write paths.

- `RecipeShareImporter.plan(for:in:)` gives, for each food in the file: a reference match (the catalogue has the `referenceID`), a barcode match (the recipient has a food with the barcode), a suggestion (the best `DuplicateMatcher` candidate), or new. Every match, exact or suggested, needs the recipient's food to convert every amount that uses it; otherwise the food is new. Recipes, the root included, are always new, with a note when the recipient has a recipe of the same name.
- `RecipeShareImporter.import(_:choices:in:)` runs inside one `ModelContext.edit(undoManager:)` named "Import Recipe": it resolves reference foods through `ReferenceFoodStore.food(for:in:)`, inserts new plain foods, then saves each recipe in import order with `RecipeStore.save`, its drafts pointing at the chosen foods, earlier recipes, or (for an ingredient with no food) a snapshot draft. A new `RecipeIngredientDraft(snapshot:amount:)` initialiser covers that last case. If any save throws, the edit is rolled back and nothing is kept.
- The imported root recipe is returned so the app can select it in Foods.

### Share and Import UI (App)

**Objective**: Make both ends reachable from the places users already look, on iPhone, iPad and Mac.

- `HealthTracker/Info.plist` gains the `.htrecipe` exported type and document type next to plan 36's `.htbackup` entries, so the system offers HealthTracker for both. Plan 36's open handler gets a recipe route (Plan Clarifications); the Inbox copy, security-scoped access and window choice are its, not re-implemented here.
- **Share**: "Share…" (`ShareLink`) in a recipe's Foods context menu, a Share button in the recipe editor's toolbar for a saved, unchanged recipe, and File > Share Recipe… on the Mac. Plain foods have no Share item. A recipe that needs fixing shows Share disabled, with the reason.
- **Import**: File > Import Recipe File… (⌘O) and a Foods toolbar menu item open `fileImporter` for the recipe type; opening a file from outside does the same as picking it. Either shows the **import review sheet**:
  - the recipe's name, servings, nutrition per serving and photo;
  - "Recipes" (nested ones, with any same-name note) and "Foods", each row saying "Uses your food" (exact match), "Use My Food / Add as New" with the suggestion's name and the reason from `DuplicateReasons` (suggestion), or "New food";
  - Cancel and Import. After Import, Foods selects the new recipe; Edit > Undo removes everything the import added.
  - Error states use an alert with the codec's message.
- Restore from Backup's error for a recipe file, and Import's for a backup, name the right command.
- UI tests: under `-ui-test-backups`, Share writes the file to the temporary folder instead of opening the share sheet, and Import Recipe File… reads from it, so a test can share a seeded recipe and import it back.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Untrusted input**: a received file may be damaged, hand-edited or hostile (a loop, a dangling `foodID`, huge numbers).
    - **Mitigation**: HealthCore validates the whole file before anything is shown; `RecipeStore.save` re-checks loops and amounts; a failure rolls back the whole import. HealthCore tests cover each refusal.
- **A reused food changes the recipe's nutrition**: the recipient's copy of a reference or barcoded food may have been edited, so the totals differ from the sender's.
    - **Mitigation**: the review shows the nutrition per serving calculated from the foods that will be used, so the recipient sees it before importing. Suggested (non-exact) matches are only used when the user chooses them (Open row on matching).
- **Amounts that don't convert against a reused food** would make `RecipeStore.save` refuse the recipe.
    - **Mitigation**: a match is offered only when every amount using the food converts (`StaleIngredients.isStale`); otherwise the food is added as new.
- **Opening files on iOS and macOS**: document types, `onOpenURL` and multi-window routing are hard to test in CI, and the share sheet can't be driven by XCUITest.
    - **Mitigation**: UI tests cover the folder-based round trip; opening a file from Files and the Finder, and AirDrop between two devices, are checked by hand and listed as unverified in the PR if not done.
</details>

<details>
<summary>Implementation Risks</summary>

- **Plans 18 and 19 add recipe fields and change `RecipeStore.save` and the recipe editor** (PRs #143, #144).
    - **Mitigation**: the shared-or-private field test forces a decision for each new field; whichever lands second rebases and adds its field to the list. The editor's Share button is one toolbar item.
- **Depending on plan 36** (PR #173): the zip container, photo paths and open handler come from it, and its layout was still being settled when this plan was updated.
    - **Mitigation**: plan 40 starts only after plan 36 is merged, and reuses its code rather than copying it. If plan 36's final layout or handler differs from what is described here, this plan follows plan 36.
- **Menu and toolbar crowding**: Foods' toolbar already overflows into More on iPad (plan 10 notes).
    - **Mitigation**: Import Recipe File… goes in an existing toolbar menu rather than as a new button, and UI tests use the existing `pressToolbarButton` helper.
</details>

## Success Criteria

### Primary Success Criteria

1. Share… on a recipe produces a `.htrecipe` file that holds the recipe, every nested recipe, and every food its ingredients use, without notes, favourites, dates, logs or ratings.
2. Importing that file on a library without those foods recreates the recipe and nested recipes with the same nutrition per serving as the sender's (within rounding).
3. Importing it on a library that has the reference and barcoded foods reuses them (no duplicates), and a likely duplicate is offered and reused only when the user chooses it.
4. A damaged file, a file containing a loop, a backup, and a newer-version file are each refused with their message, and nothing is imported. Share is disabled for a recipe with a stale ingredient.
5. Import is one undoable change: Undo removes every food and recipe it added.
6. `swift test` passes in `Packages/HealthCore`, including codec, validation, ordering and fixture tests; HealthStore and UI tests pass in CI.
7. Screenshots of every new or changed screen below, on iPhone, iPad and macOS, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`, with a numbered-screenshot recording of the share-and-import flow.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`; confirm the new tests pass: round trip, each refusal case (not a zip, a zip holding `backup.json`, missing root, dangling `foodID`, loop, missing required field, newer version), import order for a three-level nesting, decoding the committed `shared-recipe-v1.htrecipe` fixture, and re-encoding it to the same bytes.
2. Run `unzip -l` and `unzip -t` on the fixture and confirm `recipe.json` and `photos/*.jpg` are listed and test OK; extract `recipe.json` and confirm its `format` is `"healthtracker-recipe"`, photo fields are `photos/…` paths, and it contains no `notes`, `isFavorite`, `createdAt`, `modifiedAt` or rating keys, and that only recipes have `thumbnail`. On the Mac VM, double-click both a `.htrecipe` and a `.htbackup` in Finder and confirm each opens its own sheet (import review, restore confirmation).
3. Push and confirm CI's HealthStore tests cover: exporter field list, import into an empty store (nutrition matches), import with an existing reference copy and barcoded food (reused, no new food), a suggestion accepted and declined, an amount that doesn't convert (no suggestion), and Undo after import.
4. UI tests (`-ui-testing -ui-test-backups YES -seed-recipes YES`) share a seeded nested recipe, delete it, import the file back, and confirm the recipe and its nested recipe return with the same per-serving energy; then Undo and confirm they are gone.
5. UI tests attach screenshots (XCUITest attachments in CI's `ui-media` artifact), on iPhone, iPad and macOS, in light and dark mode: the Foods context menu with Share…; the recipe editor toolbar with Share; the Mac File menu with Share Recipe… and Import Recipe File…; the import review with all foods new; with exact matches and a suggestion; with a same-name recipe note; the refused-file alert; Foods with the imported recipe selected.
6. Numbered screenshots record the flow (XCTest can't screen-record under `xcodebuild test`): Share → file written → Import Recipe File… → review → Import → recipe selected → Undo. Make a video from them for the PR.
7. Check each screenshot against Demo Readiness: long recipe and food names don't truncate badly, nutrition uses locale formatting, VoiceOver labels on the Use My Food / Add as New control.
8. On the Mac VM (`utm-mac-1`) or a real Mac, export a recipe to Finder and double-click the file to confirm the app opens the review; say in the PR what only a real device can confirm (AirDrop, Messages, opening from Files on iPhone).

## Documentation

- README.md, "Recipes": a **Share** bullet (Share…, File > Share Recipe…, what the file holds and leaves out, Import Recipe File… ⌘O, opening a received file, how foods are reused, one Undo).
- `docs/backup-format.md`: a "Shared recipe files" section describing the archive (the same container as a backup, with `recipe.json` instead of `backup.json`), the top level, that records are the backup's `Food` and `RecipeIngredient`, which fields are left out, validation and version rules.
- CLAUDE.md, Recipes rules: shared recipe files are built and read only through HealthCore's `SharedRecipe`/`SharedRecipeCodec` and HealthStore's `RecipeShareExporter`/`RecipeShareImporter`; adding a food field means listing it as shared or private (the test fails until you do); imports reuse foods only through `ReferenceFoodStore`, the barcode lookup, or the user's choice. No AGENTS.md exists.

## Resource Requirements

### Development Skills

Swift Codable and Foundation; SwiftData and the project's `RecipeStore` / `ModelContext.edit` undo pattern; SwiftUI `ShareLink`, `Transferable`, `fileImporter`, `onOpenURL`; Uniform Type Identifiers and Info.plist document types; XCUITest on iOS and macOS.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or `utm-mac-1`), `xcodegen`, Swift on Linux for HealthCore. No new dependencies and no network use.

## Integration Strategy

No schema or backup change. HealthCore gains the format and its tests; HealthStore gains the exporter and importer next to `BackupExporter` and `RecipeStore`, reusing their mapping and write paths; the app gains a type declaration in `HealthTracker/Info.plist` and a recipe route in plan 36's open handler, share and import entry points, and the review sheet. The backup restore's error message changes for recipe files only.

## Notes

### Ordering With Other Plans

- **Lands after:** plan 36 (zip backup archive, PR #173), **required** (User, 2026-12-05). This plan reuses its HealthCore zip writer and reader, its photo-path handling, its `Info.plist` type declarations and its open handler for files opened from Files and the Finder.
- **Lands before:** plan 24 (UI text review), recommended, so it reviews the new strings.
- **No required order (whichever lands second rebases):**
  - plan 18 (recipe photo and rating, PR #143): the recipe photo is shared and the rating is private; if plan 18 lands second, it lists its rating field as private in this plan's field test.
  - plan 19 (recipe import from links and photos, PR #144): its method and source link are shared; both plans add File menu import items (plan 19 ⌥⇧⌘N, this plan ⌘O). If plan 19 lands first, its Import Recipe sheet gets a Choose File… row for recipe files; otherwise plan 19 adds it.
  - plan 31 (Foods inspector): if it lands first, its recipe details get a Share button; otherwise plan 31 adds one.
  - plan 23 (Add Food dialog, PR #147): unrelated code, but both touch `FoodsView`.

### Out of Scope

Sharing plain foods, several recipes at once, or a meal; a readable text or PDF version for people without the app; links or hosted pages; live or synced sharing (CloudKit sharing); updating a previously imported recipe from a newer file.

## Change Log

- 2026-12-05: Created in autonomous mode from #154. One Open row (food matching on import).
- 2026-12-05: Refined (autonomous baseline review). Found and fixed: a received reference food was kept with its `referenceID` outside `ReferenceFoodStore` (now an ordinary food); stale-ingredient and looped recipes would fail on import (Share disabled, import refuses them); exact matches now also need amounts to convert; added the iOS Inbox handling, a file size cap, and the pure preview calculation the review needs; the root recipe gets the same-name note too; fixed a garbled Self Validation step.
- 2026-12-05: Applied the user's answers. Food reuse on import: (A). New decision: `.htrecipe` uses plan 36's zip container (a `recipe.json` entry plus `photos/` JPEGs, no base64), and shares plan 36's document-type declarations and open handler for `.htbackup`. Plan 36 is now a required predecessor. Updated the format, UI, risks, validation, docs and ordering to match; no Open rows remain.
- 2026-12-05: Refined again (autonomous). Opened files are routed by content rather than extension, so a renamed file still reaches the right sheet; the fixture is now the codec's own output and doubles as a writer check, as in plan 36; added a Finder check for both file types.

## Task Dependencies

```mermaid
graph TD
    001[Task 1: SharedRecipe format] --> 002[Task 2: RecipeShareExporter]
    001 --> 003[Task 3: RecipeShareImporter]
    002 --> 003
    002 --> 004[Task 4: Share UI]
    003 --> 005[Task 5: Import UI and review]
    004 --> 005
    005 --> 006[Task 6: UI tests]
    005 --> 007[Task 7: Documentation]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: File format
**Parallel Tasks:**
- ✔️ Task 1: SharedRecipe format, codec and validation in HealthCore

### ✅ Phase 2: Exporter
**Parallel Tasks:**
- ✔️ Task 2: RecipeShareExporter in HealthStore (depends on: 1)

### ✅ Phase 3: Importer and Share UI
**Parallel Tasks:**
- ✔️ Task 3: RecipeShareImporter in HealthStore (depends on: 1, 2)
- ✔️ Task 4: Share a recipe from the app (depends on: 2)

### ✅ Phase 4: Import UI
**Parallel Tasks:**
- ✔️ Task 5: Import a recipe file and the import review sheet (depends on: 3, 4)

### ✅ Phase 5: Tests and documentation
**Parallel Tasks:**
- ✔️ Task 6: UI tests and screenshots (depends on: 5)
- ✔️ Task 7: Document recipe sharing (depends on: 5)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
Recipes can be shared as `.htrecipe` files and imported after a review. HealthCore has the format (`SharedRecipe`, `SharedRecipeCodec`), built on plan 36's zip container and the backup codec's JSON and photo-path code, with whole-file validation, the import order and a preview calculation. HealthStore has `RecipeShareExporter` (private fields left out, with a shared-or-private field test) and `RecipeShareImporter` (reference and barcode matches, user-chosen suggestions, new foods, one undoable edit that rolls back on failure). The app declares the type, adds Share… (Foods context menu, recipe editor, File > Share Recipe… on the Mac), File > Import Recipe File… (⌘O) and an Import menu in Foods' toolbar, routes opened files by content, and shows the import review. `RecipeSharingTests` covers the round trip and the refused-backup message on macOS and iOS. README, `docs/backup-format.md` and CLAUDE.md are updated. No schema or backup format change.

### Noteworthy Events
- Code review gate result (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}` (the gate always skips in this environment; the full line is in the agent transcript).
- Independent review by a fresh agent instead. Fixed: O(n²) walks and unbounded recursion on hostile files (index, recursion only into recipes, caps of 2,000 foods, 200 recipes, 500 ingredients); no total expansion cap on zip reads (`ZipArchive.read(_:maximumTotalSize:)`, names-only `entryNames` for sniffing opened files); nested recipes validated against their stored label rather than the calculated serving the import uses (now the calculated serving, plus a check that every preview calculation is valid and finite); unbounded or negative numbers and unchecked photos (bounds of 0 to 1,000,000; non-JPEG or over 1 MB photos dropped); an opened recipe not retained while waiting (now retained in `RootView.route`); a replaced failure message not releasing its file; a graph fetch per nested recipe in the share check (one fetch); a plain food's ingredients being followed; temporary share folders never deleted (older than a day removed). Not changed: new plain foods inserted directly rather than through `RecipeStore` (no recipe contains them yet; follows `BarcodeFoodStore`, now recorded in CLAUDE.md).
- Task 6 found and fixed app bugs: the review sheet used its own undo manager (Edit > Undo did nothing on the Mac), the recipe editor's toolbar Share never appeared in a Mac sheet (now a form section on macOS), and section identifiers hid row identifiers.
- The Foods toolbar's Import button became a plain menu (From a Link or Photos…, Import Recipe File…): a menu with a primary action lost that action in the iPhone toolbar's More submenu, breaking `RecipeImportTests` on iOS.

### Necessary follow-ups
- Check by hand on real devices: opening a `.htrecipe` from Files, Messages, Mail and AirDrop on iPhone and iPad, double-clicking one in Finder, and the share sheet and File > Share Recipe… submenu.
