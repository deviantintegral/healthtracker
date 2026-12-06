---
id: 50
summary: "Show the short git commit hash next to the version in Debug builds (Settings > About and the Mac's About window), stamped into the built Info.plist by a Debug-only build script"
created: 2026-12-06
---

# Plan: Commit Hash in Development Builds

## Original Work Order

> **#158: Add the commit hash to the version info for development builds**
>
> (No body and no comments.)

## Plan Clarifications

The plan was written and refined in autonomous mode while the user was away. Every row says where its answer came from.

| Question | Answer |
| --- | --- |
| What is a development build? | Auto-resolved from `project.yml` and CLAUDE.md ("There is no paid Apple Developer account. CI does no real signing"): the Debug configuration, which every local, Mac VM and CI build uses. Release builds show the version alone. |
| What does it look like? | Assumption: "0.1.0 (a1b2c3d)", the marketing version then the 7-character short hash, matching how Apple shows a build number in parentheses. |
| Where is it shown? | Auto-resolved from the app: Settings > About's Version row (`SettingsView`, all platforms). Assumption: also the Mac's standard About window (HealthTracker > About HealthTracker), whose version line shows the same text, since that is where Mac users look. The watch app has no version display and gets none (not asked for). |
| What about uncommitted changes? | Assumption, kept minimal: not shown (not asked for); the hash is HEAD's. |
| Is the hash stored anywhere? | Assumption: no. Backups keep recording only the marketing version (`BackupService(appVersion:)`), so the backup format is unchanged. |
| How does the hash get into the app? | Assumption, using the standard approach: a Debug-only run-script build phase in `project.yml` that writes `HTGitCommit` into the built product's Info.plist with `PlistBuddy`. It reads git from `SRCROOT`; when git or the repository is missing (a source archive), it writes nothing and the app shows the version alone. |
| Does it add build warnings? | Auto-resolved from CLAUDE.md ("CI fails on any build warning"): it must not. A script phase without outputs warns "will be run during every build"; the phase sets `basedOnDependencyAnalysis: false` (XcodeGen's "Based on dependency analysis" off), which silences it, and declares its inputs so user script sandboxing allows reading `.git`. The CI build warnings check proves it. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format change. |
| Does release-please need changes? (refinement) | Auto-resolved from CLAUDE.md's release PR rule: no; it bumps only `MARKETING_VERSION`, and the script reads the version at build time. |

## Executive Summary

Builds made from different branches all say "0.1.0", so a screenshot or bug report can't tell which code it came from. This plan stamps the short git commit hash into Debug builds and shows it next to the version: "0.1.0 (a1b2c3d)" in Settings > About and in the Mac's About window. Release builds are unchanged.

A Debug-only build script writes the hash into the built Info.plist; the app reads it with a small formatter. It must add no build warnings, which CI checks.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Settings > About shows "0.1.0" in every build. | Debug builds show "0.1.0 (a1b2c3d)". | #158: tell builds apart. |
| The Mac's About window shows "Version 0.1.0 (1)". | Debug: "Version 0.1.0 (a1b2c3d)". | The same information where Mac users look. |
| No build script phases. | One Debug-only phase stamps `HTGitCommit`. | The hash is only known at build time. |

### Background

- `Bundle.marketingVersion` (`HealthTracker/Settings/SettingsView.swift`) reads `CFBundleShortVersionString`; backups use it too.
- `project.yml` sets `MARKETING_VERSION` (release-please) and `CURRENT_PROJECT_VERSION: "1"`; Info.plists are generated (`GENERATE_INFOPLIST_FILE`) for some targets.

## Architectural Approach

```mermaid
flowchart LR
    G[git rev-parse --short=7 HEAD] -->|Debug only| S[Run script: PlistBuddy adds HTGitCommit to built Info.plist]
    S --> B[Bundle.displayVersion]
    B --> A[Settings > About: 0.1.0 (a1b2c3d)]
    B --> M[Mac About window]
```

### Build Script (project.yml)

**Objective**: stamp the hash without warnings.

A `postBuildScripts` entry on the HealthTracker app target (iOS and macOS), skipped unless `CONFIGURATION` is Debug, writing `HTGitCommit` into `$TARGET_BUILD_DIR/$INFOPLIST_PATH`; `basedOnDependencyAnalysis: false`; inputs for `.git/HEAD` and the ref it points at. Fails soft (exit 0) without git.

### Display (App)

**Objective**: one formatter for both places.

`Bundle.displayVersion` returns the marketing version, plus " (hash)" when `HTGitCommit` is present. Settings > About uses it. On the Mac, the About menu item is replaced (`CommandGroup(replacing: .appInfo)`) with one that opens the standard About panel with `applicationVersion` set to the same text. `marketingVersion` stays for backups.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A new build warning fails CI**: script phases are a common source.
    - **Mitigation**: the settings above, checked with `scripts/mac-vm/run.sh build` before pushing.
- **User script sandboxing blocks git**: Xcode sandboxes scripts by default.
    - **Mitigation**: declared input files for `.git`; if git still can't run, turn sandboxing off for this phase only and say so in the PR.
</details>

<details>
<summary>Implementation Risks</summary>

- **Signing after the Info.plist edit**: changing the plist after signing breaks the signature on device.
    - **Mitigation**: the phase runs before code signing (post-build script phases run before the sign step in Xcode's order); checked by launching the Debug app on the Mac VM.
</details>

## Success Criteria

### Primary Success Criteria

1. A Debug build's Settings > About shows "Version 0.1.0 (xxxxxxx)" with HEAD's short hash, on iOS and macOS; the Mac's About window shows the same.
2. A Release build (`-configuration Release`) shows "0.1.0" and its Info.plist has no `HTGitCommit`.
3. A build without git (the repository's `.git` hidden) succeeds and shows the version alone.
4. CI's build warnings check passes.
5. Screenshots of Settings > About on iPhone and macOS (light and dark) and of the Mac About window are in the PR and meet Demo Readiness.

## Self Validation

1. Run `scripts/mac-vm/run.sh build` and confirm no warnings.
2. On the Mac VM (`scripts/mac-vm/run.sh sh …`), build Debug and Release for macOS and print `HTGitCommit` from each product's Info.plist with `/usr/libexec/PlistBuddy -c 'Print :HTGitCommit'`; confirm it matches `git rev-parse --short=7 HEAD` for Debug and is absent for Release.
3. Update the Settings UI test to assert the Version row matches `^\d+\.\d+\.\d+ \([0-9a-f]{7}\)$`, run it with `-only-testing:` on iOS and macOS, and attach screenshots (evidence test named `testEvidence…`, `setAppearance(_:in:)`).
4. On the Mac VM, open HealthTracker > About HealthTracker in the Debug app and screenshot it.

## Documentation

- README.md: one sentence in the setup or build section saying Debug builds show the commit hash after the version.
- CLAUDE.md: no change.

## Resource Requirements

### Development Skills

XcodeGen build scripts, Xcode build settings and script sandboxing, SwiftUI `Commands`, XCUITest.

### Technical Infrastructure

A Mac VM or CI for building; git. No new dependencies.

## Notes

### Out of Scope

A dirty-tree marker, a hash in the watch app or in backups, build numbers from commit counts, and changing Release builds.

## Change Log

- 2026-12-06: Created in autonomous mode from #158. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Added the warning-free script settings, script sandboxing, signing order, and the no-git fallback, each with a check.
