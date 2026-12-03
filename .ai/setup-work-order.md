# Work order: Project setup

Native iOS health-tracking app. The repo is freshly `git init`ed with Strikethroo installed and no app code yet.

## Context
- Main dev environment is a Linux VM (no Xcode). The developer has a Mac laptop that is only sometimes available.
- No paid Apple Developer account yet, so no TestFlight/App Store distribution and no CI code signing.
- Free GitHub Actions macOS runners (public repo) are the always-available build/test environment.

## Objectives
1. Install a Swift toolchain on the Linux VM so pure-Swift code can be built and tested there.
2. Scaffold a SwiftPM core package (e.g. `HealthCore`) for business logic, with no Apple-only framework imports. Give it a small, meaningful test suite that passes on Linux via `swift test`.
3. Scaffold a minimal SwiftUI iOS app target that depends on the core package. Define it with XcodeGen (`project.yml`) instead of committing an `.xcodeproj`, and gitignore the generated project.
4. Add a GitHub Actions workflow:
   - A Linux job that runs `swift test` on the core package.
   - A `macos-latest` job that generates the project with XcodeGen, builds the app for the iOS Simulator with code signing disabled, and runs tests on a simulator.
5. Add a `.gitignore`, a short README covering the Linux / CI / Mac split and how to build on the Mac, and a CLAUDE.md capturing the same workflow conventions.

## Out of scope (future plans)
Health features, HealthKit integration, signing/TestFlight, fastlane, snapshot testing, xtool sideloading, remote SSH builds to the Mac.

## Success criteria
- `swift test` passes locally on Linux for the core package.
- The workflow YAML is valid.
- The macOS CI job is expected to pass once pushed. This can't be verified locally, so note it.
