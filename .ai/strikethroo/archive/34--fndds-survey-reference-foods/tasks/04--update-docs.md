---
id: 4
group: "docs"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - technical-writing
complexity_score: 2
---
# Update the README

## Objective
Credit FNDDS and describe it in the README's "Reference foods" and "Data sources and licences".

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] "Reference foods" gives the new count and size, mentions FNDDS dishes as eaten, and lists the "USDA Survey" tag.
- [ ] "Data sources and licences" lists Survey (FNDDS) under FoodData Central.
- [ ] `grep -n "USDA Survey" README.md` finds the tag.

## Technical Requirements
`README.md`. CLAUDE.md needs no rule change.

## Input Dependencies
Task 2's counts and size.

## Output Artifacts
Updated README.

## Implementation Notes
<details>
Keep the README's existing tone and structure; change only the reference foods text.
</details>
