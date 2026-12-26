---
id: 4
group: "core-rules"
dependencies: [2, 3]
status: "completed"
created: 2026-12-24
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Menu draft, nutrient lists and checks

## Objective
Build the import's result on top of the raw tables: read single-item nutrient lists, turn rows and column roles into `RestaurantMenuItem`s, keep them recalculable when a column's role changes, suggest the restaurant's name, flag suspect rows and refuse a document that isn't a menu.

## Skills Required
Swift (Foundation only) and Swift Testing.

## Acceptance Criteria
- [x] `MenuNutrientListReader.items(in:)` reads the list layout: at least four lines that each pair a nutrient name (matched with `NutrientNameMatcher`) with a value form one item, named from the nearest heading above (a run noticeably taller than the list's text, or the line directly above the list). `item-single` yields its one expected item and `item-lists` its three.
- [x] `MenuImportReader.read(_ document: MenuDocument) throws(MenuReadError) -> MenuDraft` uses `MenuTableReader` first and the list reader when no table is found. It throws `.noNutritionFound` when neither finds anything (`no-nutrition`) and `.noEnergyColumn` when tables exist but none has an energy column.
- [x] `MenuDraft` holds `suggestedName`, the tables (each column with its header text, role and `roleSource`: `.rule`, `.modelGuess` or `.user`; each raw row), any list items, and computed `items: [RestaurantMenuItem]`, `unrecognisedHeaders` (columns whose role is `.notUsed` by rule and whose cells are mostly numbers) and `flags` per item.
- [x] `setRole(_:table:column:source:)` changes one column's role and `items` reflects it at once without re-reading the document: on `no-serving-allergens`, setting the "Roughage (g)" column to `.nutrient(.dietaryFiber)` adds fibre to every item, and setting it back to `.notUsed` removes it; `unrecognisedHeaders` there is "Smart Pts" and "Roughage (g)", not the allergen mark columns.
- [x] Values: a cell's number is converted from the column's unit to the nutrient's own unit; `<1` follows the label scanner's rule; "-", "–", "N/A" and an empty cell give no value for that nutrient; a serving cell gives `servingText` as printed with its unit and `servingGrams` or `servingMilliliters` when the unit says so; an item with no serving column gets no serving text.
- [x] Each item's `section` is the last heading above it, and its `key` is `RestaurantMenuItem.makeKey`; a second item with the same key in one draft gets `#2` appended (then `#3`).
- [x] Checks: every item runs through `LabelChecker` with a per-serving basis, and its flags are kept; two table checks are added: a row with fewer numeric cells than half its table's nutrient columns, and a nutrient cell that is neither a number nor an accepted blank. An item with no energy value is flagged.
- [x] `suggestedName` is the first non-empty of: the document title unless it is a file-like or generic title ("Nutrition", "Untitled", ends in ".pdf"), the file name without extension with separators turned into spaces and words such as "nutrition", "nutritional", "guide", "information", "menu" and years removed, the page title up to its first separator (" | ", " - ", " – "), then the host without "www." and its top-level domain, capitalised.
- [x] For every fixture, `MenuImportReader.read` of `positioned/<name>.json` gives items equal to `expected/<name>.json` (names, sections, serving, every nutrient within 0.01); the test iterates over all files in `expected/` so later fixtures are covered automatically. `cd Packages/HealthCore && swift test` passes with no new warnings.
- [x] Read the plan's "Stage 1 Findings" and "Decisions After Stage 1" first. The nutrient list rule is three or more nutrient lines including energy (this replaces "at least four lines" above); add a small hand-built test for a three-line list (calories, fat, protein).
- [x] Every fixture in `expected/`, including `rotated-headers` added by task 3, passes the fixture comparison. Pages with no table (covers, allergen-only pages) contribute nothing and don't make the read fail when another page has a table.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Foundation only. Typed throws, as the codebase uses (`throws(RecipePageError)`).
- `MenuReadError` is plain cases with no sentences; the app (task 12) gives each its message. HealthCore holds user-facing sentences only where it already does (look at `LabelChecks` for the convention and follow it for flag text).
- Reuse `LabelChecker.check`, `LabelNormalizer` and `LabelNumber`; read how the scan review builds its input to `LabelChecker` and build the same from an item.

## Input Dependencies
Tasks 2 and 3: the types, the fixtures and `MenuTableReader`.

## Output Artifacts
`MenuImportReader`, `MenuDraft`, `MenuReadError`, item flags, for tasks 9, 10, 11, 12, 13 and 19.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Files: `RestaurantMenus/MenuNutrientListReader.swift`, `MenuDraft.swift`, `MenuImportReader.swift`, `MenuItemChecks.swift`; tests in `Tests/HealthCoreTests/MenuDraftTests.swift`.
- `MenuDraft` must be a value type that is cheap to copy and `Sendable`, because the preview edits it on the main actor and the reader runs off it. Keep the raw rows in the draft; compute `items` lazily or on mutation, whichever is simpler, but never by re-reading the document.
- `unrecognisedHeaders` is what task 9's model reader is asked about, with up to three sample cells per column. Expose `applySuggestion(_ nutrient: Nutrient?, forHeader:)` that sets the role with `.modelGuess` only when the column is still `.notUsed` by rule.
- If the fixture comparison fails because of the reader in task 3, fix the reader there (it is in the same package) and keep its tests passing.
- Indented sub-rows are items of their own in the same section; do not prefix the parent's name.
- Do not add a public way to construct items that bypasses the checks.

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
