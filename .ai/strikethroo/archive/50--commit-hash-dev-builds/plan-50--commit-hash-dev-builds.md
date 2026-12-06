---
id: 50
summary: "Show the short git commit hash, with a -dirty marker for uncommitted changes, next to the version in Debug builds (Settings > About and the Mac's About window), stamped into the built Info.plist by a Debug-only build script that Mac VM and CI builds feed through an environment variable"
created: 2026-12-06
---

# Plan: Commit Hash in Development Builds

## Original Work Order

> **#158: Add the commit hash to the version info for development builds**
>
> (No body and no comments.)

## Plan Clarifications

The plan was first written in autonomous mode, then refined with the user's answers on 2026-12-06. Each row says where its answer came from: "User (2026-12-06)" for the user's answers, "Auto-resolved" for answers confirmed in the code, CLAUDE.md or README, and "Assumption" for the rest.

| Question | Answer |
| --- | --- |
| Which builds show the hash? | User (2026-12-06): development builds only, meaning the Debug configuration. Local Xcode, Mac VM and CI builds all use Debug. Release (and Archive) builds show the version alone. |
| What does it look like? | User (2026-12-06): "0.1.0 (a1b2c3d)": the marketing version, then the 7-character short hash in brackets. |
| What about uncommitted changes? | User (2026-12-06): add a dirty marker, "0.1.0 (a1b2c3d-dirty)", when the working tree has uncommitted changes. Assumption: "uncommitted" means `git status --porcelain` prints anything, so modified, staged and untracked files count but ignored ones (build output, `Config/Local.xcconfig`) don't. |
| Where is it shown? | User (2026-12-06): Settings > About's Version row (`SettingsView`, all platforms) and the Mac's standard About window (HealthTracker > About HealthTracker). Auto-resolved: the watch app has no version display and gets none. |
| What do Mac VM builds show? | User (2026-12-06): the hash and dirty state, passed in by `scripts/mac-vm/run.sh`. It syncs with `--exclude=/.git`, so the VM has no repository. It computes the value on the host and passes it in an environment variable, which the build script reads before trying git. |
| What does a CI build of a pull request show? | Auto-resolved from `.github/workflows/ci.yml`: `actions/checkout` checks out GitHub's temporary merge commit for a pull request, which isn't on the branch. CI passes the PR head commit (`github.event.pull_request.head.sha`, else `github.sha` on pushes) in the same environment variable, so screenshots show the branch's commit. |
| Is the hash stored anywhere? | Assumption: no. Backups keep recording only the marketing version (`BackupService(appVersion:)`), so the backup format is unchanged. |
| How does the hash get into the app? | Assumption, the standard approach: a Debug-only run-script build phase in `project.yml` writes `HTGitCommit` into the built product's Info.plist with `PlistBuddy`. It uses `HEALTHTRACKER_GIT_COMMIT` if that is set. Otherwise it asks git in `SRCROOT`, and `git` finds the repository itself, so worktrees (where `.git` is a file) work. With neither, it writes nothing and the app shows the version alone. |
| Does it add build warnings? | Auto-resolved from CLAUDE.md ("CI fails on any build warning"): it must not. A script phase without outputs warns "will be run during every build". The phase sets `basedOnDependencyAnalysis: false`, which silences that warning, and the CI build warnings check proves it. |
| Does script sandboxing allow git? | Auto-resolved: the dirty check reads the whole working tree, so fixed input paths can't cover it. `ENABLE_USER_SCRIPT_SANDBOXING` isn't set in `project.yml` today. The app target sets it to `NO` explicitly, with a comment, so a future Xcode default can't break the phase. This is the target's only script phase. |
| Does the new About menu item need a shortcut? | Auto-resolved from CLAUDE.md's Mac rule: replacing the About item adds a menu command. About has no shortcut by macOS convention, so this is recorded in CLAUDE.md as an exception, like Help > Food Data Sources. |
| Is backwards compatibility needed? | Auto-resolved: no stored data or format change. |
| Does release-please need changes? | Auto-resolved from CLAUDE.md's release PR rule: no. It bumps only `MARKETING_VERSION`, and the app reads the version at run time. |

## Executive Summary

Builds made from different branches all say "0.1.0", so a screenshot or bug report can't tell which code it came from. This plan stamps the short git commit hash into Debug builds and shows it next to the version: "0.1.0 (a1b2c3d)", or "0.1.0 (a1b2c3d-dirty)" when the build has uncommitted changes. It appears in Settings > About and in the Mac's About window. Release builds are unchanged.

A Debug-only build script writes the value into the built Info.plist. It takes the value from an environment variable when the Mac VM script or CI provides one, and otherwise from git. A small formatter in HealthCore turns it into the displayed text and ignores anything malformed. The change must add no build warnings, which CI checks.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Settings > About shows "0.1.0" in every build. | Debug builds show "0.1.0 (a1b2c3d)" or "0.1.0 (a1b2c3d-dirty)". | #158: tell builds apart (Clarifications: look, dirty marker). |
| The Mac's About window shows "Version 0.1.0 (1)". | Debug: "Version 0.1.0 (a1b2c3d)". | Clarifications: where it is shown. |
| No build script phases. | One Debug-only phase stamps `HTGitCommit`. | The hash is only known at build time. |
| Mac VM builds have no git repository. | `run.sh` passes `HEALTHTRACKER_GIT_COMMIT` from the host. | Clarifications: Mac VM builds. |
| CI PR builds check out a merge commit. | CI passes the PR head commit. | Clarifications: CI builds. |

### Background

- `Bundle.marketingVersion` (`HealthTracker/Settings/SettingsView.swift`) reads `CFBundleShortVersionString`. Backups (`BackupFiles.swift`, `DeveloperSettingsSection.swift`) use it too, and keep doing so.
- `project.yml` sets `MARKETING_VERSION` (release-please) and `CURRENT_PROJECT_VERSION: "1"`. The app target has both a source Info.plist (`INFOPLIST_FILE: HealthTracker/Info.plist`, with document and type declarations) and `GENERATE_INFOPLIST_FILE: YES`, which Xcode merges at build time. The script edits only the built product's merged plist, never the source file.
- `scripts/mac-vm/run.sh` syncs with rsync (`--exclude=/.git`), then runs `guest-run.sh` over ssh, which calls `xcodebuild`. Environment variables reach a build script phase through `xcodebuild`'s environment.
- No UI test checks the Version row today. Settings is opened by several classes, such as `DeveloperSettingsUITests` and `BackupUITests`, but none checks About.

## Architectural Approach

```mermaid
flowchart LR
    H[Host: git rev-parse + git status] -->|run.sh env| E[HEALTHTRACKER_GIT_COMMIT]
    C[CI: PR head SHA] -->|env| E
    E --> S[Debug run script: PlistBuddy adds HTGitCommit to built Info.plist]
    G[git in SRCROOT, when no env] --> S
    S --> F[HealthCore BuildVersion.display]
    F --> A["Settings > About: 0.1.0 (a1b2c3d[-dirty])"]
    F --> M[Mac About window]
```

### Build Script (project.yml)

**Objective**: stamp the hash and dirty state without warnings (Clarifications: how it gets in, warnings, sandboxing).

The HealthTracker app target (iOS and macOS) gets a `postBuildScripts` entry. It exits 0 unless `CONFIGURATION` is `Debug`. Then:

1. If `HEALTHTRACKER_GIT_COMMIT` is set, it uses it. The value is a hash of any length, optionally followed by `-dirty`. The script shortens the hash to 7 characters and keeps the suffix.
2. Otherwise it runs `git -C "$SRCROOT" rev-parse --short=7 HEAD`. Git resolves the repository itself, so a worktree's `.git` file is handled and the script hard-codes no `.git` paths. If `git -C "$SRCROOT" status --porcelain` prints anything, it appends `-dirty`.
3. If neither gives a value (no git, not a repository, or empty output), it writes nothing and exits 0.
4. Otherwise it runs `PlistBuddy` to set `HTGitCommit` in `$TARGET_BUILD_DIR/$INFOPLIST_PATH`, deleting any earlier value first.

The phase sets `basedOnDependencyAnalysis: false`, so it runs on every build and gives no "will be run during every build" warning. The target sets `ENABLE_USER_SCRIPT_SANDBOXING: NO` with a comment saying why. The script body lives in `scripts/stamp-git-commit.sh` (shellcheck-clean) so it can be read and linted, and `project.yml` calls it.

### Feeding the Value (Mac VM and CI)

**Objective**: VM and CI builds show the commit that was actually built (Clarifications: Mac VM builds, CI builds).

- `scripts/mac-vm/run.sh` works out the value on the host before syncing: `git rev-parse HEAD`, plus `-dirty` when `git status --porcelain` prints anything. It prefixes the remote command with `HEALTHTRACKER_GIT_COMMIT=<value>`, quoted with `printf %q`. `guest-run.sh` needs no change, since `xcodebuild` inherits the variable.
- `.github/workflows/ci.yml` sets `HEALTHTRACKER_GIT_COMMIT: ${{ github.event.pull_request.head.sha || github.sha }}` as job-level `env` on the Apple build jobs. Lint the change with `actionlint`.

### Display (HealthCore and App)

**Objective**: one tested formatter for both places (Clarifications: look, where shown).

- HealthCore gets `BuildVersion.display(marketingVersion:commit:)`, which is Foundation-only and tested on Linux. It returns the marketing version, plus " (value)" only when the value matches `^[0-9a-f]{7}(-dirty)?$`. A missing, empty or malformed value gives the version alone, so "0.1.0 ()" can't appear.
- The app's `Bundle.displayVersion` reads `HTGitCommit` and calls it. Settings > About's Version row uses it, with accessibility identifier `settings-version`. `marketingVersion` stays for backups.
- On the Mac, `CommandGroup(replacing: .appInfo)` provides an "About HealthTracker" item. It opens the standard About panel (`NSApplication.orderFrontStandardAboutPanel(options:)`) with `applicationVersion` set to the same text. Without a hash it passes no version options, so the panel looks as it does today. This is a recorded no-shortcut exception (see Documentation).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **A new build warning fails CI**: script phases are a common source.
    - **Mitigation**: `basedOnDependencyAnalysis: false`, checked with `scripts/mac-vm/run.sh build` before pushing and by CI's build warnings check.
- **User script sandboxing blocks git**: Xcode can sandbox script phases.
    - **Mitigation**: `ENABLE_USER_SCRIPT_SANDBOXING: NO` on the app target, explained in a comment and in the PR body.
- **A build marks itself dirty**: a build could write untracked files into the tree.
    - **Mitigation**: build output and the generated project are git-ignored, and `--porcelain` skips ignored files. Self Validation checks that a clean checkout shows no `-dirty`.
</details>

<details>
<summary>Implementation Risks</summary>

- **Signing after the Info.plist edit**: changing the plist after signing breaks the signature on a device.
    - **Mitigation**: Xcode runs post-build script phases before the code-signing step. Checked by launching the Debug app on the Mac VM.
- **The variable doesn't reach the VM build**: ssh doesn't forward the local environment.
    - **Mitigation**: the value goes into the remote command itself, and Self Validation compares the VM-built plist with the host's `git rev-parse`.
</details>

## Success Criteria

### Primary Success Criteria

1. A Debug build's Settings > About shows "0.1.0 (xxxxxxx)" with HEAD's short hash on iOS and macOS, and the Mac's About window shows the same. With uncommitted changes, both show "(xxxxxxx-dirty)".
2. A Release build (`-configuration Release`) shows "0.1.0", and its Info.plist has no `HTGitCommit`.
3. A build with neither git nor the variable succeeds and shows the version alone.
4. A Mac VM build shows the host's commit (and `-dirty` when the host tree is dirty), and a CI pull-request build shows the PR head commit, not the merge commit.
5. `BuildVersion` tests pass on Linux, covering a hash, a hash with `-dirty`, nil, empty and malformed values.
6. CI's build warnings check passes, and `actionlint` passes on the workflow.
7. Screenshots of Settings > About on iPhone and macOS (light and dark) and of the Mac About window are in the PR and meet Demo Readiness.

## Self Validation

1. `cd Packages/HealthCore && swift test` passes, including the new `BuildVersion` tests.
2. Run `shellcheck` on `scripts/stamp-git-commit.sh` and `scripts/mac-vm/run.sh`, and `actionlint` on `.github/workflows/ci.yml`.
3. Run `scripts/mac-vm/run.sh build` and confirm there are no warnings.
4. On the Mac VM (`scripts/mac-vm/run.sh sh …`), build Debug and Release for macOS. Print `HTGitCommit` from each product's Info.plist with `/usr/libexec/PlistBuddy -c 'Print :HTGitCommit'`. Confirm the Debug value equals the host's `git rev-parse --short=7 HEAD`, with `-dirty` exactly when the host's `git status --porcelain` is non-empty, and that Release has no `HTGitCommit`. Then build Debug once with the variable unset and no `.git` (the VM's normal state, run without `run.sh`'s prefix) and confirm there is no `HTGitCommit` and the build succeeds.
5. Add a new UI test class, `AboutVersionTests`. A gate test asserts that the `settings-version` row matches `^\d+\.\d+\.\d+ \([0-9a-f]{7}(-dirty)?\)$`, on iOS and macOS. An evidence test (`testEvidence…`, using `setAppearance(_:in:)`) screenshots the row, and on macOS opens HealthTracker > About HealthTracker and screenshots the panel. Run both with `-only-testing:` on the Mac VM. CI runs the evidence test because the class is new.
6. Open the PR and confirm CI's screenshots show the PR head's short hash.

## Documentation

- README.md: under "Mac setup", one or two sentences. Debug builds show the commit hash after the version (with `-dirty` for uncommitted changes) in Settings > About and the Mac's About window. Mac VM and CI builds get it through `HEALTHTRACKER_GIT_COMMIT`.
- CLAUDE.md: add the recorded exception "HealthTracker > About HealthTracker has no shortcut, because About items conventionally have none" next to the Help > Food Data Sources exception. AGENTS.md needs nothing else.
- `docs/mac-vm.md`: one line saying `run.sh` passes the host's commit to the build.

## Resource Requirements

### Development Skills

XcodeGen build scripts, Xcode build settings and script sandboxing, shell (shellcheck), GitHub Actions expressions, SwiftUI `Commands`, XCUITest.

### Technical Infrastructure

A Mac VM or CI for building, and git. No new dependencies.

## Integration Strategy

The phase touches only Debug builds and the built product, so Release builds and stored data are unaffected. Everything ships as one PR: the HealthCore formatter and its tests, the script and `project.yml` phase, `run.sh`, `ci.yml`, the Settings row, the Mac About command, the UI tests and the docs. Run `xcodegen generate` after the `project.yml` change.

## Notes

### Out of Scope

A hash in the watch app or in backups, build numbers from commit counts, and changing Release builds.

## Change Log

- 2026-12-06: Created in autonomous mode from #158. No Open rows.
- 2026-12-06: Refined (autonomous baseline review). Added the warning-free script settings, script sandboxing, signing order, and the no-git fallback, each with a check.
- 2026-12-06: Refined with the user's answers (interactive). Confirmed Debug-only, the "0.1.0 (a1b2c3d)" format and both places it is shown. Added the `-dirty` marker (removed from Out of Scope). Mac VM builds get the value from `run.sh` through `HEALTHTRACKER_GIT_COMMIT`. Fixed worktree handling (git resolves the repository and the script hard-codes no `.git` paths). CI passes the PR head SHA instead of the merge commit. Sandboxing is now explicitly off for the target. The formatter moved to HealthCore and ignores empty or malformed values. Recorded the About no-shortcut exception for CLAUDE.md. Corrected the Info.plist background line. Added a new `AboutVersionTests` UI test class (no existing test covered the Version row), the regex accepting `-dirty`, and Integration Strategy.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: BuildVersion formatter] --> 003[Task 003: Settings row, About command, UI tests, docs]
    002[Task 002: Stamp script and feeds] --> 003
```

### ✅ Phase 1: Formatter and Build Stamp
**Parallel Tasks:**
- ✔️ Task 001: BuildVersion formatter in HealthCore
- ✔️ Task 002: Debug-only stamp script, project.yml phase, run.sh and CI feed

### ✅ Phase 2: Display and Tests
**Parallel Tasks:**
- ✔️ Task 003: Settings Version row, Mac About command, AboutVersionTests and docs (depends on: 001, 002)

### Post-phase Actions

### Execution Summary
- Total Phases: 2
- Total Tasks: 3

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-06

### Results
Debug builds show "0.1.0 (a1b2c3d)" or "0.1.0 (a1b2c3d-dirty)" in Settings > About (all platforms) and in the Mac's About window (new `AboutCommands`, replacing the About item). HealthCore's `BuildVersion` formats the value and ignores anything malformed, with Linux tests. `scripts/stamp-git-commit.sh` produces the value from `HEALTHTRACKER_GIT_COMMIT` (set by `scripts/mac-vm/run.sh` from the host and by CI from the PR head SHA) or from git. `AboutVersionTests` covers the row on iOS and macOS and the About panel on macOS, plus an evidence test. README, CLAUDE.md (About no-shortcut exception, preprocessor-safe Info.plist) and `docs/mac-vm.md` are updated.

### Noteworthy Events
- **Deviation from the plan's build mechanism.** The planned Debug-only post-build `PlistBuddy` edit of the built Info.plist failed on the Mac VM. It first raced Xcode's own `ProcessInfoPlistFile` (the stamp was overwritten). Once ordered after it, an incremental build where only the hash changed didn't re-sign the app, and the Mac app crashed at launch. The stamp now goes through Info.plist preprocessing, the standard Apple pattern: a pre-build script writes `$(DERIVED_FILE_DIR)/GitCommit.h` (only when its contents change), and `HealthTracker/Info.plist` has `<key>HTGitCommit</key><string>HT_GIT_COMMIT</string>`, so Xcode reprocesses the plist and re-signs the app itself. An `#ifdef` around the key broke the iOS build, because Xcode also reads the source plist unprocessed. So the key is always present, and Release and no-commit builds have `HTGitCommit = ""`, which `BuildVersion` ignores (the plan said Release has no key). The script runs in every configuration but only stamps in Debug. It cuts the full hash to 7 characters rather than using `--short=7`, which can return more. Mac VM checks: Debug has the host's hash with `-dirty`; an incremental build with a new hash updates it and `codesign --verify` passes; with no variable and no `.git` the value is empty; Release is empty; every other source key survives on macOS and iOS; `plutil -lint` passes; no build warnings.
- Review gate JSON line (verbatim):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ...","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}` (stderr and stdout excerpts trimmed: the reviewer couldn't write its readiness file, and no other harness was installed)
- Independent review (two passes, the second after the mechanism change). Fixed:
  - The About panel was asserted only in an evidence test, so a macOS gate test `testAboutPanelShowsTheCommitHash` was added.
  - The `project.yml` comment gave the wrong reason for `-traditional`. It now explains it and lists what to avoid in the preprocessed plist, and CLAUDE.md records the rule.
  - `HEALTHTRACKER_GIT_COMMIT` is now accepted only as a hex hash, so it can't break the preprocessed plist.
  - The stale signature on incremental builds was resolved by the mechanism change.

  Not acted on: none.

### Necessary follow-ups
None.
