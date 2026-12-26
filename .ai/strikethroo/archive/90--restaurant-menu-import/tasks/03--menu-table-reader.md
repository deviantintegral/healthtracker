---
id: 3
group: "core-rules"
dependencies: [2]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - text-processing
complexity_score: 6
complexity_notes: "One algorithm in one skill with fixture-defined acceptance; splitting the matcher from the reader would only add a hop, because header detection calls the matcher."
execution_profile: "standard-implementation"
---
# Table reading and column matching

## Objective
Turn a `MenuDocument`'s positioned text into raw tables by fixed rules: find header rows, work out each column's role, assign numbers to columns by position, and separate item rows from section headings. This is the core of the import and must be tested on Linux against the fixtures.

## Skills Required
Swift (Foundation only) text and geometry processing, with Swift Testing.

## Acceptance Criteria
- [x] `MenuColumnMatcher.role(forHeader:)` in `RestaurantMenus/` maps a header's text to a `MenuColumnRole`, building on `NutrientNameMatcher` and the label scanner's unit rules: "Calories" and "Energy (kcal)" give `.nutrient(.energy)`; "Total Fat (g)", "Lipides" give `.nutrient(.totalFat)`; "Sat. Fat", "Saturated", "Saturés" give `.nutrient(.saturatedFat)`; "Carbs", "Carbohydrates", "Glucides" give `.nutrient(.totalCarbohydrate)`; "Fibre", "Fiber", "Fibres" give `.nutrient(.dietaryFiber)`; "Sodium (mg)" gives `.nutrient(.sodium)`; "Serving Size (g)", "Portion (g)", "Weight" give `.servingSize`; any header containing "%" with "DV", "Daily Value" or "VQ" gives `.percentDailyValue`; "Smart Pts", "Roughage (g)", "Contains Egg" and empty text give `.notUsed`.
- [x] The matcher also returns the unit a header states ("(mg)", "(g)", "kJ"), so a value can be converted to the nutrient's own unit; a column with no stated unit is taken to be in the nutrient's own unit, and energy in kJ is converted to kcal with the label scanner's rule.
- [x] `MenuTableReader.tables(in:)` returns `[MenuRawTable]`. A raw table has `columns` (each with its joined `headerText`, its x range and its matched role) and `rows` in reading order, each either `.heading(text)` or `.item(name:cells:indented:)` where `cells` has one optional string per column.
- [x] Runs are grouped into lines by vertical overlap; a header row is a line (or two or three stacked lines) where at least three cells match nutrient roles; stacked header lines are joined top to bottom per column, and a header split by a hyphen at a line end ("CHOLES-" over "TEROL") is rejoined without the hyphen.
- [x] A header row repeated on a later page continues the same table when its roles are in the same order, and starts a new table when they differ. A number is assigned to the column whose x range it overlaps most (right-aligned numbers under a wider header still land in that column).
- [x] A text-only line between item rows is a section heading; a text-only line directly above or below an item row, in the name column and within one line height of it, is the wrapped part of that item's name and is joined with a space; an item whose name starts to the right of the other names in its table is marked `indented`.
- [x] For each PDF-style fixture (`standard-en`, `reordered-fr`, `no-serving-allergens`), the reader finds exactly one table with the documented columns and roles, the documented number of item rows and headings, and the `<1` cell, the wrapped names and the indented sub-rows as the fixture README describes. `no-nutrition` gives no table.
- [x] `cd Packages/HealthCore && swift test` passes with no new warnings; the new tests are in `Tests/HealthCoreTests/MenuTableReaderTests.swift`.
- [x] Read the plan's "Stage 1 Findings" and "Decisions After Stage 1" first. Rotated headers: a header cell may be one or more runs whose boxes are taller than they are wide (text rotated 90 degrees), sitting above the first data row; runs that share a column are joined in reading order (for text reading bottom to top, the left line comes first) and matched like any header, including a split word ("CHOLES-" / "TEROL").
- [x] A row of units directly under the header row ("(g)", "(mg)", "g", "mg", "kcal") is read as each column's unit and is not an item row or a heading.
- [x] A number is assigned to a column by position without assuming alignment: it works when numbers are centred under the header, left-aligned with it, or right-aligned (each is used by a real file).
- [x] A new fixture `rotated-headers` is added to `make-fixtures.py` (about 15 items; every header rotated 90 degrees, two of them on two rotated lines; a units row under the headers; numbers centred in their columns; a cover page with no table before the table page) with its page, PDF (rotate text with the text matrix, e.g. `0 1 -1 0 x y Tm`), positioned text (tall, narrow boxes for rotated runs) and expected items; the generator stays deterministic, the existing fixtures' files don't change, the README lists it, and the reader's tests cover it.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Foundation only. Public API with doc comments that say why a rule exists.
- Reuse, don't duplicate: `NutrientNameMatcher.match(_:)` (English and French names), `LabelNormalizer`, `LabelUnit` and `LabelNumber` in `Packages/HealthCore/Sources/HealthCore/LabelScanning/`. Read them first; extend `NutrientNameMatcher` only if a table header abbreviation ("Sat.", "Carbs", "Chol.") is genuinely a nutrient name it should know everywhere, otherwise keep table-only abbreviations in `MenuColumnMatcher`.
- The reader must not depend on run order in the input: sort by page, then y, then x.

## Input Dependencies
Task 2: the `RestaurantMenus` types and `Fixtures/RestaurantMenus/positioned/*.json`.

## Output Artifacts
`MenuColumnMatcher`, `MenuTableReader`, `MenuRawTable` for tasks 4, 9, 10, 11 and 13.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Suggested order of work: (1) lines: group runs whose vertical centres are within half the smaller run height; (2) cells: within a line, merge runs separated by less than about one space width into one cell; (3) header detection: for each line, match every cell with `MenuColumnMatcher`; where a line has at least three nutrient matches, look up to two lines above for cells that overlap a column horizontally and join them; (4) column x ranges: from the header cells, widened to the midpoints between neighbouring headers; the name column is everything left of the first data column; (5) rows: every later line until the next header or the end.
- A cell is "a number" if `LabelNumber` (or the label scanner's equivalent) reads it, including "<1", "0.5", "1,5", "1 200" and a trailing unit ("540 kcal", "12 g"). Cells such as "-", "–", "N/A", "tr", a check mark or a bullet are kept as their raw text; task 4 decides what they mean.
- An item row has a name and at least two numeric cells. A line with a name and fewer is a heading if it has none, otherwise still an item row (task 4 flags it).
- Tolerances should scale with the text height, not be fixed point values, because web pages and PDFs use different units.
- Out of scope here: nutrient lists (task 4), turning cells into values (task 4), any Apple framework.
- Test against the fixture files, not hand-built arrays, wherever a fixture covers the case; add small hand-built documents only for the cases no fixture has (a second table with a different column order on the same page, kJ energy).

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
