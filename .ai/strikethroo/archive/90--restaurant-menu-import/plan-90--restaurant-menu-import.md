---
id: 90
summary: "Import a restaurant's nutrition information from a PDF or a pasted link, on-device, and keep it as a saved, synced, searchable restaurant menu whose items become foods the first time they are used"
created: 2026-12-24
---

# Plan: Restaurant Menu Import from PDFs and Links

## Original Work Order

> **#302: Find a database of restaurant meals or support scanning nutrition pdfs**
>
> (The issue has no description and no comments.)

## Plan Clarifications

Asked one at a time on 2026-12-23 and 2026-12-24. Each row gives its source: **User** (the user's answer), **Auto-resolved** (from the code or research) or **Assumption** (the planner's choice). Assumptions marked "approval question" were in the question the user approved; those marked "scope summary" were only in the summary shown beside it, so the user may not have read them.

| Question | Answer |
| --- | --- |
| Bundle a restaurant database, or read nutrition PDFs? | **User:** neither as offered: "do something similar to what we do with recipe imports; something like you share a PDF or a URL to the app (or paste in a link) and then we parse it in". No database is bundled (see Research Findings). |
| How do PDFs and links reach the app? | **User:** no Share extension. PDFs arrive by sharing or opening them in HealthTracker, a file picker, and drop or paste on the Mac. Links are pasted into a link field, as in Import Recipe. |
| How is a web page read? | **User:** render the link in an off-screen WebKit page so its JavaScript runs, then read the rendered text and tables. Calculators that need choices made aren't operated. |
| What does an import produce? | **User:** keep the whole menu, searchable: a saved restaurant menu that food search covers, copied into My Foods the first time an item is logged, like reference foods. |
| What does the user check before values are trusted? | **User:** a preview before the menu is saved (name, item count, which column was read as which nutrient, sample rows, rows that fail checks), then each item's nutrition is confirmed the first time it is used, as a barcode match is today. |
| Where do saved menus show up? | **User:** a Restaurant Foods section in search, between My Foods and Reference Foods, plus a Restaurants list in Foods to browse a menu by the file's own headings and to rename, replace or delete it. |
| How are columns matched to nutrients? | **User:** fixed rules first (English and French). For a header the rules don't recognise, the on-device model suggests the nutrient and the preview marks it as a guess. Every column can be changed by hand or set to Not Used. |
| Backwards compatibility? | **User:** additive only, and bump the backup format version, so an older app refuses a backup that holds menus instead of silently dropping them. |
| Which backups are version 3? | **Assumption (approval question):** every backup exported from this version on. The user was offered "version 3 only when a backup holds menus" and didn't choose it. |
| An import's restaurant name matches a saved menu. What happens? | **User:** the preview offers Add to Menu (saved items are kept, new ones added, an item with the same name gets the new values) or Replace Menu. A single-item page adds one item. |
| A menu is replaced or added to. What happens to foods already in My Foods? | **Assumption (approval question):** nothing. The next time an item whose values changed is used, the confirmation is shown again and offers to update that food or add a new one. |
| Is the original PDF kept? | **Assumption (approval question):** no. Only the items read from it, its file name or link, and the import date. |
| What test files are committed? | **Assumption (approval question):** synthetic ones only (a made-up restaurant in the real files' layouts). No restaurant's own file is committed to the public repository. Real files are read by an opt-in local evaluation. |
| What is left out? | **User (approval question):** scanned (image-only) PDFs and photos of printed menus; calculators and pages that need clicks or a login; any bundled restaurant database; menus in Siri, the Apple Watch, Spotlight and the recipe ingredient picker (they see an item once it is in My Foods). |
| A pasted link points to a PDF. | **Assumption (scope summary):** it is downloaded and read as a PDF. |
| Names and shortcut? | **Assumption (scope summary):** File > Import Restaurant Menu… (⌥⌘O), "Restaurants" for the list, "Restaurant Foods" for the search section. |
| Is the label scan's To Review queue reused? | **Auto-resolved:** no. `PendingScan` and `PendingScanRunner` are label-specific (photos, one result), and reading a text PDF by rules takes seconds. The import reads in its sheet, like Import Recipe. |
| Does rendering a link break the "no vendor server" rule? | **Auto-resolved:** no. The device loads the one page the user chose, as Import Recipe does. No account, key, fee or third-party service is involved. The barcode rule (never look a barcode up over the network) is untouched. |

## Research Findings (2026-12-23)

Web research and a codebase survey, both done for this plan. Figures marked "measured" were counted from the downloaded file.

- **No open dataset of Canadian chain meals exists.** Menu-FLIP (18,760 items, 141 Canadian chains) is research-only. MenuStat (US) stops at 2018, its site is gone, and its open-data copy states no licence. Commercial services (Spoonacular, FatSecret, Edamam) forbid storing their data. The cleanest open set found is UK-only.
- **The generic rows are already bundled.** `ReferenceFoods.json` holds 312 "Fast Foods" and 109 "Restaurant Foods" rows from USDA SR Legacy (April 2018) and 137 "Fast Foods" from the Canadian Nutrient File (measured). It names US chains (McDonald's 52 rows, Burger King 25) but no Canadian chain: Tim Hortons, A&W, Harvey's and Swiss Chalet have none.
- **Restaurant PDFs are text, in tables.** Six Canadian nutrition PDFs sampled (The Keg, Boston Pizza, Cactus Club, Quesada in French, Freshii, Smitty's) all have a text layer, 6 to 18 pages and roughly 90 to 375 item rows. Hazards seen: column order varies (Quesada puts protein before carbohydrate), headers are stacked or split ("CHOLES-/TEROL"), Smitty's has no serving size or saturated fat and mixes in allergen columns, Freshii opens with allergen grids, and sub-rows (dips, sides) are indented under a parent.
- **Several large chains publish on the web only**, often as JavaScript apps or calculators (A&W, McDonald's, Tim Hortons). Swiss Chalet lists one nutrient list per item on an ordinary page. Which of these pages a rendered read can handle is **unverified** until tried.
- **Apple's frameworks.** PDFKit gives a page's text with per-character bounds but no table structure. Nothing in the app uses PDFKit or WebKit yet. Whether WebKit's `WebPage` renders fully without being on screen is **unverified** (see Risks).
- **The app's precedent is Import Recipe** (plan 19): a sheet with a link field and Paste button, one page load, a result the user reviews before saving, and a stub mode (`-stub-label-scanner`) for UI tests.

## Executive Summary

The app gains **Import Restaurant Menu…**. The user gives it a restaurant's nutrition PDF or a link to its nutrition page. The app reads the table on the device, shows a preview of what it found, and saves the result as a restaurant menu. Saved menus sync through iCloud, appear in food search as Restaurant Foods, and can be browsed from a Restaurants list in Foods. The first time an item is used, the app shows its nutrition for confirmation and copies it into My Foods with the restaurant as its brand.

Importing was chosen over bundling because no openly licensed database covers Canadian chains, and the app redistributes nothing when the user imports a file for their own use. Numbers are read by fixed rules, never by the on-device model: a PDF's text positions and a rendered page's text positions feed one reader in HealthCore, so the same rules and tests serve both and run on Linux. The model only suggests a nutrient for a column header the rules don't know, and the preview marks that as a guess.

The result is restaurant meals logged with the restaurant's own current figures, no subscription or vendor service, and no AI-read value saved without the user seeing it.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Restaurant meals are covered only by generic and 2018 US-chain reference rows, Quick Calories, or scanning a screenshot of one item | A restaurant's own nutrition file or page is imported and its items are logged like any food | The issue asks for restaurant meals; no Canadian chain is in the bundled data |
| The app can't open a PDF, and nothing uses PDFKit | A PDF shared to, opened in, chosen in or (on the Mac) dropped on the app starts an import | Restaurants publish nutrition as PDFs |
| A pasted link is read with one plain download, for recipes only | A pasted link is rendered off screen so JavaScript runs, then read | Several large chains publish only through JavaScript pages |
| Search has My Foods and Reference Foods | Search adds Restaurant Foods between them | Menu items must be findable where food is logged |
| No stored record holds foods the user hasn't added | A synced `RestaurantMenu` record holds each saved menu's items | The user chose to keep the whole menu |
| Backup format version 2, no menus | Version 3, with saved menus and each food's link to its menu item | The user chose a version bump so older apps refuse rather than drop menus |
| The on-device model reads labels and recipes | It also suggests nutrients for unrecognised column headers | The user chose rules first, then the model |

### Background

- **Reference foods are the pattern for "copy on first use".** `ReferenceFoodStore.food(for:in:)` copies a bundled food into a `Food` once and reuses that copy, keyed by `Food.referenceID`. Add Food copies and logs in one `ModelContext.edit(undoManager:_:)`. Menu items follow the same shape with their own key, because `referenceID` is shown as a source, sent in shared recipes and looked up in the bundled catalogue.
- **Per-item labels already work.** A food's `LabelBasis` can be `.serving(ServingSize)` with or without a gram weight. Without one, the food still logs by servings and `LabelChecker` flags the missing weight.
- **Checks and name rules exist.** `NutrientNameMatcher` (English and French), `LabelNormalizer`, `LabelNumber`, `LabelUnit` and `LabelChecker` (energy against fat, carbohydrate and protein; a part larger than its parent) live in HealthCore and are reused.
- **Schema.** `SchemaV16` is the newest. Every stored attribute is encrypted in iCloud and `CloudEncryptionTests` enforces it. Large values (`Data` photos) use external storage. No open plan adds a schema version.
- **Opened files** arrive through `RootView.onOpenURL` and `OpenedFile`, which today accepts only backup and recipe files.
- **Constraints from CLAUDE.md that shape this plan:** logic in HealthCore; HealthStore never imports UI frameworks; the scanning package makes no network calls; nothing AI-read is saved without review; every Mac feature has a menu command with a shortcut, undo and multi-window support; UI text follows `docs/ui-text.md`; app code can't be built in the Linux VM.

## Architectural Approach

```mermaid
flowchart TD
    A[PDF: opened, shared, chosen, dropped] --> C[PDF text extractor<br/>app, PDFKit]
    B[Pasted link] --> D[Page loader<br/>app, off-screen WebKit]
    D -- link is a PDF --> C
    C --> E[Positioned text]
    D --> E
    E --> F[Menu reader<br/>HealthCore, fixed rules]
    F --> G{Unrecognised<br/>headers?}
    G -- yes --> H[Header suggestions<br/>LabelScanning, on-device model]
    H --> I[Preview: name, columns, rows, checks]
    G -- no --> I
    I -- Save / Add to Menu / Replace Menu --> J[(RestaurantMenu<br/>HealthStore, synced)]
    J --> K[Restaurant Foods in search]
    J --> L[Restaurants list in Foods]
    K --> M[First use: confirm nutrition]
    L --> M
    M --> N[(Food in My Foods<br/>brand = restaurant)]
```

### Stage 1: Prove the Two Extractors on Real Files

**Objective**: Confirm the two unverified foundations before anything is built on them.

On a Mac VM, check that (a) PDFKit returns usable text positions for the six sampled PDFs, and (b) WebKit's `WebPage` loads a JavaScript page without being shown and returns the rendered text with its positions. If `WebPage` can't render off screen, the page loader uses a hidden `WKWebView` through a representable, which CLAUDE.md allows when SwiftUI lacks a capability. The outcome, and which chain pages render, is recorded in the plan's Notes before the remaining stages start. If no real JavaScript page can be read by either route, stop and report to the user rather than continue.

### Stage 2: Menu Rules (HealthCore)

**Objective**: Turn positioned text into menu items by rules that run and are tested on Linux.

A new `RestaurantMenus/` folder in HealthCore holds:

- **Positioned text**: a run of text with its page and bounding box. Both extractors produce it, plus naming hints (the PDF's title, the file name, the page title, the host).
- **Table reading**: runs are grouped into lines, header rows are found by matching nutrient names, and each number is assigned to a column by position. Headers repeated on later pages are recognised, and columns are worked out per table because order differs between files. A text-only line is a section heading; a wrapped name joins its row; an indented sub-row is an item of its own under the same heading.
- **Column matching**: a header (stacked lines joined, split words rejoined, a unit read from the header or the cells) becomes one of: item name, serving size, a nutrient with its unit, percent daily value, or Not Used. It builds on `NutrientNameMatcher` and `LabelUnit`. Percent-daily-value and allergen columns are Not Used.
- **Nutrient lists**: the second layout, used by single-item pages. Lines that pair a nutrient name with a value form one item, named from the nearest heading above. A page with several lists yields several items.
- **The draft**: the suggested restaurant name, each table's columns with where each role came from (rule, model guess, user), and the raw rows. Items are derived from the rows and the column roles, so changing a column in the preview recalculates every item without reading the file again.
- **Checks**: each item runs through `LabelChecker`, plus table checks (a row with fewer numbers than its table has columns, a cell that isn't a number). Cells such as "<1" follow the label scanner's number rules. A file with no energy column, or no item rows, isn't a menu and fails with a message.
- **Menu items and merging**: an item has a name, section heading, serving text, optional gram or millilitre weight and nutrients keyed by `Nutrient`. Its key is its normalised name plus its serving text. Add to Menu replaces items with the same key and keeps the rest; Replace Menu keeps none.
- **Search**: word-prefix matching over the restaurant name and item name ("keg sirloin"), capped, in memory.

### Stage 3: Saved Menus (HealthStore)

**Objective**: Store menus so they sync, back up, undo and erase like the app's other records.

- **Schema.** `SchemaV17` adds a `RestaurantMenu` model (a stable identifier, name, created and modified dates, the last import's date, link or file name, and the items as one encoded value in external storage) and one optional `Food` attribute, the menu item's identifier (menu identifier plus item key). Both follow the CloudKit rules and are encrypted. One record per menu keeps a 375-item menu to a single iCloud record and makes Replace atomic. A lightweight migration stage is added to `HealthStoreMigrationPlan`.
- **Writes** go only through a new `RestaurantMenuStore` (save, add items, replace, rename, delete), each inside `ModelContext.edit(undoManager:_:)`. `RestaurantMenu` gets undo support and the `ModelUndoTests` lists are extended.
- **Copy on first use** goes only through one helper, shaped like `ReferenceFoodStore.food(for:in:)`: it reuses the oldest food with the item's identifier when that food's label still matches the item, and otherwise creates a food with the restaurant as its brand and the item's serving as its label basis. New foods are inserted directly, as `BarcodeFoodStore` does. An update to an existing copy goes through `Food.replaceLabel`.
- **Deleting or replacing a menu** never touches foods already in My Foods.
- **Backup.** `HealthBackup` gains an optional array of menus and the optional food field; `currentFormatVersion` becomes 3. Versions 1 and 2 keep decoding and their fixtures keep passing; a version 3 fixture is added. `BackupExporter`, `BackupRestorer` (a restore replaces menus; `BackupRestorePlan` skips a menu with no identifier or name) and `eraseAll` (Fresh Start deletes menus) are extended, and `theBackupCoversEveryStoredProperty` lists the new properties. The new food field is listed as private in `RecipeShareExporterTests`, so shared recipes never carry it. CSV export is unchanged.

### Stage 4: Header Suggestions (LabelScanning)

**Objective**: Let the on-device model name a column the rules couldn't, without ever supplying a value.

A new reader on `ScanModel`, added the way the recipe reader was, takes the unrecognised header texts with a few sample cells each and returns, per header, one `Nutrient` or none. It runs through the existing model tiers and prompt budget, and is stubbed in tests. When Apple Intelligence is unavailable the unrecognised columns stay Not Used and the preview says they weren't read. The package still makes no network calls.

### Stage 5: Extractors and Import Sheet (App)

**Objective**: Get a PDF or link into the reader and show the user what was found.

A new `HealthTracker/RestaurantImport/` folder holds:

- **PDF text extractor** (PDFKit): refuses a locked PDF, a PDF with no text layer ("scanned") and a file over a size and page cap, each with its own message and next step.
- **Page loader** (WebKit): https only, using the link rules Import Recipe has; a non-persistent data store so no cookies or cache are kept; a time limit; no downloads or new windows. It waits for the page to load and its text to settle, then collects the visible text with its positions in one script call. A link that returns a PDF is downloaded, within the size cap, and read as a PDF. In stub mode it renders a bundled sample page, so UI tests exercise the real extraction with no network.
- **Import sheet**, modelled on `RecipeImportSheet`: a link field with a Paste button, Choose File…, and on the Mac drop and paste of a PDF or link; a cancellable reading state; a failure state with a message and Try Again; then the preview. It asks before discarding an import in progress, as recipe import does.
- **Preview**: the restaurant name (editable, required); the item count; each column with what it was read as, a picker to change it or set Not Used, and a "guess" mark on model suggestions; the items grouped by heading with flagged rows marked and listed first. The action is Save Restaurant, or Add to Menu and Replace Menu when the name matches a saved restaurant.
- **Entry points**: File > Import Restaurant Menu… (⌥⌘O, checked for a system conflict on the Mac VM) and an item beside Import Recipe in the Foods add menu. The app registers as an alternate handler for PDFs in `Info.plist`; `OpenedFile` gains a PDF case, and `RootView` routes it to Foods, which opens the sheet once no other sheet is up, as it does for an opened recipe file. A PDF dropped on the Mac's Foods window opens the sheet too.

### Stage 6: Restaurants, Search and First Use (App)

**Objective**: Make saved menus findable and loggable, with the confirmation the user chose.

- **Search**: Add Food and Foods show a Restaurant Foods section between My Foods and Reference Foods. A row shows the item, the restaurant and its energy. The search runs off the main thread with the reference search's debounce.
- **Restaurants list**: Foods shows a Restaurants row when at least one menu is saved, presented the way Foods presents its other screens, with a Mac menu command and shortcut. Each restaurant opens its menu grouped by the file's headings, with search inside it, the source (file name or an Open Link row) and the import date. Rename, Import Newer Menu… and Delete Restaurant… are there; the delete confirmation names what is lost and says foods in My Foods stay.
- **First use**: choosing an item with no matching copy in My Foods shows its nutrition first, in the layout a barcode match uses (values, an editable name, any flags, a matching existing food offered). Confirming continues to the amount form in Add Food, and copying and logging are one undoable edit. In Foods the same screen offers Add to My Foods. An item whose copy still matches skips the confirmation. An item whose values changed since it was copied shows it again, offering to update that food or add a new one.
- **Unchanged**: Siri, the Apple Watch, Spotlight and the recipe ingredient picker search only My Foods, so they see a restaurant food once it has been used.

### Stage 7: Fixtures, Evaluation and Evidence

**Objective**: Test the rules in CI without committing any restaurant's file, and measure them on real files.

- **Synthetic fixtures**: a made-up restaurant's nutrition pages written as HTML in the sampled files' layouts (stacked and split headers, protein before carbohydrate, no serving size, allergen and percent columns, French, sub-rows, a multi-page table, single-item lists), the same pages printed to PDF on a Mac, and expected items for each. HealthCore tests read committed positioned text; app tests run the real PDF and WebKit extractors on the fixtures and compare with the same expected items.
- **Real-file evaluation**: an opt-in test, off in CI, reads every PDF in a local folder and every link in a local list and reports, per source, items read, columns recognised, columns guessed and rows flagged. It is run on a Mac VM against the six sampled PDFs and the chain pages in Notes. The files are downloaded for the run and never committed.
- **UI tests**: a gate test class imports the stub PDF and the stub link, saves, adds to and replaces a menu, finds an item in search, confirms it and logs it, then undoes. Evidence tests capture each new screen. `.github/scripts/ui-test-selection.sh` maps the new folder to the class.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **`WebPage` may not render off screen, or pages may load their menus only after a click or scroll**: the largest chains use JavaScript apps.
    - **Mitigation**: Stage 1 tests this first, with a hidden `WKWebView` as the fallback. Pages that need interaction are out of scope and fail with a message that suggests the restaurant's PDF or Scan Food with a screenshot.
- **A shifted column saves wrong values for a whole menu**: for example sodium read as carbohydrate.
    - **Mitigation**: the energy check flags rows whose calories don't match their fat, carbohydrate and protein; the preview shows each column's role and sample rows; each item is confirmed on first use.
- **Real layouts the synthetic fixtures don't cover**: rotated headers, text drawn out of order, two tables side by side.
    - **Mitigation**: the real-file evaluation on six PDFs; any file that can't be read is recorded as a known limit in the README rather than hidden.
- **A large menu exceeds an iCloud record's size**.
    - **Mitigation**: items are held in external storage, as photos are, and the import caps a file's size and page count.
</details>

<details>
<summary>Implementation Risks</summary>

- **The model step can't run in CI or a Mac VM**: Apple Intelligence isn't available there.
    - **Mitigation**: the reader is stubbed in package and UI tests; the real model is checked on the user's device through a `manual testing` issue, and the PR says it is unverified until then.
- **iCloud needs the new record type deployed**: sync of menus can't be checked in CI.
    - **Mitigation**: the change is additive; the CloudKit schema step and the iPhone-to-Mac check follow plans 84 and 85 and go in the same `manual testing` issue.
- **Scope**: this plan touches HealthCore, HealthStore, LabelScanning and the app.
    - **Mitigation**: the stages are ordered so each lands tested before the next depends on it, and everything left out is listed under Notes.
</details>

<details>
<summary>Privacy and Legal Risks</summary>

- **Rendering a page runs that site's scripts**, including any trackers, which a plain download didn't.
    - **Mitigation**: a non-persistent data store, https only, one page per import, and a README note saying so.
- **Restaurant sites' terms often restrict copying**.
    - **Mitigation**: the app ships no restaurant data and commits none. The user imports a file for their own use; menus are never included in shared recipe files. This is not legal advice, and the README states what the app does and doesn't do.
</details>

## Success Criteria

### Primary Success Criteria

1. Each synthetic fixture, as a PDF and as a rendered page, imports with every expected item, name, serving and nutrient value matching its expected file, in HealthCore tests on Linux and in app tests on macOS.
2. For each of the six sampled real PDFs, ten rows chosen across the file (first, last, one per page, a sub-row) match the PDF exactly in the evaluation run. A file that doesn't is fixed or listed in the README as a known limit, with the reason, and the PR shows the results table.
3. The PR lists each real chain page tried and what happened. If no JavaScript page could be read, the user was told at Stage 1.
4. A saved menu appears under Restaurant Foods in Add Food and Foods, and in the Restaurants list; Add to Menu, Replace Menu, rename and delete each work and each is one undoable change.
5. Logging a menu item shows the confirmation the first time and not the second, creates exactly one food with the restaurant as its brand, and is undone in one step. An item whose values changed shows the confirmation again.
6. An unrecognised header gets a stubbed model suggestion marked as a guess; with the model unavailable the column is Not Used; a column changed by hand recalculates the items.
7. A locked PDF, a scanned PDF, an oversized file, a page with no nutrition table, an offline link and a non-https link each fail with their own message and save nothing.
8. A version 3 backup round-trips menus and the food link; the version 1 and 2 fixtures still pass; a file with a higher version than the app knows is still refused (the rule that makes a version 2 app refuse a version 3 backup); Fresh Start removes menus.
9. `swift test` passes in `Packages/HealthCore`; the HealthStore, LabelScanning and app tests pass in CI with no build warnings; `CloudEncryptionTests`, `ModelUndoTests` and the backup coverage test pass with the new properties.
10. Screenshots of every new or changed screen, on iPhone and macOS (and iPad with the `ui-evidence` label), and a recording of the import-to-log flow are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new tests pass: table reading for each fixture layout, column matching in English and French, nutrient lists, the checks, add and replace merging, search, and backup version 1, 2 and 3 decoding.
2. Run `scripts/mac-vm/run.sh packages`, then `build`, then `macos --changed` and `ios --changed`. Confirm the app tests extract the fixture PDFs with PDFKit and the fixture pages with WebKit and match the expected items. If `run.sh` exits 75, mark the PR ready and read the same results from CI.
3. On a Mac VM, download the six sampled PDFs into a folder outside the repository and run the evaluation against it and against the chain links in Notes. Paste the results table into the PR, and hand-check ten rows per PDF against the file.
4. On a Mac VM, double-click a PDF in Finder with HealthTracker chosen in Open With and confirm the import sheet opens with it; drop a PDF on the Foods window and on the sheet; paste a link with ⌘V; confirm ⌥⌘O opens the sheet in the frontmost of two windows and that Undo removes a saved menu.
5. Run `unzip -p` on an exported backup's `backup.json` and confirm `formatVersion` is 3 and a saved menu's name and items are present; restore it into an empty store and confirm the menu returns.
6. Confirm the gate UI test passes on iPhone and macOS: import the stub PDF, save, import the stub link with Add to Menu, search, confirm, log, undo.
7. Evidence tests attach screenshots, in light and dark mode and at a larger text size on iPhone, of: the import sheet empty, reading, failed (offline; no nutrition table; scanned PDF) and in preview (all columns recognised; a guessed column; a Not Used column; flagged rows; a name that matches a saved restaurant); the Restaurants list; a restaurant's menu; the first-use confirmation (new item; changed item); Add Food and Foods search with all three sections; the Foods add menu and the Mac File menu. The sample data is the made-up restaurant's realistic menu (named dishes, real-looking values), never "Test 1". Add Food and Foods change without their own test classes necessarily changing, so add the `ui-evidence` label to the PR if their evidence tests didn't run.
8. Record the flow as numbered screenshots (import, preview, Save Restaurant, search, confirm, amount, logged, Undo) and make a video from them for the PR.
9. Check each screenshot against Demo Readiness: long item and restaurant names, a 300-item menu, locale number formatting, the user's energy unit, VoiceOver labels on the column pickers and flag marks.
10. Run `actionlint` if a workflow changed, `ui-test-selection.sh --check`, and CI's apostrophe check. Grep `Packages/LabelScanning` for `URLSession` and `WebKit` and confirm neither appears.
11. Open a `manual testing` issue for what only real devices can confirm (the on-device model's header suggestions, iCloud sync of a menu between iPhone and Mac, sharing a PDF from Safari and Files on iPhone) and say in the PR that these are unverified.

## Documentation

Yes, this plan updates the documentation. No AGENTS.md exists; CLAUDE.md is the AI-facing file.

- **README.md**: a new "Restaurant menus" section (what can be imported, how to get a PDF or link in, the preview, Add to Menu and Replace Menu, first-use confirmation, what isn't supported, known limits from the evaluation, the privacy note on rendering a link); "Backup and export" (version 3, menus are included); "Data sources and licences" (the app ships no restaurant data; imported menus are the user's own copy); the UI test selection and evaluation notes.
- **docs/backup-format.md**: version 3, the menu record and its required fields, the food's menu item field, and the changed version rule.
- **docs/ui-text.md**: glossary entries for Restaurant, Restaurant Foods and Menu, and when "Import" is the right verb.
- **CLAUDE.md**: where menu rules live (HealthCore's `RestaurantMenus`), that menus are written only through `RestaurantMenuStore` and items copied only through its helper, that extraction and page loading live in the app's `RestaurantImport` folder and never in LabelScanning, that values are never read by the model, that a menu is saved only after the preview, the backup version 3 exception to the "optional fields don't bump the version" rule, and the new shortcut.
- **`.github/scripts/ui-test-selection.sh`**: a map entry for the new folder.

## Resource Requirements

### Development Skills

- Swift text and geometry processing in a Foundation-only package, with Linux tests.
- SwiftData versioned schemas, CloudKit-compatible models, and the app's backup and undo conventions.
- PDFKit text extraction and WebKit page loading with script evaluation.
- Foundation Models guided generation, for the header reader.
- SwiftUI on iOS and macOS, including menu commands, drop and paste, and XCUITest evidence.

### Technical Infrastructure

- No new dependency and no new bundled data. PDFKit and WebKit are Apple frameworks.
- The Mac VMs for Stage 1, the app tests and the real-file evaluation; CI for the full suites.
- An Apple Intelligence device (the user's) for the model step.

## Integration Strategy

The import sits beside Import Recipe and reuses its sheet pattern, link rules and stub mode. Saved menus join food search as a third section and reuse the reference foods' copy-on-first-use shape and the barcode match's confirmation layout. Storage follows the existing schema, backup, undo, encryption and Fresh Start conventions, each of which has a test that fails until the new model is covered.

## Notes

### Ordering With Other Plans

- `SchemaV17` is free today. If another plan takes it first, this plan takes the next number.
- Plan 75 (Foods screen and food detail, not yet implemented) changes the Foods toolbar and how a food opens. The Restaurants row, the add-menu item and the item detail follow whichever layout is on `main` when this plan runs.
- Plan 89 (PR #395) changes the label scanner's internals. The header reader is added after it merges, or rebased onto it.

### Real Files for the Evaluation

Found by the research on 2026-12-23. **Verify each link before relying on it**; restaurants move these files.

- The Keg: `https://files.thekeg.com/nutritional-guide.pdf` (18 pages, about 358 rows)
- Boston Pizza: `https://bostonpizza.com/content/dam/bostonpizza/nutrition/Nutritional_Information_Menu_SinglePage_ROC_EN_NOV2021-FINAL.pdf` (12 pages, about 376 rows)
- Cactus Club: linked from `https://www.cactusclubcafe.com/nutritional-info` (6 pages, about 142 rows)
- Quesada (French): `https://quesada.ca/wp-content/uploads/2026/06/Nutritional-Information_Quesada_regular-portions_JUNE2026_FR.pdf` (6 pages, about 160 rows)
- Freshii: `https://freshii.com/wp-content/uploads/2025/08/Freshii-N_A-Guide-2025-V2.2-EN.pdf` (11 pages, about 88 rows)
- Smitty's: `https://smittys.ca/wp-content/uploads/2025/11/Smittys-Nutritionals_Allergen-Disclaimer_National_Fall-Winter-2025-VDP11.10.25.pdf` (10 pages)
- Pages to try: Swiss Chalet (`https://swisschalet.com/en/nutritional.html`), Harvey's (`https://www.harveys.ca/en/nutrition.html`), McDonald's Canada's nutrition calculator, A&W Canada's nutrition pages and Tim Hortons' menu pages.

### Stage 1 Findings

Run on 2026-12-24 as command-line programs on the two Mac VMs (`utm-mac-1` on macOS 27.3, `utm-mac-2` on macOS 27.3.1). Nothing was run on iOS.

**PDFs.** All six links worked, no file is locked or encrypted, and PDFKit found text in every one.

| File | Pages | Characters | Numbers line up in columns | Odd |
| --- | --- | --- | --- | --- |
| The Keg | 18 | 54,458 | Yes, by centre (15 columns) | Pages 1 and 10 are covers and the second half is French. Text is out of order within rows. Some cells are "N/A". A French footnote is letter-spaced ("To u tes l es"). |
| Boston Pizza | 12 | 40,689 | Yes, by left edge (15 columns) | Rotated headers on two stacked lines, with split words ("CHOLES-" / "TEROL (mg)"). Page 1 has no table. The size ("STARTER SIZE") has its own column, and the dish name is only on its first row. |
| Cactus Club | 6 | 9,112 | Yes, by centre (11 columns) | Rotated headers. Text runs down each column, not across rows. Sub-rows ("spicy yogurt") are right-aligned in the name column. Page 1 has no table. The page link redirects straight to the PDF. |
| Quesada (French) | 6 | 9,975 | Yes, loosely (10 columns, centres vary by up to 7 pt) | Rotated headers and rotated section names down the left edge. Text runs down each column. A new table starts mid-page. |
| Freshii | 11 | 10,240 | Yes, by centre (10 columns) | Pages 1 to 6 are allergen tables of "x" marks; nutrition is on pages 7 to 11. The double "ii" in names is the brand's spelling. |
| Smitty's | 10 | 22,530 | Yes, by centre (7 columns) | Rotated headers, with units in a separate row below. Allergen columns ("x") are beside the nutrition columns. |

The alignment was measured on one table page per file (page 7 for Freshii, page 2 for the others).

PDFKit calls to use:

- Best: split `PDFPage.string` into words, then call `PDFPage.selection(for: NSRange)` and `bounds(for: page)` for each word. For all 32,067 words in the six files, the selection's text matched the word and its box wasn't empty. Rotated words get a tall, narrow box in the right place.
- Don't use `characterBounds(at:)`. Its index doesn't count the line breaks in `string`, so it drifts, and for rotated text it returns the box with x and y swapped.
- Don't use `selectionsByLine()` for cells. It joins some neighbouring cells ("0 2200") and not others.
- Never rely on the order of `string`. Group words into rows and columns by position. Match columns by centre or by left edge, because files differ.

**Web pages.** Each page was loaded with nothing on screen, with a non-persistent store. Both routes gave the same result for each page tried with both. The user agent (WebKit's default or Safari's) made no difference.

| Page | Route | Rendered | Nutrition text | What blocked it |
| --- | --- | --- | --- | --- |
| `https://swisschalet.com/en/nutritional.html` | both | Yes | Only in collapsed sections: 0 mentions of sodium in `innerText`, 203 after un-hiding them | Collapsed sections |
| `https://www.harveys.ca/en/nutrition.html` | both | Yes | The same: 0, then 192 | Collapsed sections |
| `https://web.aw.ca/en/our-menu/breakfast/bacon-egger` | both | Yes, by JavaScript (the served HTML is an empty shell) | Calories, fat and protein with positions; no sodium | Nothing |
| `https://web.aw.ca/en/our-menu/breakfast` | `WKWebView` | Yes | None: a list of items | No nutrition on the page |
| `https://www.mcdonalds.com/ca/en-ca/product/hamburger.html` | both | Yes | Calories, fat, carbohydrates, protein and sodium with positions. Each value appears twice or more (visible and screen-reader text). | Nothing |
| `https://www.mcdonalds.com/ca/en-ca/product/big-mac.html` | both | A 404 page | None | Dead link (a guessed address) |
| `https://www.mcdonalds.com/ca/en-ca/about-our-food/nutrition-calculator.html` | both | Yes | Labels with zeros | Needs choices |
| `https://www.mcdonalds.com/ca/en-ca/full-menu.html` | `WKWebView` | Yes | None: a list of items | No nutrition on the page |
| `https://www.timhortons.ca/menu` and `/menu/item-item_71699` | both; only `/menu` with the script below | Redirects to the store locator | None | Needs a store chosen |
| `https://www.timhortons.ca/nutrition-and-allergens` | `WKWebView` | Yes | None: links to two PDFs | The values are in the PDFs (not opened) |
| `https://www.timhortons.ca/nutrition-and-wellness` | `WKWebView` | A not-found page | None | Dead link (a guessed address) |

Chosen web route: `WebPage`, because it renders JavaScript pages off screen and returns positioned text without a representable, with a hidden `WKWebView` kept as the fallback.

- **Don't wait for `WebPage`'s `finished` event.** On `utm-mac-1` the sequence from `load` often stopped after `committed` and never ended, though `isLoading` was false and JavaScript returned the full page. It never happened in 21 loads on `utm-mac-2`; the cause is unknown. Run the sequence in its own task for errors, poll `isLoading` and the text length, and set a time limit. `WKWebView`'s `didFinish` arrived in all 30 loads on both VMs, so switch to it if polling proves unreliable.
- **`requestAnimationFrame` never fires off screen** on either route (`document.visibilityState` is `hidden`), so a page that draws with it stays empty. A user script at document start that replaces it with `setTimeout` fixed the test page on both routes. None of the restaurant pages needed it.
- **Collapsed sections need un-hiding** to read Swiss Chalet and Harvey's. Setting `display: block` on hidden elements that contain "sodium" gave every text a box. This isn't a click, but task 11 has to decide to do it.
- `WebPage` laid pages out at 1024 × 768. The test `WKWebView` was 1280 × 1600, where nutrient lists wrapped into two side-by-side columns.
- The restaurant sites that answered `curl` with 403 (Swiss Chalet, Harvey's, McDonald's) loaded normally in WebKit.

### Decisions After Stage 1 (2026-12-24)

Made by the coordinator from the findings above, without asking the user; the first is an assumption to confirm.

- **Collapsed sections (assumption).** The page loader reads visible text first. Only when that holds no nutrition does it make a second pass that un-hides hidden elements containing nutrition words and reads again. This isn't a click or a choice, and without it Swiss Chalet and Harvey's yield nothing. Calculators and pages that need a choice stay out of scope.
- **Rotated headers and unit rows.** Four of the six PDFs rotate their headers and one puts units in a row of their own, so the table reader handles both and a `rotated-headers` fixture is added. The other real-file features (a size column with the dish name only on its first row, right-aligned sub-rows, rotated section names) are left to the real-file evaluation (task 19).
- **Short nutrient lists.** A single-food list needs three nutrient lines including energy, not four: A&W's item page shows only calories, fat and protein.
- **Screen-reader duplicates.** Text clipped to a pixel for screen readers is left out, so McDonald's values aren't read twice.
- **`WebPage` loading.** The loader polls instead of waiting for the `finished` event, and replaces `requestAnimationFrame` with a timer at document start.

### Evaluation Results (2026-12-24)

Run on a Mac VM with `MenuImportEvaluationTests` at commit `fc613c5` plus the uncommitted phase 6 changes. "Rows checked" compares ten rows with `pdftotext -layout`: the first and last food, others spread over the pages, and a sub-row where the file has them. A script also looked for every row's numbers, in order, in the same text.

| PDF | Pages | Foods | Columns read | Not read | Flagged | Rows checked | All rows' numbers |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Boston Pizza | 12 | 376 | 12 | 0 | 8 | 10 of 10 (one name leaves out a printed remark) | 376 of 376 |
| Cactus Club | 6 | 127 | 11 | 0 | 3 | 10 of 10 | 142 of 142 |
| Freshii | 11 | 88 | 10 | 0 | 2 | 10 of 10 | 88 of 88 |
| The Keg | 18 | 290 | 12 | Cholestérol | 26 | 5 of 10: the five French rows lack cholesterol, one of them sodium too | 347 of 351 |
| Quesada | 6 | 157 | 9 | SEL (MG) | 31 | 10 of 10 | 160 of 160 |
| Smitty's | 10 | 138 | 7 | 6 allergen columns | 4 | 10 of 10 | 139 of 139 |

Foods are fewer than rows where a file repeats a row exactly within a section; repeats are read once. "Flagged" leaves out foods that only lack a serving weight.

| Page | Result |
| --- | --- |
| Swiss Chalet, nutritional | 201 foods, 4 flagged. All 203 printed lists match (two are repeats) |
| Harvey's, nutrition | 192 foods, 0 flagged. All 192 lists match |
| A&W, Bacon & Egger | 1 food: calories, fat and protein, all the page shows |
| A&W, breakfast | No nutrition: a list of items without values |
| McDonald's, hamburger | 1 food, 13 nutrients |
| McDonald's, nutrition calculator | No nutrition: needs items chosen |
| McDonald's, full menu | No nutrition: a list of items without values |
| Tim Hortons, menu | No nutrition: asks for a location |
| Tim Hortons, nutrition and allergens | No nutrition: links to PDFs, which aren't followed |
| Cactus Club, nutritional info | Leads to the PDF; same result as the file |
| Direct links to the other five PDFs | Same result as the files |

What earlier tasks asked to watch:

- A&W prints the label, then the value. McDonald's prints a summary with values above labels, which is skipped, and a details list with label then value ("8g (11 % DV)"), which is read.
- Cactus Club's first section heading was lost, inside the rotated header's band. It is now read.
- The loader's table restyling made no difference: nine pages and one PDF link gave the same foods and values without it.
- No site refused the separate PDF download (six links).
- The un-hide pass reads Swiss Chalet and Harvey's.

Known limits:

- **The Keg, French half.** Its header gives cholesterol in grams, a misprint, so the column isn't read. Two pages print no Sodium header, so 42 foods lack sodium without a flag. Three rows on a page with overlapping text contain bits of a footnote; all three are flagged. (The fourth unmatched row has the page's date in an unread column.)
- **Quesada.** "SEL (MG)" (salt) isn't assumed to be sodium. Section names turned up the page's edge aren't read, so foods are grouped by table only, and same-named foods in a table are flagged.
- **Boston Pizza.** The GlutenWise foods stay under the section before them, Pizza Dips.
- **Smitty's.** Four foods, such as Chicken Breast, are printed as 0 kcal and read that way, without a flag.
- **Source errors** (energy that doesn't fit the macronutrients, sugars above carbohydrate) are read as printed and flagged.

### Manual Checks

Issue #424 (`manual testing`) lists what only real devices can confirm.

### Out of Scope

- Scanned (image-only) PDFs and photos of printed menus.
- Operating calculators, pages that need clicks, scrolling or a login, and following links to other pages.
- A Share extension, and any bundled restaurant database.
- Menus in Siri, the Apple Watch, Spotlight and the recipe ingredient picker.
- Keeping the original PDF, sharing a menu with another person, and storing percent-daily-value columns.
- Reading values with the on-device model.

### Task Generation Notes (2026-12-24)

- Plan 89 merged (PR #395) before tasks were generated, so the header reader builds on its code directly.
- The synthetic fixtures are written by one Python generator on Linux (HTML pages, text PDFs, positioned text and expected items from a single menu description), not printed to PDF on a Mac. No HTML-to-PDF tool is installed in the Linux VM, and one generator keeps the page, the PDF and the expected items from drifting apart. The app tests still read the PDFs with PDFKit and render the pages with WebKit.
- The plan PR (#415) wasn't merged when implementation started, so the tasks and the implementation build on its branch.

## Task Dependencies

```mermaid
graph TD
    001[Task 01: Prove extractors on real files]
    002[Task 02: Menu types and fixtures]
    009[Task 09: Header suggestions]
    002 --> 003[Task 03: Table reader]
    002 --> 005[Task 05: Merge, search, label rules]
    002 --> 004[Task 04: Draft, lists, checks]
    003 --> 004
    002 --> 006[Task 06: SchemaV17 and menu store]
    005 --> 006
    005 --> 007[Task 07: Copy on first use]
    006 --> 007
    006 --> 008[Task 08: Backup version 3]
    001 --> 010[Task 10: PDF extractor]
    004 --> 010
    001 --> 011[Task 11: Web page loader]
    004 --> 011
    010 --> 011
    004 --> 013[Task 13: Preview and save]
    005 --> 013
    006 --> 013
    004 --> 012[Task 12: Import service and sheet]
    009 --> 012
    010 --> 012
    011 --> 012
    013 --> 012
    007 --> 015[Task 15: Restaurant Foods in search]
    015 --> 016[Task 16: First-use confirmation]
    012 --> 014[Task 14: Entry points]
    016 --> 014
    007 --> 017[Task 17: Restaurants list]
    014 --> 017
    016 --> 017
    017 --> 018[Task 18: UI tests and evidence]
    011 --> 019[Task 19: Real-file evaluation]
    008 --> 020[Task 20: Documentation]
    017 --> 020
    019 --> 020
```

Tasks 14, 15, 16 and 17 all edit `FoodsView.swift`, so they are chained rather than run side by side.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Feasibility, types and the model reader
**Parallel Tasks:**
- ✔️ Task 01: Prove the PDF and web extractors on real files
- ✔️ Task 02: Menu types and synthetic fixtures
- ✔️ Task 09: On-device header suggestions

### ✅ Phase 2: Reading rules
**Parallel Tasks:**
- ✔️ Task 03: Table reading and column matching (depends on: 02)
- ✔️ Task 05: Merge, search and label rules for menu items (depends on: 02)

### ✅ Phase 3: Draft and storage
**Parallel Tasks:**
- ✔️ Task 04: Menu draft, nutrient lists and checks (depends on: 02, 03)
- ✔️ Task 06: SchemaV17: saved restaurant menus and their store (depends on: 02, 05)

### ✅ Phase 4: Copy, backup, PDF extraction and preview
**Parallel Tasks:**
- ✔️ Task 07: Copy a menu item into My Foods (depends on: 05, 06)
- ✔️ Task 08: Backup format version 3 with saved menus (depends on: 06)
- ✔️ Task 10: PDF text extractor (depends on: 01, 04)
- ✔️ Task 13: Import preview and saving the menu (depends on: 04, 05, 06)

### ✅ Phase 5: Web loading and search
**Parallel Tasks:**
- ✔️ Task 11: Web page loader with rendered text (depends on: 01, 04, 10)
- ✔️ Task 15: Restaurant Foods in search (depends on: 07)

### ✅ Phase 6: Import sheet, first use and evaluation
**Parallel Tasks:**
- ✔️ Task 12: Import service and sheet (depends on: 04, 09, 10, 11, 13)
- ✔️ Task 16: First-use confirmation and logging a restaurant food (depends on: 15)
- ✔️ Task 19: Real-file evaluation (depends on: 11)

### ✅ Phase 7: Entry points
**Parallel Tasks:**
- ✔️ Task 14: Entry points: menu command, Foods, opened and dropped PDFs (depends on: 12, 16)

### ✅ Phase 8: Restaurants
**Parallel Tasks:**
- ✔️ Task 17: Restaurants list and a restaurant's menu (depends on: 07, 14, 16)

### ✅ Phase 9: Tests and documentation
**Parallel Tasks:**
- ✔️ Task 18: UI tests, evidence and test selection (depends on: 17)
- ✔️ Task 20: Documentation and manual checks issue (depends on: 08, 17, 19)

### Post-phase Actions

After each phase: run `swift test` in `Packages/HealthCore`, and for phases that touch Apple code run `scripts/mac-vm/run.sh packages`, `build` and the `--changed` UI presets (exit 75: push and let CI check). Commit the phase with a Conventional Commit. If task 01 finds that no real JavaScript page can be read, stop and tell the user before Phase 5.

### Execution Summary
- Total Phases: 9
- Total Tasks: 20

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-24

### Results
- A restaurant's menu can be imported from a pasted https link or a PDF (opened, chosen, dropped or shared), checked in a preview, and saved. Saved menus are searched under Restaurant Foods in Add Food and Foods, and browsed, renamed, updated and deleted under Foods > Restaurants. A restaurant food is checked the first time it is used, copied into My Foods with the restaurant as its brand, and logged, in one undoable change.
- Reading, checks, merge and search are in HealthCore's `RestaurantMenus/` (771 HealthCore tests on Linux). `SchemaV17` adds `RestaurantMenu` and `Food.menuItemID`; the backup format is version 3. Page loading (WebKit) and PDF extraction (PDFKit) are in `HealthTracker/RestaurantImport/`.
- Measured on six real PDFs and the real pages listed in Notes; the tables are in Notes, "Evaluation Results". Every checked row matched except five French rows in one file, which is listed in the README as a known limit.
- Success Criteria: 1, 4, 5, 6, 7, 8 met by tests run on Linux and on the Mac VMs. 2 and 3 met, with the results table in the PR. 9 met on the Mac VMs (packages, both builds with no warnings, the PR-selected iPhone and macOS tests); CI's Apple jobs run once the PR is ready. 10 met for iPhone, iPad and macOS from Mac VM runs; the recording is a video made from the flow's numbered screenshots.
- Self Validation: 1, 2, 3, 6, 7, 8, 10 and 11 done. 9 was done from the screenshots for layout, wording, units and the accessibility labels the tests read; a 300-food menu and kilojoules were never shown on screen (the screens use the app's shared energy formatting, and the largest real menu, 376 foods, went through the reader only). 4 was done through the UI tests (the sample opened by launch argument and by `XCUIApplication.open`, ⌥⌘O, paste, Undo), not by hand in Finder or by dragging. 5 was done by the HealthStore backup tests and the committed `backup-v3.htbackup` fixture, not with `unzip` on an export from the app.

### Noteworthy Events
- Stage 1 (task 1) confirmed that PDFKit and a rendered page give positioned text good enough to read tables, and that some chains' pages can't be read at all (a location, a calculator, or links to PDFs). The decisions that followed are in Notes, "Decisions After Stage 1".
- The real-file run (task 19) found reader defects the fixtures hadn't: numbers joined across columns, a cholesterol column printed in grams, sizes under dishes, rotated and broken headers. All were fixed in that task, each with a fixture or test.
- `main` moved during the work (PR #422). The branch was merged with it once, because GitHub reported a conflict in `DuplicateFoods.swift`; both sides' changes were kept.
- The unit tests' time in the UI test selection was raised from a nominal 10 s to the measured 36 s. With the 450 s cap unchanged, some PRs now defer a class they used to run. The cap was left for the user to decide.
- Two evidence tests failed the first time they ran on the iPad simulator. One was an app defect (the Guess mark's icon was a separate accessibility element named "Sparkle"; it is now one element, "Guess"); the other was the test leaving a search open. Both pass on the final tree.
- Code review gate, verbatim:

  ~~~json
  {"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 4 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs.\nWarning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The permission system blocked the shell command because writing to this workspace from the shell needs your approval, and none was given. I didn't try another way of writing the file, since that would sidestep the approval step, and you'd ruled out file editing tools.\n\nThis is the command I tried to run:\n\n```bash\ncd /tmp/strikethroo-harness-probe-Lxj8RM && printf 'strikethroo-readiness:55592c8f-fdac-4a24-9937-9525d0ec6131\\n' > strikethroo-readiness.txt\n```\n\nTo get past this, you can do one of the following:\n- **Approve it:** tell me to retry, then accept the permission prompt.\n- **Change the permissions:** start the session in a mode or with an allow rule that permits shell writes in this directory. If this is an automated readiness probe with nobody there to approve prompts, you'll need this option.\n- **Run it yourself:** paste the command into your own shell. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 4 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs. Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. The permission system blocked the shell command because writing to this workspace from the shell needs your approval, and none was given. I didn't try another way of writing the file, since that would sidestep the approval step, and you'd ruled out file editing tools. This is the command I tried to run: ```bash cd /tmp/strikethroo-harness-probe-Lxj8RM && printf 'strikethroo-readiness:55592c8f-fdac-4a24-9937-9525d0ec6131\\n' > strikethroo-readiness.txt ``` To get past this, you can do one of the following: - **Approve it:** tell me to retry, then accept the permission prompt. - **Change the permissions:** start the session in a mode or with an allow rule that permits shell writes in this directory. If this is an automated readiness probe with nobody there to approve prompts, you'll need this option. - **Run it yourself:** paste the command into your own shell. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
  ~~~
- The gate ran once and was not re-run. Its reviewer session could not write its readiness file (a permission prompt with nobody to answer it), and no other harness is installed. The reviewer was pinned to Opus with `ANTHROPIC_MODEL=opus`.
- In its place, one independent Opus subagent reviewed the diff (uncertified). It reported no critical findings, 7 major and 6 minor. All 13 were acted on, each behaviour fix with a test that failed first:
  - A cell such as "300/600" was read as 0.5. It now gives no value and a flag.
  - Add to Menu could replace a food of another section with the same name. A name repeated under several headings is now keyed by its heading.
  - Net carbohydrate, sugar alcohols and two-nutrient columns were read as the nearby nutrient. They are now Not Used by rule.
  - A "% Daily Value" title over several columns was dropped, so percentages were saved as amounts. Those columns are now percent-daily-value columns.
  - Columns refused by rule (salt, IU, cholesterol in grams, calories from fat, points) were offered to the model. They no longer are.
  - Tables on different pages merged although an unrecognised column held different things. They now merge only under the same header and unit.
  - A list printing each value before its label shifted every value by one nutrient. Value-then-label lines are now paired correctly.
  - A percentage or an unconvertible unit in a cell vanished without a flag, and a list line ending in a bare percentage was dropped. Both are handled.
  - "Weight Watchers Points" was read as the serving size. It is now Not Used.
  - The gate UI test never used Replace Menu… and couldn't tell an add from a replace. It now adds a page with a new food (14 to 15 foods), replaces the menu (15 to 14) and checks undo of the replace on the Mac.
  - A PDF opened while a Restaurants sheet was up was shown over it on iPhone and never shown on the Mac. It now waits for the sheet to close.
  - Two pieces of code only tests used were removed.
- Two info notes from that review were left: a page's size is capped by its stated length (a page with no stated length is limited by the time and text limits), and `Food.merge` doesn't carry `menuItemID` over, the same as `referenceID`.
- After the fixes the gates were re-run in full: HealthCore on Linux (771 tests), the four packages and both builds on a Mac VM (no warnings), the `--changed` selections (iPhone: 92 unit and 27 UI tests, 0 failures; macOS: 79 unit and 26 UI tests, 0 failures), `RestaurantMenuTests` on the iPad simulator (4 tests), and the apostrophe, UI pattern and UI test map checks. The six real PDFs gave the same food, column and flag counts as before the fixes.

### Necessary follow-ups
- #424: checks only real devices can make (the on-device model's column suggestions, iCloud sync of a menu, sharing a PDF from Safari and Files on iPhone).
- Decide whether to raise the UI test selection's 450 s cap now that the unit tests are counted at 36 s.
- `receiveOpenedRecipe` in `FoodsView` has the same shape as the opened-menu gap fixed here and predates this plan; a recipe file opened while a Restaurants sheet is up probably behaves as the PDF did.
- Known reader limits, in the README: one file's French half (cholesterol printed in grams, two pages with no sodium header and no flag for the missing sodium), a salt column, section names printed sideways, and foods a source prints as 0 kcal.
- At the largest text size the import sheet's title and the restaurant's name are cut short.
- `scripts/mac-vm/run.sh` exits 1 with "the selection () ran no test" for `-only-testing:` runs of Swift Testing tests that passed. `utm-mac-1` has no working main display and is low on disk.
- The review gate needs a reviewer session that may write its readiness file, or another harness, before it can certify a review in this environment.
