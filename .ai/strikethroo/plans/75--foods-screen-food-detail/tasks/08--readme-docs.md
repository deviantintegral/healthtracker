---
id: 8
group: "docs"
dependencies: [3, 4, 5]
status: "completed"
created: 2026-12-16
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README updates for Foods detail, Log… and search

## Objective
Bring README.md in line with plan 75 ("Documentation").

## Skills Required
Technical writing in the README's existing voice (Canadian English).

## Acceptance Criteria
- [ ] Line ~11 (inspector paragraph): the Foods inspector also shows a recipe's method and source and a food's notes, and has Log…; on iPhone a tap opens the same details.
- [ ] Recipes "Build" bullet: recipes open their details; Edit opens the recipe editor (replace "always open in the recipe editor").
- [ ] The Food menu sentence lists Log… with its final shortcut (⌘L, or the fallback task 3 recorded).
- [ ] "Foods toolbar's New Recipe" and "Import Recipe > From a Link or Photos… in the Foods toolbar" say the "+" menu on iPhone and iPad; Mac wording stays.
- [ ] Where README describes searching Foods for Reference Foods, it says search covers My Foods and Reference Foods in two sections.
- [ ] `grep -n "always open in the recipe editor" README.md` finds nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
README.md only (`docs/ui-text.md` is task 5's).

## Input Dependencies
Tasks 3, 4, 5 (final names and shortcut).

## Output Artifacts
Updated README.md.

## Implementation Notes
<details>
Use `grep -n "Foods toolbar\|inspector\|Reference Foods\|Food menu" README.md` to find each spot. Keep sentences short and match the surrounding style; don't restructure sections.
</details>
