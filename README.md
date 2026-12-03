# HealthTracker

A multiplatform SwiftUI health tracking app for iOS and macOS (deployment target 27.0 for both). The logic lives in a Foundation-only Swift package, `HealthCore`, so it can be built and tested on Linux. The SwiftUI app is a thin shell around it.

This is early scaffolding. HealthCore has a daily summary type with tests, and the app is a minimal placeholder.

## Where things run

| Where | What runs | Status |
| --- | --- | --- |
| Linux VM | `swift test` for HealthCore | Verified locally |
| GitHub Actions | HealthCore tests on Linux, then the app's tests on an iOS Simulator and on macOS | Runs on every push and PR at https://github.com/deviantintegral/healthtracker/actions |
| Mac | Generate the project, open it in Xcode, run the app | Not yet tried |

Nothing that imports SwiftUI or other Apple frameworks can be built on Linux. App and UI code can only be checked by CI or on a Mac.

## Linux setup

1. Install Swift with swiftly: https://www.swift.org/install/linux/. The package was developed with Swift 6.4.3 (swift-tools-version 6.0).
2. Run the tests:

   ```sh
   cd Packages/HealthCore
   swift test
   ```

The tests use Swift Testing.

## Mac setup

1. Install Xcode 27.
2. Install XcodeGen: `brew install xcodegen`.
3. From the repo root, run `xcodegen generate`. This creates `HealthTracker.xcodeproj` from `project.yml`.
4. Open `HealthTracker.xcodeproj`, choose the `HealthTracker` scheme, pick an iOS Simulator or "My Mac", and run.

Re-run `xcodegen generate` after changing `project.yml` or adding or removing source files. The generated project is not committed.

### Running on your own iPhone

There is no paid Apple Developer account, so there is no TestFlight. You can still install on your own device:

1. In Xcode, select the `HealthTracker` target, then Signing & Capabilities.
2. Sign in with a free Apple ID and set Team to your "Personal Team".
3. Connect the iPhone and run.

Builds signed this way expire after 7 days and must be reinstalled. You may need to change the bundle ID (`ca.furrypaws.healthtracker`) if Xcode reports it is unavailable. Regenerating the project resets signing settings.

## CI

Workflow: `.github/workflows/ci.yml`, run on pull requests and on pushes to `main`. No secrets and no signing identity are used.

- `linux`: runs in the `swift:6.4` container and runs `swift test` in `Packages/HealthCore`.
- `macos`: runs on the GitHub-hosted `xcode-27` runner image and selects Xcode 27.2. It installs XcodeGen, generates the project, then runs `xcodebuild test` for the `HealthTracker` scheme on an iOS Simulator (`CODE_SIGNING_ALLOWED=NO`) and on macOS (ad-hoc signing, `CODE_SIGN_IDENTITY=-`).
  The macOS tests run first because they need no simulator boot, which takes about 3.5 minutes cold. On pull requests it is skipped when only docs, plans (`.ai/`), `.claude/` or release and Renovate config change; the `changes` job decides, and a skipped job still satisfies the required check.

Other workflows:

- `pr-title.yml` checks that each PR title is a conventional commit. PRs are squash-merged, so the title becomes the commit on `main`.
- `release-please.yml` runs on pushes to `main`. It keeps a release PR open with the next version and `CHANGELOG.md` entry, and creates a tagged GitHub release when that PR is merged. The version is also written to `MARKETING_VERSION` in `project.yml`. It uses the default `GITHUB_TOKEN`, so release PRs don't trigger CI.

Lint workflow changes with `actionlint` (the `xcode-27` label is declared in `.github/actionlint.yaml`). The repository is public, which keeps macOS runner minutes free.

## Layout

```
project.yml                XcodeGen spec (source of truth for the Xcode project)
HealthTracker/             App sources (SwiftUI)
HealthTrackerTests/        App unit tests
Packages/HealthCore/       Foundation-only Swift package (logic and its tests)
.github/workflows/ci.yml   CI
.github/actionlint.yaml    Declares the xcode-27 runner label for actionlint
.ai/strikethroo/           Strikethroo plans and config
.claude/skills/            Strikethroo skills
```

## License

Copyright (C) 2026 Andrew Berry and HealthTracker contributors.

HealthTracker is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [`LICENSE`](LICENSE).

It includes an additional permission under GPLv3 section 7 that allows distribution through app stores such as the Apple App Store, as long as the full source stays freely available under the same terms. See [`LICENSE-EXCEPTION.md`](LICENSE-EXCEPTION.md). Contributions are accepted under the same license and exception.

HealthTracker is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
