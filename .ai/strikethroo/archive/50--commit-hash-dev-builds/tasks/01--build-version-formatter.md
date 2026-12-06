---
id: 1
group: "display"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
complexity_score: 2
execution_profile: "standard-implementation"
---
# BuildVersion formatter in HealthCore

## Objective
Add `BuildVersion.display(marketingVersion:commit:)` to HealthCore with Linux tests.

## Skills Required
swift (Foundation-only, Swift Testing).

## Acceptance Criteria
- [ ] Returns "0.1.0 (a1b2c3d)" or "0.1.0 (a1b2c3d-dirty)" only when the commit matches `^[0-9a-f]{7}(-dirty)?$`; otherwise the version alone.
- [ ] Tests cover a hash, a hash with `-dirty`, nil, empty and malformed values.
- [ ] `cd Packages/HealthCore && swift test` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation-only, in `Packages/HealthCore/Sources/HealthCore/Settings/`.

## Input Dependencies
None.

## Output Artifacts
`BuildVersion`, used by the app's Settings row and Mac About command.

## Implementation Notes
<details>
Write the tests first (RED), then the enum with a static function (GREEN). Test philosophy: write a few tests, mostly integration; test custom logic and edge cases, not trivial code.
</details>
