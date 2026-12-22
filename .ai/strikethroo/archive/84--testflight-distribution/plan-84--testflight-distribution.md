---
id: 84
summary: "Upload signed iPhone (with watch) and Mac builds to TestFlight for internal testers from release-please releases and approved manual runs, and give Debug builds a separate '.dev' identity"
created: 2026-12-19
---

# Plan: TestFlight Distribution

## Original Work Order

> Then, I want to wire things up to testflight. I don't have my dev account yet though. Let's use /st-create-plan to work through this. In particular, I'm wondering if it is reasonable and secure to have release please PRs deploy to testflight. I'm not sure what the best practices are in the apple ecosystem. Also, I'm not clear on if I can easily switch between a local build and testflight or not. And, are there limits on how often I can push builds? Manual review processes I need to consider?

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which apps go to TestFlight? | User: **iPhone and Mac**, so iCloud sync between them can be tested. The Apple Watch app and its widget extension ship inside the iPhone build. |
| What uploads a build? | User: **a merged release-please release, plus a manual run on `main`**. Both wait for the user's approval in a protected `testflight` environment. The unmerged release PR never uploads: its branch isn't protected like `main`, and the version isn't final until the merge. |
| Can local and TestFlight builds be installed together? | User: **yes, side by side**. Debug builds get a `.dev` bundle ID and the display name "HealthTracker Dev"; Release builds keep `ca.furrypaws.healthtracker.app` (see the 2026-12-22 refinement). |
| Is backwards compatibility needed for existing Debug installs? | User (approved scope): **no migration**. Data in today's Xcode-installed app stays with the `ca.furrypaws.healthtracker.app` ID, which the TestFlight app takes over; Dev starts empty. |
| Who tests? | User: **internal testers only** (App Store Connect users on the team, up to 100). No Beta App Review, no external groups, no public link. |
| How does CI sign? | User: **distribution certificates and provisioning profiles stored as secrets**, plus an App Store Connect API key with the lowest role that can upload. No cloud signing: it needs an Admin-role key. |
| What happens before the paid account exists? | User: **wait for the account**. This plan is written now and executed only once the Apple Developer Program membership is active, so every step can be checked against the real account. |
| Private Cloud Compute in TestFlight builds? | User: **no**. TestFlight builds set `HEALTHTRACKER_CLOUDKIT=YES` and `HEALTHTRACKER_PCC=NO`. |
| Execution gate | ~~Blocked until the user has a paid Apple Developer Program membership.~~ The user confirmed the membership is active on 2026-12-22. |
| Refinement 2026-12-19 (user): does plan 84 wait for plan 85 (encrypting synced data)? | **Only the schema deploy waits.** Plan 84 runs as soon as the paid account exists. Its "deploy the CloudKit schema to Production" step and success criterion 3 (iPhone↔Mac sync) wait until plan 85 has merged and its manual CloudKit check has passed. Reason: an attribute's encryption can't change after it is promoted to Production (Apple, `allowsCloudEncryption`). |
| Refinement 2026-12-19 (user): how is the Development schema made complete before promotion? | **A Debug-only launch argument that initialises the full CloudKit Development schema, owned by plan 85.** Plan 84's guide runs it from a `main` Debug build, checks in CloudKit Console that every field exists and is encrypted, then deploys to Production. |
| Refinement 2026-12-19 (user): what if a bundle ID or App Group is still held by the free Personal Team? | **Keep the current IDs.** The guide says to stop Personal Team installs at least 7 days before registering, register the IDs and App Groups first, and contact Apple Developer Support if any is refused. The plan pauses if they're refused. Whether the paid enrolment uses the same Apple Account as the Personal Team is a setup-time check, not a blocker. |
| Refinement 2026-12-19 (auto-resolved): which API key role can upload? | **Developer.** Apple's "Upload builds" help lists Account Holder, Admin, App Manager or Developer. The guide confirms it at setup. |
| Refinement 2026-12-19 (auto-resolved): which upload tool? | **`xcrun altool --upload-app` with API key authentication.** Apple's current upload-tools page documents it with no deprecation, and Xcode 27's release notes don't mention altool. The implementer checks the key flags in `altool --help`. |
| Refinement 2026-12-22 (user): the free Personal Team kept `ca.furrypaws.healthtracker`. | **Superseded the 2026-12-19 "keep the current IDs" row.** The paid team was refused the ID, so PR #376 moved Release to `ca.furrypaws.healthtracker.app`, `….app.watchkitapp` and `….app.watchkitapp.widgets` (also updating `ui-test-budget.sh` and its fixtures, and making `guest-run.sh` clean both IDs). The user's iPhone already runs a paid-team Debug build under `.app`. |
| Refinement 2026-12-22 (user): which Debug ID? | **`ca.furrypaws.healthtracker.app.dev`**, `….app.dev.watchkitapp` and `….app.dev.watchkitapp.widgets`: everything stays under the Release ID's prefix, and the free team never registered them. |
| Refinement 2026-12-19 (auto-resolved): does a Mac app sharing the iPhone app's bundle ID work with TestFlight? | **Yes, documented.** Apple's TestFlight overview lists macOS, and its universal purchase help has a macOS app use the iOS app's bundle ID and app record ("Add Platform"). |

## Executive Summary

This plan lets the user install real, signed builds of HealthTracker from TestFlight on their iPhone, Apple Watch and Mac, which is the only way to test iCloud sync between devices against CloudKit's production environment. A new GitHub Actions workflow archives, signs and uploads both apps. It runs when release-please tags a release, or when the user starts it by hand on `main`. In both cases the job waits in a protected `testflight` environment until the user approves it, and only then can it read the signing secrets.

The approach follows the least-privilege pattern: the workflow imports a distribution certificate and provisioning profiles into a temporary keychain and uploads with a Developer-role API key that can't manage users or apps. Builds go to internal testers only, so they skip Beta App Review and need no privacy policy page yet. Debug builds move to a separate `.dev` identity, so a local build and the TestFlight build can sit side by side on the same device, each with its own data.

Uploads can start as soon as the paid account exists. Deploying the CloudKit schema to Production waits for plan 85 (encrypting synced data), because encryption can't be added to a field once it's in Production (see the refinement rows above). Until then TestFlight builds work but don't sync. The answers to the user's questions are recorded in Background below (uploads from releases, switching builds, upload limits, review), so the setup guide and this plan agree.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No paid account; CI does no real signing and keeps no secrets (CLAUDE.md). | A `testflight` workflow signs and uploads iPhone and Mac builds, using secrets held in a protected environment. | The user wants to test iCloud sync and real-device behaviour from TestFlight. |
| release-please tags releases; nothing happens after the tag. No release exists yet (manifest `0.0.0`). | The release-please workflow calls the TestFlight workflow when a release is created; a manual `workflow_dispatch` on `main` does the same. | A release created with the default `GITHUB_TOKEN` can't trigger another workflow, so the call must come from the release-please workflow itself. |
| `release-please.yml` grants `contents`, `issues` and `pull-requests` write at workflow level. | Those permissions move to the `release-please` job; the TestFlight call job gets `contents: read`. | A called workflow inherits its caller job's token permissions and can only lower them. |
| Debug and Release both use `ca.furrypaws.healthtracker.app` (and `.watchkitapp`, `.watchkitapp.widgets`). | Debug uses `ca.furrypaws.healthtracker.app.dev`, `.app.dev.watchkitapp` and `.app.dev.watchkitapp.widgets`, named "HealthTracker Dev", with its own App Group; Release is unchanged. | Local builds and TestFlight builds can be installed together. |
| `CURRENT_PROJECT_VERSION` is fixed at `1`. | The upload workflow sets one build number for the app, watch app and widgets, always higher than the last upload. | App Store Connect rejects a repeated build number for a version, and the watch app's build number must match its iPhone app. |
| No export compliance key; each upload would ask the encryption question. | `ITSAppUsesNonExemptEncryption` is `NO` (a Boolean) in every shipped target. | The app uses only Apple's exempt encryption, and the question would otherwise block each build in App Store Connect. |
| iCloud entitlements are chosen by `HEALTHTRACKER_CLOUDKIT` from an uncommitted `Local.xcconfig`. | The upload workflow passes `HEALTHTRACKER_CLOUDKIT=YES` on the command line; the default build stays without iCloud. | TestFlight must test iCloud, but the default and CI builds must still build without an account. |
| No CloudKit schema exists in Production. | After plan 85 merges, the guide initialises the full Development schema from `main`, checks it, and deploys it to Production. | Production has no just-in-time schema, and its fields can't change encryption or be removed later. |

### Background

**Is it reasonable and secure to deploy from release-please?** Yes, from the merged release on `main`, not from the release PR. The PR's branch can be force-updated by release-please and isn't protected like `main`, and its version isn't final until it merges. The secure pattern on GitHub is:
- secrets stored only in a `testflight` environment, never as repository secrets;
- the environment limited to `main` and requiring the user's approval;
- third-party actions pinned by SHA, as the repo already does;
- no secrets in any `pull_request` workflow.

The repo is public, so required reviewers are available on the free plan. "Prevent self-review" must stay off, because the user is the only reviewer. Apple has no OIDC federation, so the API key and certificates are long-lived secrets. The approval gate and the narrow key role limit what a leak could do.

**Can I switch between a local build and TestFlight?** With one bundle ID, installing a TestFlight build replaces the Xcode build. Local data is kept, but the two talk to different CloudKit environments (Xcode builds use development, TestFlight uses production). With the `.dev` identity they're separate apps with separate local data, Health permissions and App Groups. What they share, and what keeps it apart:
- **CloudKit:** both use the `iCloud.ca.furrypaws.healthtracker` container, but Debug uses its development environment and TestFlight its production one, so their synced data never mixes.
- **Synced preferences** (`NSUbiquitousKeyValueStore`): these have no development and production split. They stay separate only because the key-value store identifier is `$(TeamIdentifierPrefix)$(CFBundleIdentifier)`, which differs between the two apps.
- **Apple Health:** the app counts any sample with a sync identifier in its namespace (`ca.furrypaws.healthtracker.…`) as its own (`isOwnSample`). Both apps use that namespace. So on one iPhone, Dev and TestFlight never import each other's weights, but each writes its own food and weights, giving duplicates. The guide says to leave Health off in Dev unless testing Health itself.
- **Files and Siri:** both apps export the same backup and recipe file types and carry the Siri alternative name "Health Tracker". Opening a backup or asking Siri may reach either app. No code change; the guide notes it.

**Are there upload limits?** Apple documents no daily limit on uploads. Builds expire 90 days after upload. Build numbers must not repeat within a version. Beta App Review (external testing only, which this plan doesn't use) is capped at 6 submissions per 24 hours.

**What manual review applies?** For internal testers, none: a build is available minutes after Apple finishes processing it. One-time manual steps in App Store Connect and the developer portal:
- create the app record, with the macOS platform added to the iOS record;
- register the identifiers, App Groups and iCloud container;
- add testers;
- deploy the CloudKit schema to Production before the first TestFlight build can sync (after plan 85).

External testing, if ever wanted, needs Beta App Review for each version's first build, plus a beta description, feedback email and privacy policy URL. Once App Review approves both platforms, the app is a universal purchase and a platform can't be removed. That doesn't apply to internal TestFlight builds.

Facts from research on 2026-12-19 (Apple's App Store Connect help, Core Data and CloudKit documentation, the Xcode 27 release notes, GitHub's workflow docs). The ones that rest only on Apple's developer forums are flagged as risks below.

## Architectural Approach

```mermaid
flowchart LR
  RP[release-please workflow on main] -- release_created, sha --> TF[TestFlight workflow]
  WD[Manual run on main] --> TF
  TF --> ENV{testflight environment: user approves}
  ENV --> KC[Temporary keychain: certificates and profiles]
  KC --> IOS[Archive and export iPhone + watch]
  KC --> MAC[Archive and export Mac .pkg]
  IOS --> CHK[Check entitlements and profiles]
  MAC --> CHK
  CHK --> UP[altool upload with Developer-role key]
  UP --> ASC[TestFlight internal testers]
  P85[Plan 85 merged + schema initialised] -.-> PROD[Guide: deploy CloudKit schema to Production]
  PROD -.-> SYNC[iPhone and Mac sync]
```

### Debug app identity
**Objective**: Let a local Debug build and the TestFlight build be installed on the same iPhone, watch and Mac.

`project.yml` gives the Debug configuration `.dev` bundle IDs for the app and its watch app and widgets. Release keeps today's IDs.
- The display name becomes "HealthTracker Dev".
- The watch app's `INFOPLIST_KEY_WKCompanionAppBundleIdentifier` becomes the `.dev` app ID in Debug. The watch app's ID stays prefixed by its iPhone app's ID, as watchOS requires.
- The watch App Group gets its own Debug value in `Config/HealthTrackerWatch.xcconfig`, still overridable from `Local.xcconfig`.
- The iCloud container is shared by both configurations.

These must follow the Debug ID, because Debug is what CI and the Mac VMs build and test:
- `.github/scripts/ui-test-budget.sh`: its launch regex is anchored (`Launch ca\.furrypaws\.healthtracker\.app *$`), so a `.app.dev` launch would silently count as 0. Update it with its fixtures, its comment, `.github/scripts/ui-test-budget.txt` and README "UI test budget".
- `scripts/mac-vm/guest-run.sh` (`app_ids`): it removes the Mac app's container and the simulator install before tests. Add the `.app.dev` ID first and keep the older IDs (other branches still build under them). Without it, it would wipe the wrong one, bringing back the "unknown model version" crash. Update `docs/mac-vm.md` too.
- CLAUDE.md's bundle ID line.

Leave these unchanged: Logger subsystems, the Health sync namespace (`HealthSyncIdentifier.namespace`), exported UTTypes, Darwin notification names, the iCloud container ID, and the watch Info.plist's `CFBundleURLName` (a label only). CI's Debug builds and tests must stay green.

### Build number and export compliance
**Objective**: Make every upload acceptable to App Store Connect without manual answers.

The workflow sets `CURRENT_PROJECT_VERSION` on the `xcodebuild` command line. It uses a number that only goes up across both triggers, such as a UTC timestamp, and the same value for the app, watch app and widgets. The committed default stays `1`. `MARKETING_VERSION` keeps coming from release-please. A manual run between releases uploads `main` under the current marketing version with a newer build number. `ITSAppUsesNonExemptEncryption = NO` is added as a Boolean to the app, watch app and widgets through `project.yml`, keeping `HealthTracker/Info.plist` preprocessor-safe.

### TestFlight workflow
**Objective**: Archive, sign and upload both apps only after the user's approval.

A new `.github/workflows/testflight.yml` can be started two ways:
- **By hand:** `workflow_dispatch`, accepted only on `main`.
- **From release-please:** through `workflow_call` when `release_created` is true. The release-please step gets an `id`, and its job exposes `release_created` and `sha` as job outputs. `sha` is the commit the release was tagged at: the merged release PR's commit on `main`. The calling job passes it as an input, and the TestFlight job checks that commit out. It doesn't use the run's `github.sha`, which can be a later commit if release-please creates the release on a later push.

Tags will likely look like `healthtracker-v0.1.0`: the release branch is `release-please--branches--main--components--healthtracker`, so tags include the component. The workflow doesn't depend on the tag format.

Its job:
- **Where:** runs on the same `xcode-27` runner as CI's Apple jobs, in the `testflight` environment, with `permissions: contents: read` and a concurrency group so two uploads never overlap.
- **Secrets:** the job declares `environment: testflight` and reads the environment's secrets itself. `workflow_call` can't pass environment secrets, so the caller passes none (no `secrets: inherit`), and no signing secret exists at repository level. The environment's `main` rule covers both triggers, because a called workflow runs with its caller's `refs/heads/main`.
- **Keychain:** creates a temporary keychain with a random password and imports the Apple Distribution and Mac Installer Distribution certificates. It installs the App Store provisioning profiles: iPhone app, watch app, watch widgets, Mac app.
- **Build:** runs `xcodegen generate`, then archives with `HEALTHTRACKER_CLOUDKIT=YES`, `HEALTHTRACKER_PCC=NO`, manual signing, the team ID and the build number. It exports with `method=app-store-connect`: an `.ipa` for iOS (containing the watch app) and a `.pkg` for macOS.
- **Check:** before uploading, confirms from the exported apps (`codesign -d --entitlements :-`):
  - `aps-environment` (iOS) and `com.apple.developer.aps-environment` (macOS) are `production`;
  - `com.apple.developer.icloud-container-environment` is `Production`;
  - the iCloud container is present;
  - the Mac app in the `.pkg` has an embedded provisioning profile, which TestFlight requires.
- **Upload:** `xcrun altool --upload-app -t ios` and `-t macos`, authenticated with the API key. The implementer confirms the key flags (`--apiKey`/`--apiIssuer` or `--p8-file-path`) with `altool --help` on the runner's Xcode.
- **Cleanup:** always deletes the keychain, profiles and key file, even on failure.

The workflow fails early with a clear message if any secret is missing. It never runs on pull requests. It runs no tests: CI has already tested `main`.

In `release-please.yml`, the workflow-level permissions move onto the `release-please` job unchanged. A new job calls the TestFlight workflow with `contents: read`, because a called workflow can only lower its caller job's permissions. Both workflows pass `actionlint`.

### Setup guide
**Objective**: Give the user one ordered checklist for the manual steps no workflow can do.

A new `docs/testflight.md` covers:
- **Personal Team IDs:** the free team still holds `ca.furrypaws.healthtracker`, which is why the app is `ca.furrypaws.healthtracker.app`. If an App Group is refused as unavailable, set another in `Local.xcconfig` and change the committed default.
- joining the Apple Developer Program, and the team ID;
- **registering first:** the six bundle IDs (three Release, three Debug), both App Groups, and the iCloud container with iCloud enabled on both app IDs. If Apple refuses any as unavailable, stop and ask the user (see the refinement rows);
- creating the App Store Connect app record for `ca.furrypaws.healthtracker.app`, then adding the macOS platform to it;
- creating the two distribution certificates and the four App Store profiles;
- creating a team API key with the **Developer** role (confirmed at setup time and written down);
- creating the `testflight` environment: the user as required reviewer, self-review allowed, deployment limited to `main`, secrets in the environment only;
- the secret names and how to encode each;
- **deploying the CloudKit schema to Production, only after plan 85 has merged and its manual CloudKit check has passed:**
  - run plan 85's Debug-only schema launch argument from a `main` Debug build with iCloud on;
  - check in CloudKit Console that every model field exists and is encrypted as plan 85 specifies, with nothing left over from other branches;
  - deploy to Production;
  - CLAUDE.md's additive-only rule applies from then on;
- adding internal testers;
- renewing certificates and profiles each year, and rotating the key;
- switching between Dev and TestFlight builds: the Apple Health caveat, and that files and Siri may reach either app.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Entitlements in the export**: the committed entitlements say `aps-environment` = `development`. Forum reports agree that a distribution-profile export writes `production` whatever the file says, but Apple doesn't document it.
    - **Mitigation**: the workflow's Check step reads the exported entitlements and profile and fails before uploading if push, the CloudKit environment, the iCloud container or the Mac profile is wrong.
- **macOS TestFlight details**: Apple documents a Mac app sharing the iPhone app's bundle ID and app record, and TestFlight for macOS. It hasn't been tried with this project.
    - **Mitigation**: the first upload is checked by hand (manual-testing issue).
- **Upload tool**: altool is documented today, but its API key flags aren't on Apple's upload-tools page, and early Xcode 27 releases had upload problems (forum reports).
    - **Mitigation**: the implementer confirms the flags with `altool --help` on the runner and records the command in the guide.
- **IDs held by the free Personal Team**: a Personal Team can't delete its App IDs or App Groups. It did keep `ca.furrypaws.healthtracker` (hence `.app`). The watch App Group `group.ca.furrypaws.healthtracker.watch` may be held too, if a watch build was ever signed by the free team.
    - **Mitigation**: the guide registers every ID and group first; a refused group is replaced in `Local.xcconfig` and then in the committed default.
- **Incomplete or wrong Production schema**: SwiftData creates Development fields lazily, so fields never written may be missing. Production fields can't change encryption or be removed.
    - **Mitigation**: the Production deploy waits for plan 85. The guide initialises the full schema with plan 85's launch argument and checks it in CloudKit Console first.
</details>

<details>
<summary>Security Risks</summary>

- **Leaked signing secrets**: a leaked certificate could sign builds as the team, and a leaked key could upload builds.
    - **Mitigation**:
      - environment-only secrets, released after the user's approval and only on `main`;
      - a Developer-role API key;
      - `contents: read` for the TestFlight job and the job that calls it;
      - a temporary keychain deleted on every run;
      - actions pinned by SHA;
      - no secrets on pull requests;
      - the guide explains how to revoke and rotate each secret.
</details>

<details>
<summary>Policy Risks</summary>

- **Guideline 5.1.3(ii)**: "Apps … may not store personal health information in iCloud." Internal TestFlight builds aren't reviewed, so this plan isn't blocked.
    - **Mitigation**: plan 85 encrypts the synced data, and this plan's Production schema deploy waits for it.
- **Privacy policy**: Apple's guidelines ask every app for a privacy policy link. Internal testing doesn't need one.
    - **Mitigation**: the setup guide lists it as a prerequisite for external testing.
</details>

<details>
<summary>Implementation Risks</summary>

- **The plan can't be verified without the account**: signing and uploading can only be tested with real credentials.
    - **Mitigation**: the plan is executed only after the account exists. Its PR is checked by a real approved upload before it is marked ready.
- **Debug identity breaks CI or tests**: scripts that hard-code the bundle ID (`ui-test-budget.sh`, `guest-run.sh`) would quietly misreport or clean the wrong container.
    - **Mitigation**: update the files listed under Debug app identity, search for the ID again, run `run.sh build` and the changed gate tests on a Mac VM, and wait for full CI.
- **Sync can't be tested when the plan merges**: the Production deploy waits for plan 85.
    - **Mitigation**: success criterion 3 and its manual check are tracked in the manual-testing issue and done after plan 85 merges; the PR body says so.
</details>

## Success Criteria

### Primary Success Criteria
1. A manual run of the TestFlight workflow on `main`, approved by the user, uploads an iPhone build (with the watch app) and a Mac build. Both appear in TestFlight for internal testers without any export compliance question.
2. Merging a release-please PR starts the same upload of the release commit, which waits for approval and then uploads that version.
3. After plan 85 has merged and the schema is deployed to Production, the TestFlight iPhone and Mac apps sync data with each other through iCloud (production environment). This criterion is checked after this plan's PR merges if plan 85 isn't done yet.
4. A Debug build from Xcode installs next to the TestFlight app on the same iPhone and Mac as "HealthTracker Dev", with its own data.
5. The workflow never runs on pull requests, and its secrets are readable only from the `testflight` environment.
6. CI on the PR is green, with no new build warnings, and the UI test budget still counts launches.

## Self Validation

1. Run `actionlint` on the new and changed workflow files: no findings. Check that `release-please.yml` has no workflow-level write permissions and that the call job has `contents: read`.
2. On a Mac VM (`scripts/mac-vm/run.sh build`), build Debug. Check the built apps' `CFBundleIdentifier` and `CFBundleDisplayName` with `plutil`:
   - iPhone app `ca.furrypaws.healthtracker.app.dev`, watch app `ca.furrypaws.healthtracker.app.dev.watchkitapp` with `WKCompanionAppBundleIdentifier` `ca.furrypaws.healthtracker.app.dev`, both named "HealthTracker Dev";
   - an unsigned Release archive keeps `ca.furrypaws.healthtracker.app` and `ITSAppUsesNonExemptEncryption` = false.
3. Run `.github/scripts/test-ui-test-selection.sh` and `scripts/check-ui-test-map.sh`, and the UI test budget script against its updated fixtures.
4. Run `scripts/mac-vm/run.sh packages`, `ios --changed` and `macos --changed`. Confirm the macOS job's UI test budget table shows non-zero launches, then wait for full CI on the PR.
5. Start the workflow with `gh workflow run` on `main` after the setup guide's steps. Approve it, and confirm with `gh run view` that the Check step passed, both upload steps succeeded and the keychain cleanup step ran.
6. Check TestFlight's build list in App Store Connect: both builds are "Ready to Test" for the internal group, with the expected version and build number. Have the user confirm.
7. Open a GitHub issue labelled `manual testing` for the user to confirm on devices:
   - Dev and TestFlight apps install side by side on the iPhone and Mac;
   - after plan 85 and the Production deploy: iCloud sync between the TestFlight iPhone and Mac apps;
   - optional: the watch app installs from TestFlight and logs a food (issue #270).

## Documentation

- New `docs/testflight.md`: the setup guide described above.
- README: a "TestFlight" section linking the guide, an updated "Running on your own iPhone" covering the Dev identity, and the UI test budget paragraph's launch line.
- `docs/mac-vm.md`: the Mac app container path.
- CLAUDE.md:
  - replace "There is no paid Apple Developer account. CI does no real signing (no TestFlight, no secrets)" with the new rule: only the TestFlight workflow signs, from the `testflight` environment, never on pull requests;
  - record the Debug `.dev` identity next to the bundle ID line;
  - note that the TestFlight workflow, not `Local.xcconfig`, turns iCloud on for uploaded builds.
- `Config/Local.xcconfig.example` and `Config/HealthTrackerWatch.xcconfig` comments: the Debug App Group.

## Resource Requirements

### Development Skills
Xcode build settings and XcodeGen, Apple code signing (certificates, provisioning profiles, entitlements), App Store Connect, and GitHub Actions (reusable workflows, environments, secrets).

### Technical Infrastructure
- the existing `xcode-27` macOS runner;
- the Mac VMs for checking builds;
- `actionlint`;
- Apple's own tools only (`xcodebuild`, `security`, `codesign`, `altool`). No new third-party dependency such as fastlane.

### External Requirements
- a paid Apple Developer Program membership (annual fee), held by the user;
- an App Store Connect app record and API key;
- a GitHub environment configured by the user;
- plan 85 merged, for the Production schema deploy only.

## Integration Strategy

The workflow reuses the repo's conventions: actions pinned by SHA, `xcodegen generate` before building, and warnings treated as errors. The release-please workflow keeps opening and tagging releases as today; it only gains a job that calls the TestFlight workflow. In `.github/scripts/ui-test-selection.sh`, add `.github/workflows/testflight.yml smoke` beside `.github/workflows/release-please.yml smoke`, because the workflow doesn't touch the app or its tests. Without it, `.github/workflows/` maps to the core set. The PR still runs the core set because it changes `project.yml` and `Config/`.

Plan 85 owns the Debug-only schema launch argument and the encryption. This plan only runs it from the guide and deploys the result.

## Notes

- Out of scope: external testers, Beta App Review, a privacy policy page, App Store submission, Private Cloud Compute, cloud-managed signing, and encrypting synced data for guideline 5.1.3 (plan 85).
- Issue #270 (watch App Group signing on a real device) can be checked with the first TestFlight build, which installs the watch app from the iPhone without Xcode.

### Change Log

- 2026-12-22: Refined: the paid account is active; Release IDs are now `ca.furrypaws.healthtracker.app` (PR #376) and Debug IDs `ca.furrypaws.healthtracker.app.dev`; the Personal Team waiting step is dropped.

- 2026-12-19: Refined:
  - Production schema deploy and sync check wait for plan 85, with plan 85's schema launch argument run from the guide.
  - Personal Team ID handling: keep the IDs, wait, register first, then Apple Developer Support.
  - Facts re-checked against Apple's docs: Developer role, `altool --upload-app`, Mac TestFlight on one record.
  - Workflow: export Check step gains the CloudKit environment and the Mac profile; secrets come from the environment only; release commit from release-please's `sha` output; job-level permissions.
  - Listed the scripts the `.dev` ID breaks (`ui-test-budget.sh`, `guest-run.sh`).
  - Fixed the test-selection mapping (core set, plus a `smoke` line for the new workflow).
  - Background: synced preferences, the Health namespace, and files and Siri with two apps.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: Debug .app.dev identity and export compliance] --> 002[Task 002: TestFlight upload workflow]
    002 --> 003[Task 003: Call TestFlight from release-please]
    001 --> 004[Task 004: Setup guide and docs]
    002 --> 004
    003 --> 004
```

### ✅ Phase 1: App identity
**Parallel Tasks:**
- ✔️ Task 001: Debug `.app.dev` identity and export compliance

### ✅ Phase 2: Upload workflow
**Parallel Tasks:**
- ✔️ Task 002: TestFlight upload workflow (depends on: 001)

### ✅ Phase 3: Release trigger
**Parallel Tasks:**
- ✔️ Task 003: Call the TestFlight workflow from release-please (depends on: 002)

### ✅ Phase 4: Documentation
**Parallel Tasks:**
- ✔️ Task 004: TestFlight setup guide and docs (depends on: 001, 002, 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-22

### Results
- Debug builds use `ca.furrypaws.healthtracker.app.dev` (watch `….app.dev.watchkitapp`, widgets `….app.dev.watchkitapp.widgets`), named "HealthTracker Dev", with App Group `group.ca.furrypaws.healthtracker.app.dev.watch`; Release keeps `ca.furrypaws.healthtracker.app`. Every shipped target declares `ITSAppUsesNonExemptEncryption = NO`. The UI test budget and the Mac VM runner follow the Debug ID.
- `.github/workflows/testflight.yml` archives, signs (manual, per-target Release-only profile variables), checks entitlements and uploads the iPhone (with watch) and Mac apps with `altool`, after approval in the `testflight` environment. It runs by hand on `main` or from release-please (`release-please.yml` calls it when a release is created).
- `docs/testflight.md` is the setup guide; README and CLAUDE.md point to it.

Verification: HealthCore `swift test` (558 passed); `actionlint` on both workflows; UI test budget and selection self-tests; `shellcheck`; Mac VM `run.sh build` (macOS and iPhone Debug, no warnings); an unsigned Release iPhone archive with iCloud on (no warnings, launch screen and iPad orientations in the built Info.plist); the task 1 agent's iPhone smoke test launching `.app.dev`.

### Noteworthy Events
- An unsigned Release archive warned about a missing launch screen and iPad orientations, which App Store Connect rejects for an iPad-capable app. The app target now declares `UILaunchScreen_Generation`, all four iPad orientations and the iPhone default list (portrait and both landscapes). A Mac upload also needs a category: `public.app-category.healthcare-fitness` (Release).
- The macOS UI tests didn't run on the Mac VMs (no working display); CI runs them.
- Code review gate result (verbatim):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. … codex, cursor, gemini, copilot, opencode: executable not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}`
  (The `claude` probe's stdout, quoted in full in the job log, said it was blocked from writing the readiness file without approval.) No findings to act on; the review was not performed.

### Necessary follow-ups
- The signed archive, export, Check step and upload have never run: the first run happens on `main` after merge, once the user has created the `testflight` environment and its 12 secrets.
- CloudKit Production schema deploy and iPhone↔Mac sync (success criterion 3) wait for plan 85.
- A `manual testing` issue tracks Dev and TestFlight side by side, sync after plan 85, and the watch app from TestFlight (#270).
