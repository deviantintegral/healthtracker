---
id: 1
summary: "HealthTracker project setup: Linux Swift toolchain, HealthCore package, XcodeGen iOS/macOS app, GitHub Actions CI, docs"
created: 2026-12-03
---

# Plan: HealthTracker Project Setup

## Original Work Order

> Use the work order in .ai/setup-work-order.md. Additional answers from the user: the GitHub repo will be public. Minimum deployment targets: iOS 27 and macOS 27. Bundle ID: ca.furrypaws.healthtracker.

Contents of `.ai/setup-work-order.md`:

> # Work order: Project setup
>
> Native iOS health-tracking app. The repo is freshly `git init`ed with Strikethroo installed and no app code yet.
>
> ## Context
> - Main dev environment is a Linux VM (no Xcode). The developer has a Mac laptop that is only sometimes available.
> - No paid Apple Developer account yet, so no TestFlight/App Store distribution and no CI code signing.
> - Free GitHub Actions macOS runners (public repo) are the always-available build/test environment.
>
> ## Objectives
> 1. Install a Swift toolchain on the Linux VM so pure-Swift code can be built and tested there.
> 2. Scaffold a SwiftPM core package (e.g. `HealthCore`) for business logic, with no Apple-only framework imports. Give it a small, meaningful test suite that passes on Linux via `swift test`.
> 3. Scaffold a minimal SwiftUI iOS app target that depends on the core package. Define it with XcodeGen (`project.yml`) instead of committing an `.xcodeproj`, and gitignore the generated project.
> 4. Add a GitHub Actions workflow:
>    - A Linux job that runs `swift test` on the core package.
>    - A `macos-latest` job that generates the project with XcodeGen, builds the app for the iOS Simulator with code signing disabled, and runs tests on a simulator.
> 5. Add a `.gitignore`, a short README covering the Linux / CI / Mac split and how to build on the Mac, and a CLAUDE.md capturing the same workflow conventions.
>
> ## Out of scope (future plans)
> Health features, HealthKit integration, signing/TestFlight, fastlane, snapshot testing, xtool sideloading, remote SSH builds to the Mac.
>
> ## Success criteria
> - `swift test` passes locally on Linux for the core package.
> - The workflow YAML is valid.
> - The macOS CI job is expected to pass once pushed. This can't be verified locally, so note it.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Will the GitHub repo be public? | Yes (free macOS runner minutes). |
| Minimum deployment targets? | iOS 27 and macOS 27. |
| Bundle identifier? | `ca.furrypaws.healthtracker` |
| Add a native macOS app target as well as iOS? | Yes: iOS and macOS targets, both sharing HealthCore; CI builds both. |
| App display name / target name? | `HealthTracker` for both. |
| Should this plan create the GitHub repo and push? | No. The user will create the repo and grant access later; this plan has no GitHub access. Work stays local (local commits only). |
| Backwards compatibility required? | No. Greenfield project. |

## Executive Summary

This plan sets up the HealthTracker repository so day-to-day development can happen on a Linux VM without Xcode, with GitHub Actions macOS runners as the always-available Apple build environment and the developer's Mac laptop used when it is at hand. It installs a Swift toolchain on Linux, creates a platform-neutral `HealthCore` Swift package with a few meaningful tests, and adds a minimal multiplatform SwiftUI app (iOS 27 and macOS 27) defined declaratively with XcodeGen.

A CI workflow runs the HealthCore tests on Linux and, on a macOS runner, generates the Xcode project and builds and tests the app for the iOS Simulator and for macOS with code signing disabled, since no paid Apple Developer account exists yet. A README and CLAUDE.md record the Linux / CI / Mac split so humans and agents follow the same conventions.

Keeping logic in a pure SwiftPM package maximizes what can be built and tested on Linux. XcodeGen keeps the Xcode project reproducible across the Mac and CI and avoids committing `.xcodeproj` files that conflict easily.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No Swift toolchain on the Linux VM | Swift toolchain installed (via `swiftly`, the official installer) and `swift` on PATH | Build and test pure-Swift code locally |
| No code | `HealthCore` SwiftPM package with Linux-passing tests | Business logic testable without Xcode |
| No app | XcodeGen `project.yml` defining `HealthTracker` for iOS 27 and macOS 27, bundle ID `ca.furrypaws.healthtracker`, depending on HealthCore | Reproducible project across Mac and CI |
| No CI | GitHub Actions: Linux `swift test` job; macOS job that builds and tests iOS Simulator and macOS without signing | Always-available Apple build verification |
| No docs or ignores | `.gitignore`, `README.md`, `CLAUDE.md` | Record the workflow for humans and agents |

### Background

- Host: Debian 13 (trixie), x86_64, passwordless sudo. Disposable VM.
- No paid Apple Developer account, so all Apple builds must set `CODE_SIGNING_ALLOWED=NO` (or equivalent). macOS test runs must still be able to execute an unsigned or ad-hoc-signed test host; ad-hoc signing (`CODE_SIGN_IDENTITY="-"`) is the fallback if fully unsigned macOS tests do not run.
- iOS 27 / macOS 27 deployment targets require Xcode 27. The runner image behind `macos-latest` may not default to Xcode 27, so the workflow must pin a runner image that has Xcode 27 and select it explicitly (e.g. `sudo xcode-select` or `maxim-lobanov/setup-xcode`). The exact image label must be checked against GitHub's runner-images documentation when the workflow is written.
- The repo does not exist on GitHub yet and Claude has no access to it, so CI cannot be run during this plan.

## Architectural Approach

```mermaid
graph TD
  A[Linux VM: swift toolchain] -->|swift test| B[Packages/HealthCore]
  C[project.yml - XcodeGen] --> D[HealthTracker app<br/>iOS 27 + macOS 27]
  D -->|local package dependency| B
  E[GitHub Actions] --> F[linux job: swift test HealthCore]
  E --> G[macos job: xcodegen, build+test iOS Simulator, build+test macOS, unsigned]
  H[README.md / CLAUDE.md] -.documents.-> A & D & E
```

### Linux Swift Toolchain
**Objective**: Make `swift build` / `swift test` available on the VM.

Install the current stable Swift release with `swiftly`, Swift.org's official toolchain manager, along with any system packages it reports as missing. Debian 13 may not be a first-class swiftly platform; if it isn't, use the closest supported Debian/Ubuntu toolchain build that runs, and record the chosen version. This is a VM change, not a repo change.

### HealthCore Package
**Objective**: Hold platform-neutral business logic that builds and tests on Linux, macOS and iOS.

Place it at `Packages/HealthCore` as a SwiftPM library with platforms iOS 27 / macOS 27, a `HealthCore` target and a `HealthCoreTests` target. Imports are limited to the Swift standard library and Foundation; no SwiftUI, UIKit, AppKit or HealthKit. Include a small piece of real domain logic so the tests are meaningful, e.g. a unit-safe measurement or a simple daily-summary calculation, kept minimal (no feature work). Use Swift Testing (`import Testing`) if it works on the Linux toolchain, otherwise XCTest.

### XcodeGen App Project
**Objective**: Provide a minimal multiplatform SwiftUI app that compiles on Apple platforms and depends on HealthCore.

`project.yml` at the repo root defines:
- A `HealthTracker` application target supporting iOS and macOS, with deployment targets iOS 27.0 and macOS 27.0, bundle ID `ca.furrypaws.healthtracker` and display name `HealthTracker`.
- A local package dependency on `Packages/HealthCore`.
- A minimal unit test target so `xcodebuild test` has something to run on the simulator and macOS.
- A shared scheme for CI.

App sources live in `HealthTracker/` and contain a SwiftUI `App` and one view that uses something from HealthCore. The generated `HealthTracker.xcodeproj` is gitignored. None of this can be compiled on Linux. Correctness is checked by validating `project.yml` structure locally, and fully only on CI or the Mac.

### GitHub Actions CI
**Objective**: Verify every push and pull request on free runners.

`.github/workflows/ci.yml`, triggered on push and pull_request:
- `linux` job (`ubuntu-latest`): install Swift via an action or the official Swift container image, then run `swift test` in `Packages/HealthCore`.
- `macos` job: macOS runner image with Xcode 27 selected; install XcodeGen (Homebrew); `xcodegen generate`; `xcodebuild test` for an iOS Simulator destination and for `platform=macOS`, with signing disabled.
- Minimal permissions (`contents: read`). No secrets.

### Repository Docs and Ignores
**Objective**: Record the workflow and keep generated artifacts out of git.

- `.gitignore`: generated `*.xcodeproj`, `.build/`, `DerivedData/`, `xcuserdata/`, `.swiftpm/`, `.DS_Store`.
- `README.md`: what runs where (Linux / CI / Mac), Linux setup (swiftly, `swift test`), Mac setup (`brew install xcodegen`, `xcodegen generate`, open in Xcode 27, signing with a free personal team for device installs) and the CI overview.
- `CLAUDE.md`: agent conventions. Keep logic in HealthCore with no Apple-only imports; never commit `.xcodeproj`; edit `project.yml` instead; run `swift test` locally before pushing; Apple UI code can only be checked by CI or the Mac.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Xcode 27 availability on runners**: `macos-latest` may point to an image without Xcode 27, or Xcode 27 may only be on a newer or beta image.
    - **Mitigation**: Pin the runner image label and select Xcode 27 explicitly. Document the choice in the workflow comments and the README.
- **Swift toolchain on Debian 13**: swiftly or Swift.org may not publish trixie builds.
    - **Mitigation**: Use the closest compatible build (Debian 12 / Ubuntu 24.04). If no native build works, fall back to the official Swift Docker image.
- **Unsigned macOS test runs**: macOS may refuse to load an unsigned test bundle.
    - **Mitigation**: Use ad-hoc signing (`CODE_SIGN_IDENTITY=-`) for the macOS destination if fully unsigned fails. It needs no Apple account.
- **Swift Testing on Linux**: availability depends on the toolchain version.
    - **Mitigation**: Fall back to XCTest.
</details>

<details>
<summary>Implementation Risks</summary>

- **Apple-side code can't be compiled locally**: errors in `project.yml`, the SwiftUI sources or the CI macOS job won't show up until the first CI run.
    - **Mitigation**: Keep app code minimal. Validate YAML syntax and workflow structure locally (e.g. `actionlint`). Clearly report that the macOS job is unverified until the user creates the repo.
</details>

## Success Criteria

### Primary Success Criteria
1. `swift --version` works on the VM, and `swift test` in `Packages/HealthCore` exits 0 with the tests passing.
2. `.github/workflows/ci.yml` passes `actionlint` (and `project.yml` parses as valid YAML) with no errors.
3. `project.yml` declares the `HealthTracker` target for iOS 27.0 and macOS 27.0 with bundle ID `ca.furrypaws.healthtracker` and a dependency on HealthCore.
4. `.gitignore`, `README.md` and `CLAUDE.md` exist with the content described above, and the generated `.xcodeproj` is ignored.
5. The macOS CI job is recorded as **not yet verified**: there is no GitHub repo or access yet, and it will be checked once the user creates the repo.

## Self Validation

1. Run `swift --version` and record the output.
2. Run `swift test` in `Packages/HealthCore` and confirm exit code 0 and a non-zero count of passing tests in the output.
3. Run `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit)' Packages/HealthCore` and confirm there are no matches.
4. Run `actionlint .github/workflows/ci.yml` (install it if missing) and confirm no findings. Parse `project.yml` with a YAML parser (e.g. `python3 -c 'import yaml,sys; yaml.safe_load(open("project.yml"))'`) and confirm the deployment targets and bundle ID are present.
5. Run `git check-ignore -v HealthTracker.xcodeproj Packages/HealthCore/.build` and confirm both paths are ignored.
6. Read README.md and CLAUDE.md and confirm they cover the Linux / CI / Mac split and the conventions listed in the plan.

## Documentation

Yes, this plan creates documentation: a new `README.md` (human-facing) and a new `CLAUDE.md` (agent-facing). No existing docs need updating.

## Resource Requirements

### Development Skills
Swift / SwiftPM, SwiftUI app structure, XcodeGen, GitHub Actions, Linux package management.

### Technical Infrastructure
- New dependencies: `swiftly` and a Swift toolchain (VM only); XcodeGen (Mac and CI, via Homebrew); `actionlint` (VM, for validation only). The CI workflow may use the `swift-actions/setup-swift` or official `swift` container image and `actions/checkout`. Confirm action names and versions during review.

## Notes

- No commits to a remote, no repo creation, and no pushes. The user will create the GitHub repo and grant access later.
- iOS device installs from the Mac with a free personal team are documented but not set up here.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: Install Linux Swift toolchain] --> 002[Task 002: Create HealthCore package]
    002 --> 003[Task 003: Create XcodeGen app project]
    002 --> 004[Task 004: Add GitHub Actions CI]
    003 --> 004
    003 --> 005[Task 005: .gitignore, README, CLAUDE.md]
    004 --> 005
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Toolchain
**Parallel Tasks:**
- ✔️ Task 001: Install the Swift toolchain on the Linux VM

### ✅ Phase 2: Core package
**Parallel Tasks:**
- ✔️ Task 002: Create the HealthCore Swift package with tests (depends on: 001)

### ✅ Phase 3: App project
**Parallel Tasks:**
- ✔️ Task 003: Create the XcodeGen multiplatform SwiftUI app (depends on: 002)

### ✅ Phase 4: CI
**Parallel Tasks:**
- ✔️ Task 004: Add the GitHub Actions CI workflow (depends on: 002, 003)

### ✅ Phase 5: Docs and ignores
**Parallel Tasks:**
- ✔️ Task 005: Write .gitignore, README.md and CLAUDE.md (depends on: 003, 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-03

### Results
- Swift 6.4.3 installed on the Linux VM via swiftly 1.2.0 (VM-only change).
- `Packages/HealthCore`: Foundation-only SwiftPM library (`HealthSample`, `DailySummary`, `DailySummarizer`) with 3 Swift Testing tests; `swift test` passes on Linux.
- `project.yml` (XcodeGen): multiplatform `HealthTracker` app (iOS 27.0 / macOS 27.0, `ca.furrypaws.healthtracker`) depending on HealthCore, plus `HealthTrackerTests` in the shared scheme. Minimal SwiftUI sources.
- `.github/workflows/ci.yml`: `linux` job (swift:6.4 container, `swift test`) and `macos` job (GitHub-hosted `xcode-27` image, Xcode 27.2, XcodeGen, `xcodebuild test` on iOS Simulator unsigned and macOS ad-hoc signed). `.github/actionlint.yaml` declares the `xcode-27` label. `actionlint` passes.
- `.gitignore`, `README.md`, `CLAUDE.md`.
- Self Validation steps 1–6 were run fresh by the orchestrator and all passed.

### Noteworthy Events
- `swiftly init` did not create the `swift` proxy links; `swiftly link` fixed it.
- The orchestrator lowered HealthCore's `swift-tools-version` from 6.4 to 6.0 so Xcode 27 and the CI container aren't forced onto 6.4. Tests were re-run green.
- The orchestrator removed the direct HealthCore package dependency from `HealthTrackerTests` to avoid linking the package into both the host app and the hosted test bundle.
- Task 04 failed at first because actionlint 1.7.12 doesn't know the `xcode-27` runner label. The user chose to declare the label after independent verification. A separate agent confirmed the label (GA, runner-images issue #15397, 2026-11-23), the `/Applications/Xcode_27.2.app` path, the iPhone 17 simulator on iOS 27.2 and jq against actions/runner-images. `.github/actionlint.yaml` was added and the task completed.
- Task 05's second acceptance command (`git check-ignore -q` with several paths) is invalid git usage (exit 128). It was checked per path instead, and none of the paths is ignored.
- Code review gate result: {"kind":"skipped","reason":"review-disabled","detail":"Code review is disabled. Set code_review.enabled to true in config/config.yaml or select Enable code review in Customize to opt in.","action":"continue","codeReview":"Skipped; Code review is disabled. Set code_review.enabled to true in config/config.yaml or select Enable code review in Customize to opt in."}. No findings to act on.
- Code Review: Skipped; Code review is disabled. Set code_review.enabled to true in config/config.yaml or select Enable code review in Customize to opt in.

### Necessary follow-ups
- **Unverified until the GitHub repo exists**: the whole `macos` CI job, including XcodeGen generation, the multiplatform test target's TEST_HOST, the unsigned iOS and ad-hoc macOS test runs, and `actions/checkout@v7` inside the swift container. Check the first CI run.
- Update the README/CLAUDE.md lines saying "the GitHub repo doesn't exist yet" once it does.
- Optionally pin actions to commit SHAs, and pin the XcodeGen version in CI.
