---
id: 1
group: "slot-rules"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swift-foundation
  - swift-testing
complexity_score: 3
---
# Slot assignment rules in HealthCore

## Objective
Move the rules for which scan slot (front or nutrition panel) a photo goes into out of `CaptureSheet` into a small HealthCore helper, generic over the image type, tested on Linux.

## Skills Required
Foundation-only Swift and Swift Testing.

## Acceptance Criteria
- [ ] A HealthCore type with: a photo from a slot's own button replaces that slot; a single dropped or pasted photo fills the empty slot, panel first (front when the panel is full); two photos at once, or one into an empty pair, are handed to a caller-supplied guess; swap; remove.
- [ ] `cd Packages/HealthCore && swift test` exits 0 and lists the new slot rule tests.

## Technical Requirements
Foundation only; no SwiftUI or CoreGraphics. `ImageImport.assign` keeps the OCR guess in the app.

## Input Dependencies
None.

## Output Artifacts
A HealthCore slot rules type and its tests, used by task 4.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom logic and edge cases (slot replacement, panel-first filling, guess for multiple images); skip trivial getters and framework behaviour.

Mirror today's Mac `add(_:)` semantics exactly so drop and paste behaviour doesn't change.
</details>
