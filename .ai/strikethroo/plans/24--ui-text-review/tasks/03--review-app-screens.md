---
id: 3
group: "review"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - ux-writing
  - swiftui
complexity_score: 6
complexity_notes: "Wide (many files) but copy-only and mechanical once the rules exist; split by area with task 4 to keep each half reviewable."
execution_profile: "docs-and-config"
---
# Review and apply text changes: logging and food screens

## Objective
Give every inventory row in the areas **Log, Add Food, Today, Foods, Recipes, Scanning (app side), Recipe Import, Inspector** a verdict against `docs/ui-text.md`, apply the changes in the Swift sources, and update every test that matches the old wording.

## Skills Required
ux-writing (apply written rules), swiftui (know which strings are display text vs identifiers/raw values).

## Acceptance Criteria
- [ ] Every row in those sections of `ui-text-inventory.md` has Verdict `keep`, `change` (with New text and the rule number) or `drop` (not copy: identifier, SF Symbol, format string, sample data). No empty verdicts in those sections.
- [ ] Changes applied in `HealthTracker/{Log,Today,Foods,Scanning,RecipeImport,Inspector}/` only (and `Packages/LabelScanning` user-visible text if any). Words only: no layout, behaviour, raw value, `accessibilityIdentifier`, `UserDefaults` key or stored text change.
- [ ] No `...` (three dots) in UI text in those files; Canadian spelling; one name per glossary concept; every icon-only `Button`/`Image` control has an accessibility label (adding a missing `.accessibilityLabel` or using `Label(_:systemImage:)` with `.labelStyle(.iconOnly)` is allowed: it's text, not layout).
- [ ] For every changed string: `grep -rn '<old text>' HealthTrackerUITests HealthTrackerTests Packages/*/Tests` found nothing, or the test was updated in the same change (prefer switching the test to an existing or new `accessibilityIdentifier` when it matched on visible text; adding an identifier is allowed).
- [ ] Problems that need a UI change (not words) are listed at the bottom of the inventory under "Issues to file" with a one-line description; do not change layout.
- [ ] Verification: `grep -rn '\.\.\."' HealthTracker/{Log,Today,Foods,Scanning,RecipeImport,Inspector}` prints nothing; `grep -rniE '"[^"]*(favorite|color|center)[^"]*"' HealthTracker/{Log,Today,Foods,Scanning,RecipeImport,Inspector} | grep -v -iE 'identifier|Color\(|\.color|systemImage'` prints nothing that is display text; `git diff --stat` lists only files under the allowed folders, the tests, and the inventory.

## Technical Requirements
Swift string literals inside SwiftUI calls, `String(localized:)`, `LocalizedStringKey`. Keep interpolation; never build a sentence from concatenated fragments (rule 14). The app can't be built on Linux: keep edits to literal text so the risk of a compile error is near zero; if you add an `.accessibilityLabel`, copy an existing pattern in the same file.

## Input Dependencies
Task 1: `docs/ui-text.md` (rules and glossary). Task 2: `ui-text-inventory.md` and `scripts/ui-strings.py`.

## Output Artifacts
Edited Swift sources and tests in the listed areas; verdicts in the inventory's sections for these areas; "Issues to file" list.

## Implementation Notes
<details>
- Task 4 edits the other sections of the same inventory file at the same time. Edit the inventory **only with the Edit tool** on rows in your own sections (never rewrite the whole file with Write), and re-read before each edit if an edit fails.
- Read `docs/ui-text.md` first. Read the plan's "Plan Clarifications" table: words only; raw values, identifiers, backup names and Siri phrases never change; reference food names/attributions, sample/seed data and stub-only buttons ("Use Sample Photos") are out of scope (verdict `drop` or `keep`).
- Be conservative: most strings are fine and stay `keep`. Change a string only when it breaks a numbered rule, and name the rule. Typical finds: "..." → "…", US spelling, Delete/Remove misuse, "common foods" vs the glossary term, long footers (rule 7), internal terms like "snapshot", "catalogue", "store", "sync" (rule 6), "tap"/"click" in shared code (rule 10), missing VoiceOver labels (rule 12), concatenated fragments (rule 14).
- Find tests that match text: `grep -rn '"Old Text"' HealthTrackerUITests`. Helpers like `select(section:title:)`, `pressToolbarButton(_:label:in:)`, `app.buttons["…"]`, `staticTexts["…"]`, `menuItems["…"]` match labels. On macOS, menu items are found by title. If a test finds a menu command by title, update the string in the test.
- `Text("…")` literals are `LocalizedStringKey`; a key change just changes the text (there is no String Catalog yet).
- When a string is a `Picker`/enum display name, change only the display mapping, never the `rawValue`.
- Keep the menu command titles in `HealthTracker/App/` (task 4's area) in step with any toolbar/button with the same action in your files: if you rename a button whose menu command task 4 owns, note it under "Cross-area" at the bottom of the inventory so the orchestrator reconciles it.
- Do not commit; the orchestrator commits per phase.
</details>
