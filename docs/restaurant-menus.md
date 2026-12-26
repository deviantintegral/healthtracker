# Restaurant menus for developers

*Import Restaurant Menu…* turns a restaurant's nutrition PDF or web page into a saved menu. This page covers where the code is, how a document is read, the test fixtures, and how to measure the reader on real files.

For how to import a menu, and what the reader can't do, see [Restaurant menus](guide/restaurant-menus.md).

## Where the code is

| Where | What it holds |
| --- | --- |
| HealthCore's `RestaurantMenus/` | The rules: finding tables and nutrient lists in positioned text, what a column holds, the checks, merging, comparing and search. Tested on Linux. |
| HealthStore | `RestaurantMenuStore`, which writes menus, and `RestaurantFoodStore`, which copies a menu's food into the user's foods. The `RestaurantMenu` model arrived in `SchemaV17`. |
| `HealthTracker/RestaurantImport/` | Loading a page with WebKit, extracting a PDF's text with PDFKit, the import sheet and the preview. |
| `HealthTracker/Foods/` | The Restaurants list, a restaurant's menu, the *Restaurant Foods* search section and *Check Nutrition*. |
| `Packages/LabelScanning` | `MenuHeaderSuggester`, which asks the model about column headers. Nothing else of the import is there. |

Two rules shape all of it. Values are read by rules, never by the model. And a menu is saved only from the preview, after the user has checked it.

## How a menu is read

1. **Get the text and where it sits.** `MenuPDFExtractor` reads a PDF. `MenuPageLoader` renders a link's page off screen, over https only, and keeps no cookies or cache. It reads the visible text, and opens hidden sections that mention nutrition only when that text holds none. It never clicks, makes a choice or follows a link to another page. Both produce a `MenuDocument`.
2. **Read the foods.** `MenuImportReader` finds the tables, or nutrient lists when there is no table, and returns a `MenuDraft`. The draft keeps every row as printed, so changing what a column holds recalculates the foods without reading the document again.
3. **Ask about unknown columns.** See [Column suggestions](#column-suggestions).
4. **Show the preview.** `MenuPreview` lists the foods to check, then every food under its heading.

A food's `key` identifies it within its menu: its name and serving, plus its heading when the menu repeats both. *Add to Menu* merges by it.

### Column suggestions

A column whose header no rule knows, and whose cells are mostly numbers, goes to the on-device model with up to three of its cells. The model only names a nutrient. The preview marks the answer as a guess, and the user can change it.

A column that a rule refuses, such as salt or points, is never offered to the model.

A build with [Private Cloud Compute](label-scanning.md#private-cloud-compute) turned on (`HEALTHTRACKER_PCC`) may send those headers and cells to Apple's servers.

Suggestions have been tested only with a stub, so the real model's are **unverified**. `MenuHeaderEvaluationTests` measures them on an Apple silicon Mac with Apple Intelligence turned on:

```sh
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter MenuHeaderEvaluation
```

## Fixtures

The fixtures are the menus of an invented restaurant, in `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/RestaurantMenus/`. `make-fixtures.py` generates each one as a web page, a PDF, positioned text and the foods that should be read. Never edit the generated files by hand. The [fixtures README](../Packages/HealthCore/Tests/HealthCoreTests/Fixtures/RestaurantMenus/README.md) says what each one exercises.

HealthCore's tests read the positioned text on Linux. The app's unit tests read the PDFs with PDFKit and the pages with WebKit.

Never commit a real restaurant's file, dishes or figures.

### UI tests

`RestaurantMenuTests` covers importing and the restaurants screens. With `-stub-label-scanner YES`, a link renders a sample page instead of using the network. `-seed-restaurant-menu YES` starts with a saved menu, and `-open-menu sample` (with `-ui-test-backups YES`) opens a sample PDF at launch. After that, posting the Darwin notification `ca.furrypaws.healthtracker.uitest.open-menu` opens a file that is only named as a PDF. See [UI tests](ui-tests.md#launch-arguments).

## Measure the reader on real files

`HealthTrackerTests/MenuImportEvaluationTests.swift` reads the PDFs in a folder of yours, and the links in its `links.txt`. It prints a table, and writes that table and every food it read to the folder's `output/`, for you to compare with the source. It runs the fixed rules only, not the model. It never fails on a result, and CI doesn't run it.

The Mac app is sandboxed, so put the folder in the app's container. A relative path starts there:

```sh
TEST_RUNNER_MENU_IMPORT_EVALUATION=<folder> xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=macOS' -only-testing:HealthTrackerTests/MenuImportEvaluationTests \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""
```

The known problems on the [guide page](guide/restaurant-menus.md#limits) come from running it on a handful of Canadian restaurants' files and pages, on a Mac VM.

## Related

- [Restaurant menus](guide/restaurant-menus.md), for people using the app
- [Architecture](architecture.md)
- [Backup format](backup-format.md)
- [`AGENTS.md`](../AGENTS.md#restaurant-menus), for the rules a change must follow
