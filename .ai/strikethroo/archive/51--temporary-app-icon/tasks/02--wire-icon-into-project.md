---
id: 2
group: "project"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - xcodegen
complexity_score: 2
execution_profile: "docs-and-config"
---
# Use AppIcon.icon in every app target and note it in the README

## Objective
Make the iOS/macOS app and the Apple Watch app use `AppIcon.icon` through `project.yml`, and add a short "App icon" note to README.md.

## Skills Required
xcodegen (project.yml), plus a short README paragraph.

## Acceptance Criteria
- [ ] The HealthTracker target sets `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` and its `HealthTracker` source path excludes `Resources/AppIcon/*.svg` and `Resources/AppIcon/*.md` (the `.icon` folder stays included).
- [ ] The HealthTrackerWatch target lists `HealthTracker/Resources/AppIcon/AppIcon.icon` in its sources and sets `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`.
- [ ] `python3 -c "import yaml,sys; yaml.safe_load(open('project.yml'))"` succeeds.
- [ ] README.md has a short "App icon" section: temporary, an original drawing under the project's licence, source in `HealthTracker/Resources/AppIcon/`. It is not a row in "Data sources and licences".
- [ ] The diff is small (plan 50 also edits `project.yml`).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
XcodeGen 2.45.1 or later treats a `.icon` folder as one Icon Composer resource. No new dependency.

## Input Dependencies
Task 1's `HealthTracker/Resources/AppIcon/`.

## Output Artifacts
Edited `project.yml` and `README.md`.

## Implementation Notes
<details>
Keep comments short and in the file's style. The watch target's sources become:

```yaml
    sources:
      - HealthTrackerWatch
      # The same temporary icon as the iPhone and Mac app.
      - path: HealthTracker/Resources/AppIcon/AppIcon.icon
```

The HealthTracker target's `excludes:` list gains the two globs. Put `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` in each target's `settings.base`. The project can't be generated on Linux; the Mac VM `build` preset generates and builds it.
</details>
