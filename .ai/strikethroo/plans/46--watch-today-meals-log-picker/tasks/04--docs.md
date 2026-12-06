---
id: 4
group: "docs"
dependencies: [3]
status: "pending"
created: 2026-12-06
skills:
  - technical-writing
complexity_score: 2
execution_profile: "docs-and-config"
---
# README and CLAUDE.md for the watch's meals and search

## Objective
Document the new Today and Log screens and where the search messages live.

## Skills Required
technical-writing

## Acceptance Criteria
- [ ] README "Apple Watch" describes meals on Today, the + Log Food picker and search, and no longer lists "food search" as missing.
- [ ] CLAUDE.md's Apple Watch rules name the search request and reply in HealthCore's `Watch/` and `WatchSnapshotStore` as the answerer.
- [ ] `grep -n "food search" README.md` shows no "No … food search" sentence.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown.

## Input Dependencies
Task 3.

## Output Artifacts
Updated docs.

## Implementation Notes
<details>
Keep the house style: short, plain sentences.
</details>
