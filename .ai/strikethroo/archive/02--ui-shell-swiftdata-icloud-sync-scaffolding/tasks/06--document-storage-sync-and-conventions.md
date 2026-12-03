---
id: 6
group: "docs"
dependencies: [1, 2, 4, 5]
status: "completed"
created: 2026-12-03
skills:
  - technical-writing
complexity_score: 2
---
# Document the app structure, sync switch and new conventions

## Objective
Update README.md and CLAUDE.md for the HealthStore package, the CloudKit build switch, the app shell and the conventions listed in the plan's Documentation section.

## Skills Required
technical-writing.

## Acceptance Criteria
- [ ] README describes HealthCore, HealthStore and the app shell; how storage works; how to turn on iCloud sync after enrolling (copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`, set `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM`, deploy the CloudKit schema to Production before release); and the manual two-device sync checklist using the Developer probe tools.
- [ ] README's CI section mentions HealthStore tests, result bundles and the `ui-media` artifact.
- [ ] CLAUDE.md lists the plan's conventions and adds `swift test --package-path Packages/HealthStore` (Mac only) to Commands.
- [ ] Every statement matches the code as built (file names, flags, identifiers).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Markdown only, matching the existing README tone.

## Input Dependencies
Tasks 1, 2, 4, 5.

## Output Artifacts
Updated README.md and CLAUDE.md.

## Implementation Notes
<details>
Two-device checklist: flag on for both devices, same Apple ID → Settings > Developer > Add Probe Record on device A → foreground device B → count increases → delete on B → count drops on A.
</details>
