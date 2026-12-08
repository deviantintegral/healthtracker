---
id: 1
group: "early-work"
dependencies: []
status: "completed"
created: 2026-12-07
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Early scan work rules in HealthCore

## Objective
Add HealthCore's `EarlyScanWork`, the pure rule for which early work a prepared label scan keeps, starts and drops as photos enter, leave or move between the Front and Panel slots, so the staleness rules are tested on Linux.

## Skills Required
Swift (Foundation-only), Swift Testing.

## Acceptance Criteria
- [ ] OCR is keyed to the photo: a photo that stays in either slot keeps its OCR; a photo that leaves both slots has its OCR stopped; a new photo starts OCR; the same photo in both slots reads once.
- [ ] The prompt-budget step is keyed to the slots: it starts once both slots are full, or at Read Label with one photo, and is dropped and restarted whenever either slot changes (including Swap).
- [ ] Cancel stops everything.
- [ ] `cd Packages/HealthCore && swift test --filter EarlyScanWork` passes on Linux.

## Technical Requirements
Generic over a `Hashable & Sendable` photo identity; no Apple frameworks.

## Input Dependencies
None.

## Output Artifacts
`Packages/HealthCore/Sources/HealthCore/LabelScanning/EarlyScanWork.swift` and its tests.

## Implementation Notes
<details>
`update(front:panel:)`, `readLabel()` and `cancel()` return a `Changes` value (OCR to start, OCR to stop, whether the budget is dropped or started). Write a few meaningful tests covering replace, remove, swap, unchanged and cancel; no tests for trivial accessors.
</details>
