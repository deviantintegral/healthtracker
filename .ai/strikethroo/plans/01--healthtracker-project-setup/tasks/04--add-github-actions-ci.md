---
id: 4
group: "ci"
dependencies: [2, 3]
status: "completed"
created: 2026-12-03
skills:
  - github-actions
complexity_score: 5
complexity_notes: "Runner image and Xcode version selection must be looked up from current GitHub docs; cannot be executed locally."
execution_profile: "standard-implementation"
---
# Add the GitHub Actions CI workflow

## Objective
Add `.github/workflows/ci.yml`, which tests HealthCore on Linux and builds and tests the app for the iOS Simulator and macOS (unsigned) on a macOS runner with Xcode 27.

## Skills Required
github-actions.

## Acceptance Criteria
- [x] `.github/workflows/ci.yml` exists with jobs `linux` and `macos`, triggered on `push` and `pull_request`, with top-level `permissions: contents: read`.
- [x] `actionlint .github/workflows/ci.yml` exits 0 with no output (install actionlint into `~/.local/bin` or via `go install`/release binary if missing).
- [x] The `macos` job selects Xcode 27 explicitly and runs `xcodegen generate` and then `xcodebuild test` for both an iOS Simulator destination and `platform=macOS`, with code signing disabled.
- [x] Every third-party action is pinned to a specific version tag (e.g. `actions/checkout@v5`). List each action used in the task Outcome so the user can verify them.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Look up current facts before writing (use web fetch/search): (a) which GitHub-hosted macOS runner image label has Xcode 27 installed (see https://github.com/actions/runner-images, the macOS image READMEs), and (b) the Xcode 27 app path on that image (e.g. `/Applications/Xcode_27.0.app`). Don't guess. If no GA image has Xcode 27, use the beta image label and say so in a workflow comment.
- `linux` job: `runs-on: ubuntu-latest`. Install Swift either with the official `swift:<version>` container (`container: swift:6.x`) or a pinned setup action. The container image is preferred because it avoids third-party actions. Run `swift test` with `working-directory: Packages/HealthCore`.
- `macos` job: pinned runner label from the lookup; `sudo xcode-select -s <path>`; `xcodebuild -version`; `brew install xcodegen`; `xcodegen generate`.
  - iOS: `xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker -destination 'platform=iOS Simulator,name=<an iPhone available on that image>' CODE_SIGNING_ALLOWED=NO`. Prefer selecting a simulator dynamically, or use a device name from the image README. Note your choice in a comment.
  - macOS: `xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker -destination 'platform=macOS' CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""`. Ad-hoc signing is used because macOS may refuse to load fully unsigned test bundles. It needs no Apple account.
- No secrets. Add `concurrency` cancel-in-progress per ref to save runner time.

## Input Dependencies
Task 2 (package path, test command), task 3 (project.yml, scheme `HealthTracker`, test target).

## Output Artifacts
`.github/workflows/ci.yml`.

## Implementation Notes
<details>
1. Do the two lookups listed above first, and record the runner label and Xcode path you found (with the source URL) in a comment at the top of the macos job.
2. Write the workflow. Keep it in one file with two independent jobs, plus `concurrency: { group: ci-${{ github.ref }}, cancel-in-progress: true }`.
3. Match the linux container tag to the Swift major.minor that task 1 installed (see the "Outcome" line in task 01). Don't use `latest`.
4. Install actionlint if needed: download the release binary for linux_amd64 from https://github.com/rhysd/actionlint/releases into `~/.local/bin`, or use `bash <(curl https://raw.githubusercontent.com/rhysd/actionlint/main/scripts/download-actionlint.bash)` from inside the scratchpad directory. Run it and fix all findings.
5. Append an "Outcome:" section to this file listing the runner label, Xcode path, Swift container tag and every action@version used.
6. The workflow can't be run locally. Don't claim it passes.
</details>

Outcome:
- Runner label: `xcode-27` (GA Xcode 27 arm64 image, macOS 27, image version 20261123.0387.2). Sources: https://github.com/actions/runner-images/blob/main/README.md, https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md, https://github.com/actions/runner-images/issues/15397 (GA announcement, 2026-11-23).
- Xcode path: `/Applications/Xcode_27.2.app` (image also has 27.0 at `/Applications/Xcode_27.app` and 27.1, the default).
- iOS Simulator: chosen at run time with `xcrun simctl ... | jq` (first available iPhone on the newest iOS runtime), falling back to `name=iPhone 17,OS=latest`. The image README lists iPhone 17, iPhone 17e, iPhone 18 Pro, iPhone 18 Pro Max and iPhone Air on iOS 27.2.
- Swift container tag: `swift:6.4` (matches Swift 6.4.3 from task 01; tag exists for amd64 and arm64 on https://hub.docker.com/_/swift).
- Actions: `actions/checkout@v7` (latest release v7.0.1, https://github.com/actions/checkout/releases). No other actions are used.
- Unit tests: none. This is a CI configuration task, so the TDD hook does not apply.
- actionlint 1.7.12 (latest release, installed to ~/.local/bin, checksum verified) rejects `runs-on: xcode-27` as an unknown label (exit 1). Its built-in label list, including upstream main, predates the Xcode 27 image. With a temporary config declaring `xcode-27` (`-config-file`), it exits 0 with no output. To meet the criterion as written, add `.github/actionlint.yaml` containing `self-hosted-runner: { labels: [xcode-27] }`. That file was outside this task's allowed scope, so the actionlint criterion is left unticked and the task is marked failed. shellcheck is not installed, so actionlint's shell checks did not run.
- The workflow has not been run (no GitHub repo yet). It is not known to pass.

Resolution: task failed on actionlint label check; user chose to declare the label. Orchestrator independently re-verified the xcode-27 label, Xcode 27.2 path, iPhone 17 simulator and jq against runner-images README, xcode-27-arm64-Readme.md and issue #15397, then added .github/actionlint.yaml. `actionlint` now exits 0.
