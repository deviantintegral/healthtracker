---
id: 4
group: "documentation"
dependencies: [1, 2, 3]
status: "completed"
created: 2026-12-22
skills:
  - technical-writing
complexity_score: 4
execution_profile: "docs-and-config"
---
# TestFlight setup guide and docs

## Objective
Write `docs/testflight.md`, the ordered checklist of manual steps the user does in the Apple developer portal, App Store Connect, CloudKit Console and GitHub, and update README and CLAUDE.md for TestFlight and the Debug identity.

## Skills Required
Technical writing following `docs/ui-text.md`'s plain style and the repo's README voice.

## Acceptance Criteria
- [x] `docs/testflight.md` covers, in order: Personal Team note (the free team still holds `ca.furrypaws.healthtracker`, hence `.app`; a refused App Group is replaced in `Local.xcconfig` and then the committed default); team ID; registering the six bundle IDs (Release `ca.furrypaws.healthtracker.app`, `.app.watchkitapp`, `.app.watchkitapp.widgets`; Debug `.app.dev`, `.app.dev.watchkitapp`, `.app.dev.watchkitapp.widgets`), both App Groups, and the iCloud container with iCloud enabled on both app IDs; App Store Connect app record for `ca.furrypaws.healthtracker.app` plus the macOS platform; the two distribution certificates (Apple Distribution, Mac Installer Distribution) and four App Store profiles; a team API key with the **Developer** role; the `testflight` GitHub environment (user as required reviewer, self-review allowed, deployment branch `main` only, secrets in the environment only); every secret name exactly as task 2's workflow reads it, with how to encode each (`base64 -i file | pbcopy`); starting a run (`gh workflow run testflight.yml --ref main`, approve in the Actions UI) and what release-please does; the CloudKit Production deploy **only after plan 85 has merged and its manual check passed** (run plan 85's Debug-only schema launch argument from a `main` Debug build with iCloud on, check every field exists and is encrypted in CloudKit Console, deploy, then CLAUDE.md's additive-only rule applies); adding internal testers; yearly renewal of certificates and profiles and key rotation/revocation; switching between Dev and TestFlight (separate apps and data, CloudKit dev vs production, Health duplicates — keep Health off in Dev unless testing it, files and Siri may reach either app); upload limits (no documented daily limit, builds expire after 90 days, build numbers must increase) and that internal testing needs no Beta App Review.
- [x] README gains a "TestFlight" section linking the guide, and "Running on your own iPhone" explains the Debug `.app.dev` identity ("HealthTracker Dev").
- [x] CLAUDE.md: replace "There is no paid Apple Developer account. CI does no real signing (no TestFlight, no secrets)." with: only `.github/workflows/testflight.yml` signs, from the `testflight` environment after approval, never on pull requests; the TestFlight workflow (not `Local.xcconfig`) turns iCloud on for uploaded builds. The bundle ID line already records `.app.dev` (task 1); check it.
- [x] `git grep -n "no paid Apple Developer account\|does no real signing"` finds nothing stale outside `.ai/`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Read `.github/workflows/testflight.yml` (task 2) for the exact secret names, trigger and the upload command, and `.github/workflows/release-please.yml` (task 3).

## Input Dependencies
Tasks 1–3.

## Output Artifacts
`docs/testflight.md`, README and CLAUDE.md edits.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Plan 84's "Background" and "Setup guide" sections are the source; don't add steps it doesn't list.
- Keep sentences short, second person, numbered steps for the setup order.
- Don't claim anything is verified that hasn't run: say the first upload is checked by hand.
- Plan 85's launch argument doesn't exist yet: refer to it as "plan 85's schema launch argument (added by plan 85)".
</details>
