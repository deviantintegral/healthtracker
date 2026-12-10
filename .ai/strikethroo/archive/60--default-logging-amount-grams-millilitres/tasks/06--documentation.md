---
id: 6
group: "docs"
dependencies: [3, 4]
status: "completed"
created: 2026-12-09
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Update README, backup format, UI text glossary and CLAUDE.md

## Objective
Document the new default amounts, the presets, the serving and package kinds, and Siri's default when no amount is said.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] `README.md` "Recent and favourite foods" says:
  - the amount screen takes a number in g or ml, and uses servings only for sizes with no weight or volume;
  - it starts at the last amount, else the label's serving, else 100 g or 100 ml;
  - it has presets for the serving, the package and other sizes.
- [ ] `README.md`'s recipe "Log" bullet says recipes with a cooked weight log in grams, and recipes without one in servings.
- [ ] `README.md` "Siri and Shortcuts":
  - says that with no amount said, Siri logs the default the amount screen starts at;
  - revises "It never guesses an amount" so it's only claimed for a spoken amount that fits nothing, where Siri still asks;
  - revises the recipe example.
- [ ] The watch paragraph in `README.md` (about line 92) still matches task 2's behaviour.
- [ ] `docs/backup-format.md` "Serving sizes" documents the optional `kind` (`"serving"` or `"package"`), which is absent when a size is neither and in older files.
- [ ] `docs/ui-text.md` has glossary entries for "Serving" and "Package" as preset labels, unless they're already covered.
- [ ] `CLAUDE.md` has one line in the QuickLogging convention saying that the amount units, presets, conversion and default amount live in HealthCore's `AmountRules`, and screens only draw them.
- [ ] `git diff --stat` shows that this task changed only these files.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Follow each file's existing style: British spelling, sentence case and short sentences.

## Input Dependencies
Tasks 3 and 4, for the final behaviour and names.

## Output Artifacts
The updated documentation.

## Implementation Notes
<details>
<summary>Guidance</summary>

Before writing, read the final code (`AmountRules`, `EntryForm.swift` and `FoodForm.swift`) so the names and behaviour you describe match it. This task has no tests. Don't commit: the orchestrator commits.
</details>
