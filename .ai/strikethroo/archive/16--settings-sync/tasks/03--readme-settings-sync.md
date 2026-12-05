---
id: 3
group: "docs"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - technical-writing
complexity_score: 2
---
# README: settings sync

## Objective
Update README for synced unit preferences in iCloud builds.

## Skills Required
Technical writing.

## Acceptance Criteria
- [ ] The "Display units are per-device preferences … not synced" paragraph says units sync through iCloud key-value storage in iCloud builds and stay per device in free builds.
- [ ] "Turning on iCloud sync" says the CloudKit entitlements files also declare iCloud key-value storage.
- [ ] "Two-device sync checklist" gains a step: change Energy to kJ on device A; device B shows kJ after it comes to the foreground.
- [ ] `grep -n "key-value" README.md` shows the new text.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
README.md only.

## Input Dependencies
None.

## Output Artifacts
Updated README.

## Implementation Notes
<details>
Keep the README's existing voice; short sentences.
</details>
