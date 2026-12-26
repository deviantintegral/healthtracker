---
id: 2
group: "core-rules"
dependencies: []
status: "completed"
created: 2026-12-24
skills:
  - swift
  - python
complexity_score: 5
execution_profile: "standard-implementation"
---
# Menu types and synthetic fixtures

## Objective
Create the HealthCore types every later task shares (positioned text, a menu document, a menu item, column roles) and the synthetic fixtures of a made-up restaurant that all tests use: HTML pages, text PDFs, the positioned text of each, and the expected items.

## Skills Required
Swift (Foundation only, Codable) and Python 3 (a small generator script that writes HTML, minimal PDFs and JSON).

## Acceptance Criteria
- [x] New folder `Packages/HealthCore/Sources/HealthCore/RestaurantMenus/` holds public, `Sendable`, `Codable`, documented types: `PositionedText` (`text`, `page` zero-based, `x`, `y`, `width`, `height`; origin at the page's top-left, y grows downward), `MenuDocument` (`kind` `.pdf` or `.webPage`, `runs: [PositionedText]`, `hints: MenuNameHints` with optional `documentTitle`, `fileName`, `pageTitle`, `host`), `RestaurantMenuItem` (`key`, `name`, optional `section`, `servingText`, `servingGrams`, `servingMilliliters`, and `nutrients: [Nutrient: Double]` in each nutrient's own unit, `Nutrient.unit`) and `MenuColumnRole` (`.itemName`, `.servingSize`, `.nutrient(Nutrient)`, `.percentDailyValue`, `.notUsed`).
- [x] `RestaurantMenuItem` encodes `nutrients` as a JSON object keyed by `Nutrient` raw value (for example `{"energy": 540, "sodium": 950}`), the way stored food nutrients are keyed, and decoding ignores keys it doesn't know.
- [x] `RestaurantMenuItem.makeKey(name:servingText:)` returns the item's key: the name and serving text lower-cased, diacritics kept, runs of whitespace collapsed, joined with `|`.
- [x] `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/RestaurantMenus/` holds `make-fixtures.py`, a `README.md`, and its output: `pages/*.html`, `pdfs/*.pdf`, `positioned/*.json` (a `MenuDocument` each) and `expected/*.json` (an array of `RestaurantMenuItem` each, without `key`, or with it: say which in the README and keep to it).
- [x] The fixtures are a made-up restaurant, "Juniper Lane Grill", with realistic dish names and values (energy within 20 % of 4 x carbohydrate + 4 x protein + 9 x fat for every item). No real restaurant's name, dishes or figures are used.
- [x] Fixture set: `standard-en` (about 60 items in 6 headed sections over 3 PDF pages; header repeated on every page; stacked two-line headers; a split header "CHOLES-" over "TEROL"; columns Serving Size (g), Calories, Fat, Saturated Fat, Trans Fat, Cholesterol, Sodium, Carbohydrate, Fibre, Sugars, Protein, then Vitamin A and Vitamin C as % DV; four indented sub-rows such as dips under a parent; two wrapped two-line item names; one value written `<1`); `reordered-fr` (French headers, protein before carbohydrate, decimal commas, about 20 items); `no-serving-allergens` (no serving size or saturated fat column, three allergen mark columns, a "Smart Pts" column that is no nutrient at all, fibre under a header no rule should know, "Roughage (g)", about 20 items); `item-single` (one item as a vertical nutrient list under a heading); `item-lists` (three such lists on one page, each under its own heading); `no-nutrition` (an ordinary page with no nutrition values, expected `[]`).
- [x] `python3 make-fixtures.py` regenerates every file byte for byte (run it twice and `git status --short` shows no change), needs only the standard library, and `pdftotext -layout pdfs/standard-en.pdf - | head -40` shows the header and first rows as readable text.
- [x] A HealthCore test decodes every `positioned/*.json` and `expected/*.json` file and checks the counts above; `cd Packages/HealthCore && swift test` passes with no new warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Foundation only in HealthCore. The fixtures folder is already a SwiftPM resource of the test target (`resources: [.copy("Fixtures")]` in `Packages/HealthCore/Package.swift`); find how other tests load fixtures (`grep -rn "Fixtures" Packages/HealthCore/Tests/HealthCoreTests/*.swift | head`).
- The PDFs are written by hand in Python: PDF 1.4, one content stream per page, the base font Helvetica with `/WinAnsiEncoding` (it covers French accents), text placed with `BT /F1 size Tf x y Td (text) Tj ET`. Letter-size pages (612 x 792 points). No compression, a fixed `/CreationDate`, so output is deterministic.
- The generator lays out each table itself, so it knows each run's position: it writes the same layout to the PDF and to `positioned/*.json` (flip y so the origin is top-left). Estimate a run's width as 0.5 x font size x character count. Right-align numbers in their column, as real menus do.

## Input Dependencies
None.

## Output Artifacts
The `RestaurantMenus` types (tasks 3 to 13) and the fixture files (tasks 3, 4, 10, 11, 18).

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Look at how `Food` nutrient values are stored as JSON keyed by raw value (`grep -rn "Nutrient" Packages/HealthCore/Sources/HealthCore/Backup/HealthBackup.swift | head`, and `Packages/HealthStore/Sources/HealthStore/StoredJSON.swift`) and reuse that coding approach for `RestaurantMenuItem.nutrients` rather than inventing another.
- `positioned/*.json` for the web-style fixtures (`item-single`, `item-lists`, `no-nutrition`) is the generator's own plausible layout (one page, heading runs in a larger height, nutrient name at the left and value to its right on the same line). The HTML pages are what the app's WebKit test renders in task 11.
- HTML pages: plain, self-contained (no external resources, no scripts except in `standard-en.html`, which builds its table from an inline JSON array with a small inline script on `DOMContentLoaded`, so the WebKit path is proven to run JavaScript). Use real `<table>` markup for the tables and `<h2>` for section headings; the nutrient lists are `<dl>` or two-column `<div>` rows, not tables.
- Expected items: `name` as printed (a wrapped name joined with a space), `section` the heading above it, `servingText` as printed with its unit ("219 g") or null, `servingGrams` when the column is in grams, nutrients in `Nutrient.unit` units, `<1` as 0.5 following the label scanner's rule (check `LabelNumber` in `Packages/HealthCore/Sources/HealthCore/LabelScanning/` and match what it does for "<1"; if it does something else, follow it and say so in the README). Percent daily value and allergen columns produce no nutrient. The "Smart Pts" and "Roughage (g)" columns produce none either: the expected files hold what the fixed rules read, so `no-serving-allergens` has no fibre.
- README: what each fixture exercises, that the restaurant is made up, how to regenerate, and that real restaurant files are never committed.
- Keep the generator readable: one menu data structure per fixture, one function each for HTML, PDF, positioned JSON and expected JSON.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
