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
| Can local and TestFlight builds be installed together? | User: **yes, side by side**. Debug builds get a `.dev` bundle ID and the display name "HealthTracker Dev"; Release builds keep `ca.furrypaws.healthtracker`. |
| Is backwards compatibility needed for existing Debug installs? | User (approved scope): **no migration**. Data in today's Xcode-installed app stays with the `ca.furrypaws.healthtracker` ID, which the TestFlight app takes over; Dev starts empty. |
| Who tests? | User: **internal testers only** (App Store Connect users on the team, up to 100). No Beta App Review, no external groups, no public link. |
| How does CI sign? | User: **distribution certificates and provisioning profiles stored as secrets**, plus an App Store Connect API key with the lowest role that can upload. No cloud signing: it needs an Admin-role key. |
| What happens before the paid account exists? | User: **wait for the account**. This plan is written now and executed only once the Apple Developer Program membership is active, so every step can be checked against the real account. |
| Private Cloud Compute in TestFlight builds? | User: **no**. TestFlight builds set `HEALTHTRACKER_CLOUDKIT=YES` and `HEALTHTRACKER_PCC=NO`. |
| Execution gate | **Blocked until the user has a paid Apple Developer Program membership.** Automated runs must skip this plan until the user says the account is active. |

## Executive Summary

This plan lets the user install real, signed builds of HealthTracker from TestFlight on their iPhone, Apple Watch and Mac, which is the only way to test iCloud sync between devices against CloudKit's production environment. A new GitHub Actions workflow archives, signs and uploads both apps. It runs when release-please tags a release, or when the user starts it by hand on `main`. In both cases the job waits in a protected `testflight` environment until the user approves it, and only then can it read the signing secrets.

The approach follows the least-privilege pattern: the workflow imports a distribution certificate and provisioning profiles into a temporary keychain and uploads with an API key that can't manage users or apps. Builds go to internal testers only, so they skip Beta App Review and need no privacy policy page yet. Debug builds move to a separate `.dev` identity, so a local build and the TestFlight build can sit side by side on the same device, each with its own data.

The answers to the user's questions are recorded in Background below (uploads from releases, switching builds, upload limits, review), so the setup guide and this plan agree.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No paid account; CI does no real signing and keeps no secrets (CLAUDE.md). | A `testflight` workflow signs and uploads iPhone and Mac builds, using secrets held in a protected environment. | The user wants to test iCloud sync and real-device behaviour from TestFlight. |
| release-please tags releases; nothing happens after the tag. | The release-please workflow calls the TestFlight workflow when a release is created; a manual `workflow_dispatch` on `main` does the same. | A release created with the default `GITHUB_TOKEN` can't trigger another workflow, so the call must come from the release-please workflow itself. |
| Debug and Release both use `ca.furrypaws.healthtracker` (and `.watchkitapp`, `.watchkitapp.widgets`). | Debug uses `ca.furrypaws.healthtracker.dev`, `.dev.watchkitapp` and `.dev.watchkitapp.widgets`, named "HealthTracker Dev", with its own App Group; Release is unchanged. | Local builds and TestFlight builds can be installed together. |
| `CURRENT_PROJECT_VERSION` is fixed at `1`. | The upload workflow sets one build number for the app, watch app and widgets, always higher than the last upload. | App Store Connect rejects a repeated build number for a version, and the watch app's build number must match its iPhone app. |
| No export compliance key; each upload would ask the encryption question. | `ITSAppUsesNonExemptEncryption` is `NO` (a Boolean) in every shipped target. | The app uses only Apple's exempt encryption, and the question would otherwise block each build in App Store Connect. |
| iCloud entitlements are chosen by `HEALTHTRACKER_CLOUDKIT` from an uncommitted `Local.xcconfig`. | The upload workflow passes `HEALTHTRACKER_CLOUDKIT=YES` on the command line; the default build stays without iCloud. | TestFlight must test iCloud, but the default and CI builds must still build without an account. |

### Background

**Is it reasonable and secure to deploy from release-please?** Yes, from the merged release on `main`, not from the release PR. The PR's branch can be force-updated by release-please and isn't protected like `main`, and its version isn't final until it merges. The secure pattern on GitHub is:
- secrets stored only in a `testflight` environment;
- the environment limited to `main` and requiring the user's approval;
- third-party actions pinned by SHA, as the repo already does;
- no secrets in any `pull_request` workflow.

The repo is public, so required reviewers are available on the free plan. "Prevent self-review" must stay off, because the user is the only reviewer. Apple has no OIDC federation, so the API key and certificates are long-lived secrets. The approval gate and the narrow key role limit what a leak could do.

**Can I switch between a local build and TestFlight?** With one bundle ID, installing a TestFlight build replaces the Xcode build. Local data is kept, but the two talk to different CloudKit environments (Xcode builds use development, TestFlight uses production). With the `.dev` identity they're separate apps with separate local data, Health permissions and App Groups. They share the `iCloud.ca.furrypaws.healthtracker` container, but Debug uses its development environment and TestFlight its production one, so their synced data never mixes. If both apps were connected to Apple Health they would each write the same food, so the guide says to leave Health off in Dev unless testing Health itself.

**Are there upload limits?** Apple documents no daily limit on uploads. Builds expire 90 days after upload. Build numbers must not repeat within a version. Beta App Review (external testing only, which this plan doesn't use) is capped at 6 submissions per 24 hours.

**What manual review applies?** For internal testers, none: a build is available minutes after Apple finishes processing it. One-time manual steps in App Store Connect and the developer portal:
- create the app record;
- register the identifiers, App Group and iCloud container;
- add testers;
- deploy the CloudKit schema to Production before the first TestFlight build can sync.

External testing, if ever wanted, needs Beta App Review for each version's first build, plus a beta description, feedback email and privacy policy URL.

Facts from research on 2026-12-19 (Apple's App Store Connect help and Review Guidelines, GitHub's environment docs). Some came only from Apple's developer forums and are flagged as risks below.

## Architectural Approach

```mermaid
flowchart LR
  RP[release-please workflow on main] -- release_created --> TF[TestFlight workflow]
  WD[Manual run on main] --> TF
  TF --> ENV{testflight environment: user approves}
  ENV --> KC[Temporary keychain: certificates and profiles]
  KC --> IOS[Archive and export iPhone + watch]
  KC --> MAC[Archive and export Mac .pkg]
  IOS --> UP[Upload with App Store Connect key]
  MAC --> UP
  UP --> ASC[TestFlight internal testers]
```

### Debug app identity
**Objective**: Let a local Debug build and the TestFlight build be installed on the same iPhone, watch and Mac.

`project.yml` gives the Debug configuration a `.dev` bundle ID for the app and its watch app and widgets. The display name becomes "HealthTracker Dev", and the watch App Group gets its own Debug value. Release keeps today's IDs. The watch app's ID stays prefixed by its iPhone app's ID, as watchOS requires. Anything else in the project that names the bundle ID (`.github/scripts/check-app-bundles.sh`, Spotlight or intent identifiers, UI tests, docs) is updated to read it from the build rather than hard-code it, or to accept both. The iCloud container is shared by both configurations. CI's Debug builds and tests must stay green.

### Build number and export compliance
**Objective**: Make every upload acceptable to App Store Connect without manual answers.

The workflow sets `CURRENT_PROJECT_VERSION` on the `xcodebuild` command line. It uses a number that only goes up across both triggers, such as a UTC timestamp, and the same value for the app, watch app and widgets. The committed default stays `1`. `MARKETING_VERSION` keeps coming from release-please. A manual run between releases uploads `main` under the current marketing version with a newer build number. `ITSAppUsesNonExemptEncryption = NO` is added as a Boolean to the app, watch app and widgets through `project.yml`, keeping `HealthTracker/Info.plist` preprocessor-safe.

### TestFlight workflow
**Objective**: Archive, sign and upload both apps only after the user's approval.

A new workflow file can be started two ways: by hand (`workflow_dispatch`, accepted only on `main`), and by the release-please workflow through `workflow_call` when `release_created` is true. Its job:
- **Where:** runs on the same `xcode-27` runner as CI's Apple jobs, in the `testflight` environment, with a concurrency group so two uploads never overlap.
- **Keychain:** creates a temporary keychain with a random password and imports the Apple Distribution and Mac Installer Distribution certificates. It installs the App Store provisioning profiles: iPhone app, watch app, watch widgets, Mac app.
- **Build:** runs `xcodegen generate`, then archives with `HEALTHTRACKER_CLOUDKIT=YES`, `HEALTHTRACKER_PCC=NO`, manual signing, the team ID and the build number. It exports with `method=app-store-connect`: an `.ipa` for iOS (containing the watch app) and a `.pkg` for macOS.
- **Check:** confirms both exports carry production push (`aps-environment`) and the iCloud entitlements before uploading.
- **Upload:** sends both to App Store Connect with the API key, using a tool Apple currently documents (`xcrun altool --upload-package`, or `xcodebuild -exportArchive` with `destination=upload`). The implementer picks one and records why.
- **Cleanup:** always deletes the keychain, profiles and key file, even on failure.

The workflow fails early with a clear message if any secret is missing. It never runs on pull requests. It runs no tests: CI has already tested `main`.

The release-please workflow gains one job that calls the TestFlight workflow, passing secrets through. The existing release job's permissions stay as they are. Both workflows pass `actionlint`.

### Setup guide
**Objective**: Give the user one ordered checklist for the manual steps no workflow can do.

A new `docs/testflight.md` covers:
- joining the Apple Developer Program, and the team ID;
- registering the six bundle IDs (three Release, three Debug), both App Groups, and the iCloud container with iCloud enabled on both app IDs;
- creating the App Store Connect app record for `ca.furrypaws.healthtracker` (iOS and macOS platforms on one record);
- creating the two distribution certificates and the four App Store profiles;
- creating the API key with the lowest role that can upload (confirmed at setup time and written down);
- creating the `testflight` environment: the user as required reviewer, self-review allowed, deployment limited to `main`;
- the secret names and how to encode each;
- deploying the CloudKit schema to Production, plus CLAUDE.md's additive-only rule from then on;
- adding internal testers;
- renewing certificates and profiles each year, and rotating the key;
- switching between Dev and TestFlight builds, including the Apple Health caveat.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Entitlements in the export**: the committed entitlements say `aps-environment` = `development`. The App Store export is expected to switch it to production from the distribution profile, but that hasn't been checked for this project.
    - **Mitigation**: the workflow checks the exported entitlements and fails before uploading if push or iCloud is wrong.
- **macOS TestFlight details**: forum sources only say a Mac app sharing the iPhone app's bundle ID works with TestFlight (universal purchase). The Mac app is already sandboxed.
    - **Mitigation**: the first upload is checked by hand (manual-testing issue). If one record doesn't work, the fallback is decided with the user, not guessed.
- **Upload tool changes**: altool's `--upload-app` is deprecated in favour of `--upload-package`, and Xcode 27's release notes weren't readable during research.
    - **Mitigation**: the implementer checks Apple's current upload-tools page when executing, and the workflow uses one documented tool.
- **Bundle IDs claimed by the free personal team**: IDs Xcode registered for the free personal team may need to be released before the paid team can register them. This is unconfirmed.
    - **Mitigation**: the setup guide registers the IDs first and says what to do if Apple reports one as unavailable.
</details>

<details>
<summary>Security Risks</summary>

- **Leaked signing secrets**: a leaked certificate could sign builds as the team, and a leaked key could upload builds.
    - **Mitigation**:
      - environment-only secrets, released after the user's approval and only on `main`;
      - an API key with the lowest role that can upload;
      - a temporary keychain deleted on every run;
      - actions pinned by SHA;
      - no secrets on pull requests;
      - the guide explains how to revoke and rotate each secret.
</details>

<details>
<summary>Policy Risks</summary>

- **Guideline 5.1.3(ii)**: "Apps … may not store personal health information in iCloud." Internal TestFlight builds aren't reviewed, so this plan isn't blocked. External testing or an App Store release would be reviewed against it, and the app syncs food, weights and goals through CloudKit.
    - **Mitigation**: recorded in the setup guide and as a GitHub issue to decide before any external testing or App Store submission. It is out of scope here.
- **Privacy policy**: Apple's guidelines ask every app for a privacy policy link. Internal testing doesn't need one.
    - **Mitigation**: the same issue notes it as a prerequisite for external testing.
</details>

<details>
<summary>Implementation Risks</summary>

- **The plan can't be verified without the account**: signing and uploading can only be tested with real credentials.
    - **Mitigation**: the plan is executed only after the account exists. Its PR is checked by a real approved upload before it is marked ready.
- **Debug identity breaks CI or tests**: something may hard-code the bundle ID.
    - **Mitigation**: search for it, run `run.sh build` and the changed gate tests on a Mac VM, and wait for full CI.
</details>

## Success Criteria

### Primary Success Criteria
1. A manual run of the TestFlight workflow on `main`, approved by the user, uploads an iPhone build (with the watch app) and a Mac build. Both appear in TestFlight for internal testers without any export compliance question.
2. Merging a release-please PR starts the same upload, which waits for approval and then uploads that version.
3. The TestFlight iPhone and Mac apps sync data with each other through iCloud (production environment).
4. A Debug build from Xcode installs next to the TestFlight app on the same iPhone and Mac as "HealthTracker Dev", with its own data.
5. The workflow never runs on pull requests, and its secrets are readable only from the `testflight` environment.
6. CI on the PR is green, with no new build warnings.

## Self Validation

1. Run `actionlint` on the new and changed workflow files: no findings.
2. On a Mac VM (`scripts/mac-vm/run.sh build`), build Debug. Check the built apps' `CFBundleIdentifier` and `CFBundleDisplayName` with `plutil`:
   - iPhone app `ca.furrypaws.healthtracker.dev`, watch app `ca.furrypaws.healthtracker.dev.watchkitapp`, both named "HealthTracker Dev";
   - an unsigned Release archive keeps `ca.furrypaws.healthtracker` and `ITSAppUsesNonExemptEncryption` = false.
3. Run `scripts/mac-vm/run.sh packages`, `ios --changed` and `macos --changed`, then wait for full CI on the PR.
4. Start the workflow with `gh workflow run` on `main` after the setup guide's steps. Approve it, and confirm with `gh run view` that both upload steps succeeded and the keychain cleanup step ran.
5. Read the exported `.ipa`'s and `.pkg`'s entitlements (`codesign -d --entitlements`) from the run's log check: `aps-environment` is production, and the iCloud container is present.
6. Check TestFlight's build list in App Store Connect: both builds are "Ready to Test" for the internal group, with the expected version and build number. Have the user confirm.
7. Open a GitHub issue labelled `manual testing` for the user to confirm two things on devices. First, iCloud sync between the TestFlight iPhone and Mac apps. Second, that Dev and TestFlight apps install side by side.

## Documentation

- New `docs/testflight.md`: the setup guide described above.
- README: a "TestFlight" section linking the guide, and an updated "Running on your own iPhone" covering the Dev identity.
- CLAUDE.md:
  - replace "There is no paid Apple Developer account. CI does no real signing (no TestFlight, no secrets)" with the new rule: only the TestFlight workflow signs, from the `testflight` environment, never on pull requests;
  - record the Debug `.dev` identity;
  - note that the TestFlight workflow, not `Local.xcconfig`, turns iCloud on for uploaded builds.
- `Config/Local.xcconfig.example` and `Config/HealthTrackerWatch.xcconfig` comments: the Debug App Group.

## Resource Requirements

### Development Skills
Xcode build settings and XcodeGen, Apple code signing (certificates, provisioning profiles, entitlements), App Store Connect, and GitHub Actions (reusable workflows, environments, secrets).

### Technical Infrastructure
- the existing `xcode-27` macOS runner;
- the Mac VMs for checking builds;
- `actionlint`;
- Apple's own tools only (`xcodebuild`, `security`, `altool` or the export upload). No new third-party dependency such as fastlane.

### External Requirements
- a paid Apple Developer Program membership (annual fee), held by the user;
- an App Store Connect app record and API key;
- a GitHub environment configured by the user.

## Integration Strategy

The workflow reuses the repo's conventions: actions pinned by SHA, `xcodegen generate` before building, and warnings treated as errors. The release-please workflow keeps opening and tagging releases as today; it only gains a job that calls the TestFlight workflow. Changes under `.github/workflows/` count as shared paths in `ui-test-selection.sh`, so the PR runs every gate test.

## Notes

- Out of scope: external testers, Beta App Review, a privacy policy page, App Store submission, Private Cloud Compute, cloud-managed signing, and any decision on guideline 5.1.3.
- Issue #270 (watch App Group signing on a real device) can be checked with the first TestFlight build.
