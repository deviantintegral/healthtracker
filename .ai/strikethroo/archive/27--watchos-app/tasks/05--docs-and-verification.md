---
id: 5
group: "docs"
dependencies: [3, 4]
status: "completed"
created: 2026-12-05
skills:
  - documentation
  - xcode-simulators
complexity_score: 4
---
# Docs, Mac VM verification and media

## Objective
Update the README (an Apple Watch section, personal-team install steps, Layout, the CI note) and CLAUDE.md (the watchOS 26.0 target; the watch links HealthCore only). Verify on the Mac VM, and capture the watch screenshots and video the plan lists, or record why they couldn't be.

## Skills Required
Documentation, Xcode simulators.

## Acceptance Criteria
- [ ] README and CLAUDE.md updated.
- [ ] Package tests and the iOS and macOS builds pass on the Mac VM; the bundle checks from Self Validation step 2 are recorded.
- [ ] Watch screenshots and video captured, or the PR says why not.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`scripts/mac-vm/run.sh`, `xcrun simctl`.

## Input Dependencies
Tasks 3 and 4.

## Output Artifacts
Docs and PR evidence.

## Implementation Notes
<details>
Never run osascript on a guest.
</details>
