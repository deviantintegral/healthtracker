---
id: 4
group: "docs"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - documentation
complexity_score: 1
execution_profile: "docs-and-config"
---
# Update the README

## Objective
Describe the Goal row's Set a Goal and the auto-saving goal.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] README's Today summary bullet says Set a Goal is on the Goal row when no goal is set.
- [ ] README's remaining-calories paragraph describes Set a Goal on the Goal row, "No goal" in Calories Remaining, and the goal saving when you finish editing it.
- [ ] `grep -n "asks you to set one" README.md` prints nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
README.md.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
Updated README.

## Implementation Notes
<details>
Keep the README's existing style: short, plain sentences.
</details>
