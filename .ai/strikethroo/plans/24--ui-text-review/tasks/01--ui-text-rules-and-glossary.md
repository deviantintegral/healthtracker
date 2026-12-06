---
id: 1
group: "rules"
dependencies: []
status: "in-progress"
created: 2026-12-06
skills:
  - technical-writing
complexity_score: 3
execution_profile: "docs-and-config"
---
# Write the UI text rules and glossary

## Objective
Create `docs/ui-text.md` with the plan's 14 rules (each with one good and one bad example taken from the app) and a glossary that fixes one term per concept, and add one line to CLAUDE.md's Conventions pointing to it.

## Skills Required
technical-writing (UX writing, Apple HIG for text).

## Acceptance Criteria
- [ ] `docs/ui-text.md` exists, holds the 14 rules from the plan's "Rule set and glossary" section, each with a good and a bad example quoted from the app's real strings (a bad example may be a real string the review will change, or a plausible variant).
- [ ] The glossary has at least these rows, with the chosen term, the rejected alternative(s), and when to use it: Calories vs Energy (as the plan's **User** clarification says), Delete vs Remove, Reference Foods vs "common foods" (choose the term already used in the most prominent label; grep to decide), plus any other two-name concept found while grepping (e.g. Log vs Add, Entry vs Item, Food vs Item, Weight vs Body Weight, Health vs Apple Health).
- [ ] The glossary notes what never changes: raw values, identifiers, backup headers, Siri invocation phrases, Apple Health's own names ("Active Energy").
- [ ] CLAUDE.md gets exactly one new bullet in Conventions: follow `docs/ui-text.md` for any user-facing text.
- [ ] Verification: `grep -c '^[0-9]*\. \*\*' docs/ui-text.md` prints 14 (or the rules are otherwise clearly numbered 1–14), and `grep -n 'ui-text.md' CLAUDE.md` prints one line.

## Technical Requirements
Markdown only. Canadian English. Keep it short: rules plus glossary, roughly one screen of text per section. Follow the house style of `docs/backup-format.md` and CLAUDE.md (plain, short sentences).

## Input Dependencies
The plan file (`plan-24--ui-text-review.md`), sections "Plan Clarifications" and "Rule set and glossary".

## Output Artifacts
`docs/ui-text.md`; one CLAUDE.md line. Tasks 3 and 4 apply this glossary.

## Implementation Notes
<details>
- Grep for the glossary decisions, e.g. `grep -rn '"[^"]*\(Remove\|Delete\)[^"]*"' HealthTracker Packages/HealthIntents/Sources`, `grep -rni 'common foods\|reference food' HealthTracker`, `grep -rn '"[^"]*\(Energy\|Calories\)[^"]*"' HealthTracker`.
- Calories/Energy (User decision): "Calories" for the day's budget and totals (Today's Calories section, Trends' Calories card, Siri's Calories Left, "Calories Remaining"). "Energy" for the nutrient row on a food or amount where the unit may be kJ (EntryForm's Energy row, RecipeEditor, Settings' Energy unit picker). "Active Energy" stays (Apple Health's name).
- Delete removes data; Remove takes something out of a list without deleting it (e.g. an ingredient from a recipe, a favourite).
- Keep the glossary as a table: Term | Use for | Don't use.
- Add a short "Out of scope" note: reference food names and attributions, Credits.rtf, UI test seed data, log messages, identifiers.
- Put the CLAUDE.md line near the UI bullet ("UI is SwiftUI plus Apple frameworks…") under Conventions.
- Do not commit; the orchestrator commits per phase.
</details>
