---
id: 2
group: "testflight-workflow"
dependencies: [1]
status: "completed"
created: 2026-12-22
skills:
  - github-actions
  - apple-code-signing
complexity_score: 6
complexity_notes: "Two skills and an external system (App Store Connect) that can only be exercised with the user's secrets; kept as one task because archive, check and upload share one keychain and job, and splitting would duplicate the signing setup."
execution_profile: "standard-implementation"
---
# TestFlight upload workflow

## Objective
Add `.github/workflows/testflight.yml`, which archives, signs, checks and uploads the iPhone app (with the watch app) and the Mac app to TestFlight, started by hand on `main` (`workflow_dispatch`) or by another workflow (`workflow_call` with a `sha` input), and only after the user approves the `testflight` environment.

## Skills Required
GitHub Actions (reusable workflows, environments, secrets), Apple code signing (keychains, provisioning profiles, `xcodebuild archive`/`-exportArchive`, `codesign`, `altool`).

## Acceptance Criteria
- [x] Triggers: `workflow_dispatch` (the job fails at once unless `github.ref == 'refs/heads/main'`) and `workflow_call` with a required string input `sha`. Never `pull_request`/`push`.
- [x] One job, `runs-on: xcode-27`, `environment: testflight`, `permissions: contents: read`, a `concurrency` group (no cancel-in-progress) so uploads never overlap. Checks out `inputs.sha` when called, else `github.sha`. Uses `./.github/actions/setup-xcode` like CI.
- [x] A first step fails with a clear message naming each missing secret. Secrets (environment-level only): `APPLE_TEAM_ID`, `DISTRIBUTION_CERTIFICATE_P12` (base64), `DISTRIBUTION_CERTIFICATE_PASSWORD`, `MAC_INSTALLER_CERTIFICATE_P12` (base64), `MAC_INSTALLER_CERTIFICATE_PASSWORD`, `PROFILE_IOS_APP`, `PROFILE_WATCH_APP`, `PROFILE_WATCH_WIDGETS`, `PROFILE_MAC_APP` (base64 `.mobileprovision`/`.provisionprofile`), `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (base64 or raw .p8). The names are the contract for task 4's guide.
- [x] Creates a temporary keychain with a random password, imports both certificates, adds it to the search list, installs the four profiles (by UUID read with `security cms -D`), and an `if: always()` step deletes the keychain, profiles and key file.
- [x] Runs `xcodegen generate`, then `xcodebuild archive` for iOS (`generic/platform=iOS`) and macOS (`generic/platform=macOS`) in Release with `HEALTHTRACKER_CLOUDKIT=YES HEALTHTRACKER_PCC=NO DEVELOPMENT_TEAM=$APPLE_TEAM_ID CODE_SIGN_STYLE=Manual CURRENT_PROJECT_VERSION=<build>` where `<build>` is one increasing number for every target (e.g. `$(date -u +%Y%m%d%H%M)`), and the right `PROVISIONING_PROFILE_SPECIFIER`/`CODE_SIGN_IDENTITY` per target (pass via an export-options plist and/or per-target settings; manual signing of three iOS targets needs per-target profiles: prefer `-exportArchive` with `signingStyle=manual` and a `provisioningProfiles` map keyed by bundle ID, archiving with automatic-off signing that `-exportArchive` re-signs, or set `PROVISIONING_PROFILE_SPECIFIER` per target through `project.yml`-free command-line means the implementer verifies).
- [x] Exports with `method = app-store-connect` (an `.ipa` and a `.pkg`), using export-options plists written by the workflow (or committed under `.github/testflight/`) with `teamID`, `signingStyle = manual`, the provisioning profile map for `ca.furrypaws.healthtracker.app`, `….app.watchkitapp`, `….app.watchkitapp.widgets` (iOS) and `ca.furrypaws.healthtracker.app` (macOS), and `installerSigningCertificate` for macOS.
- [x] A Check step fails before upload unless, from the exported apps (`codesign -d --entitlements :-`): iOS `aps-environment` is `production`; macOS `com.apple.developer.aps-environment` is `production`; `com.apple.developer.icloud-container-environment` is `Production`; `iCloud.ca.furrypaws.healthtracker` is in the container identifiers; the Mac app inside the `.pkg` (expand with `pkgutil --expand-full`) has `Contents/embedded.provisionprofile`.
- [x] Uploads with `xcrun altool --upload-app -t ios` and `-t macos`, authenticated by the API key (`--apiKey`/`--apiIssuer` with the .p8 in `~/.appstoreconnect/private_keys/AuthKey_<id>.p8`, or `--p8-file-path` if `altool --help` on the runner documents it; record which in a comment).
- [x] Third-party actions pinned by SHA (reuse the SHAs already in `ci.yml`). `actionlint .github/workflows/testflight.yml` reports nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Runner `xcode-27` and `./.github/actions/setup-xcode` as in `.github/workflows/ci.yml` (macos job ~line 448).
- Release builds after task 1 use `ca.furrypaws.healthtracker.app`, `….app.watchkitapp`, `….app.watchkitapp.widgets`; App Group `group.ca.furrypaws.healthtracker.watch`; iCloud container `iCloud.ca.furrypaws.healthtracker`. `HEALTHTRACKER_CLOUDKIT=YES` picks `HealthTracker-CloudKit-iOS/macOS.entitlements` (`Config/HealthTracker.xcconfig`).
- The Mac app is the same `HealthTracker` target built for macOS (multiplatform), with the same bundle ID as iOS.
- Do not pass `secrets:` from a caller: the job reads environment secrets itself.

## Input Dependencies
Task 1 (Release IDs, `ITSAppUsesNonExemptEncryption`).

## Output Artifacts
`.github/workflows/testflight.yml` (and any export-options files). Its secret names and trigger inputs are used by task 3 (caller) and task 4 (guide).

## Implementation Notes
<details>
<summary>Guidance</summary>

- Workflow `on:` block: `workflow_dispatch: {}` and `workflow_call: { inputs: { sha: { type: string, required: true } } }`. In a called workflow `github.event_name` is the caller's (`push`), so detect the call by `inputs.sha != ''`.
- Checkout: `ref: ${{ inputs.sha || github.sha }}`.
- Keychain sketch:
  ```sh
  KEYCHAIN="$RUNNER_TEMP/testflight.keychain-db"; PW=$(openssl rand -hex 24)
  security create-keychain -p "$PW" "$KEYCHAIN"
  security set-keychain-settings -lut 21600 "$KEYCHAIN"
  security unlock-keychain -p "$PW" "$KEYCHAIN"
  echo "$DISTRIBUTION_CERTIFICATE_P12" | base64 --decode > "$RUNNER_TEMP/dist.p12"
  security import "$RUNNER_TEMP/dist.p12" -k "$KEYCHAIN" -P "$DISTRIBUTION_CERTIFICATE_PASSWORD" -T /usr/bin/codesign -T /usr/bin/productbuild -T /usr/bin/security
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$PW" "$KEYCHAIN"
  security list-keychains -d user -s "$KEYCHAIN" $(security list-keychains -d user | tr -d '"')
  ```
  Profiles: decode, `uuid=$(security cms -D -i f | plutil -extract UUID raw -)`, copy to `~/Library/MobileDevice/Provisioning Profiles/$uuid.mobileprovision` (and `.provisionprofile` for macOS; also copy to `~/Library/Developer/Xcode/UserData/Provisioning Profiles/` for newer Xcode). Record profile names (`plutil -extract Name raw`) for `PROVISIONING_PROFILE_SPECIFIER`.
- Manual signing for multiple targets from the command line: a reliable pattern is archive with `CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=… CODE_SIGN_IDENTITY="Apple Distribution"` and per-target profiles. Command-line `PROVISIONING_PROFILE_SPECIFIER` applies to all targets, which breaks multi-target archives. Options: (a) archive with `CODE_SIGNING_ALLOWED=NO`... (not valid for export) — avoid; (b) generate a small xcconfig in `$RUNNER_TEMP` with `PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*]` keyed per target is impossible in xcconfig; (c) preferred: `xcodebuild archive ... -allowProvisioningUpdates` is NOT allowed (needs Admin key/cloud signing, out of scope). Practical approach: pass `-xcconfig` is global too. So set per-target specifiers via environment-driven build settings in `project.yml` Release config, e.g. `PROVISIONING_PROFILE_SPECIFIER: $(HEALTHTRACKER_PROFILE_APP)` on the app target, `$(HEALTHTRACKER_PROFILE_WATCH)` on the watch, `$(HEALTHTRACKER_PROFILE_WIDGETS)` on widgets (empty by default so automatic/local builds are unaffected), and the workflow passes `HEALTHTRACKER_PROFILE_APP="…"` etc. on the command line. If you take this route, edit `project.yml` (Release config only, empty defaults), keep default/CI Debug builds unchanged, and say so in your report. For macOS use the Mac profile name for `HEALTHTRACKER_PROFILE_APP` in the macOS archive invocation.
- Export: `xcodebuild -exportArchive -archivePath … -exportPath … -exportOptionsPlist …`. Write plists with `plutil -create xml1` / `plutil -insert` or a heredoc.
- Check entitlements: `codesign -d --entitlements :- "Payload/HealthTracker.app"` after unzipping the ipa; `plutil -extract aps-environment raw -`. For the pkg: `pkgutil --expand-full x.pkg out` then find `HealthTracker.app` and check `Contents/embedded.provisionprofile` and its entitlements.
- Upload: `xcrun altool --upload-app -f HealthTracker.ipa -t ios --apiKey "$ASC_KEY_ID" --apiIssuer "$ASC_ISSUER_ID"` with the key at `~/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8`. Add a comment that the flags were checked against `altool --help` and say in your report that they are unverified until the runner runs it (the Linux VM has no altool).
- Keep the workflow readable: comment each step's why, like `ci.yml`.
- `actionlint` is installed in the VM; run it. You cannot run the workflow; say so.
</details>

## Execution Notes

Implemented and checked without signing; the workflow has not been run (no secrets or `testflight` environment yet), so signing, export, the Check step on real output and the upload are unverified.

Open blocker for the first iOS upload, outside this task: an unsigned Release archive warns that the iOS app has no launch screen and doesn't support all interface orientations, which App Store Connect is expected to refuse.

