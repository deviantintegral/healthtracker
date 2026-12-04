---
id: 7
group: "docs"
dependencies: [4, 5]
status: "completed"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document Trends in README and CLAUDE.md

## Objective
Describe the Trends section, its rules and its commands.

## Skills Required
Technical writing.

## Acceptance Criteria
- [x] README overview lists five sections and mentions ⌘5 and ⌥⌘1–⌥⌘4.
- [x] README Data model gets a "Trends" paragraph: ranges, budget = goal + Active Energy, unlogged days excluded, today excluded from averages, the weight trend method, 4/4/9 macro shares, weights assigned to days in the device's time zone.
- [x] README CI section mentions the iPad screenshot step.
- [x] CLAUDE.md Conventions gains: chart and trend aggregation lives in HealthCore; views only draw.
- [x] `grep -n "Trends" README.md CLAUDE.md` shows the new text.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only.

## Input Dependencies
Tasks 4 and 5 (final behaviour).

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep the README's existing tone and structure; add, don't rewrite.
</details>
