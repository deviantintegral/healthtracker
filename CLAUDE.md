# CLAUDE.md

Multiplatform SwiftUI app (iOS + macOS) with its logic in a Foundation-only Swift package. See README.md for setup.

## Conventions

- Put logic in `Packages/HealthCore`. It must not import Apple-only frameworks (SwiftUI, HealthKit, etc.), so it builds and tests on Linux.
- The Xcode project is generated. Edit `project.yml` and run `xcodegen generate`. Never commit `*.xcodeproj` or `*.xcworkspace`.
- Run `swift test` in `Packages/HealthCore` before pushing.
- App and UI code (`HealthTracker/`, `HealthTrackerTests/`) can't be built in the Linux VM. It is only verified by CI or on a Mac. Say so rather than claiming it works.
- Deployment targets: iOS 27.0 and macOS 27.0. Bundle ID: `ca.furrypaws.healthtracker`.
- There is no paid Apple Developer account. CI does no real signing (no TestFlight, no secrets).
- CI (`.github/workflows/ci.yml`) has never run because the GitHub repo doesn't exist yet. Lint workflow changes with `actionlint`.
- Plans live in `.ai/strikethroo` and are run with the `/st-*` skills. Don't ignore or delete those files.

## Commands

```sh
# Linux or Mac: HealthCore tests
cd Packages/HealthCore && swift test

# Mac: generate the project
xcodegen generate

# Mac: tests on the iOS Simulator (CI picks the simulator at run time; use any available iPhone)
xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
  CODE_SIGNING_ALLOWED=NO

# Mac: tests on macOS
xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""
```
