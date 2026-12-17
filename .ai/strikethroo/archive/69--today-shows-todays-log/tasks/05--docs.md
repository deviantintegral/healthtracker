---
id: 5
group: "docs"
dependencies: [3]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# Update README, CLAUDE.md and the UI text glossary

## Objective
Describe the new Today, the goal tap, My Goals' order and the empty-meal header.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README's Today, empty meals, weight goal "Where it shows", Calories and My Goals paragraphs match the app.
- [ ] CLAUDE.md has one line on Today reusing `LogView`'s Today mode.
- [ ] `docs/ui-text.md` My Goals and Weight Goal entries are updated.
- [ ] `grep -n "Weight Goal row" README.md docs/ui-text.md` finds nothing.

## Technical Requirements
Markdown.

## Input Dependencies
Task 3.

## Output Artifacts
Docs.

## Implementation Notes
<details>Follow `docs/ui-text.md` style.</details>
