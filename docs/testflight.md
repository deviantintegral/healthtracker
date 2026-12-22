# TestFlight

How to set up TestFlight for HealthTracker, in order. These are the manual steps in the Apple developer portal, App Store Connect, CloudKit Console and GitHub. `.github/workflows/testflight.yml` does the rest: it builds, signs, checks and uploads the iPhone app (with the Apple Watch app and its complications) and the Mac app.

Nothing here has been run against the real account yet. Check the first upload by hand.

## Before you start: Personal Team IDs

The free Personal Team still holds `ca.furrypaws.healthtracker`, which is why the app is `ca.furrypaws.healthtracker.app`. It may hold an App Group too. Register every ID and group (step 2) before anything else.

- If Apple refuses a bundle ID or the iCloud container, stop and contact Apple Developer Support.
- If Apple refuses an App Group, set another in `Config/Local.xcconfig` (see `Config/Local.xcconfig.example`; use a `[config=Debug]` line for the Debug group). Then change the committed default in `Config/HealthTrackerWatch.xcconfig`, because uploads don't read `Local.xcconfig`.

## 1. Find your team ID

Join the Apple Developer Program. Your team ID is under Membership details in the developer portal.

## 2. Register the identifiers

In the developer portal, under Certificates, Identifiers & Profiles > Identifiers:

1. Register the iCloud container `iCloud.ca.furrypaws.healthtracker`.
2. Register the two App Groups:
   - Release: `group.ca.furrypaws.healthtracker.watch`
   - Debug: `group.ca.furrypaws.healthtracker.app.dev.watch`
3. Register six explicit App IDs and turn on their capabilities:

| App ID | Build | Capabilities |
| --- | --- | --- |
| `ca.furrypaws.healthtracker.app` | Release (iPhone and Mac) | iCloud with CloudKit and the container, Push Notifications, HealthKit |
| `ca.furrypaws.healthtracker.app.watchkitapp` | Release | App Groups: the Release group |
| `ca.furrypaws.healthtracker.app.watchkitapp.widgets` | Release | App Groups: the Release group |
| `ca.furrypaws.healthtracker.app.dev` | Debug (iPhone and Mac) | iCloud with CloudKit and the container, Push Notifications, HealthKit |
| `ca.furrypaws.healthtracker.app.dev.watchkitapp` | Debug | App Groups: the Debug group |
| `ca.furrypaws.healthtracker.app.dev.watchkitapp.widgets` | Debug | App Groups: the Debug group |

## 3. Create the app record

1. In App Store Connect, under Apps, add an iOS app with the bundle ID `ca.furrypaws.healthtracker.app`.
2. Set its category to Health & Fitness, which matches the Mac build's `LSApplicationCategoryType`.
3. On the same record, use Add Platform to add macOS.

## 4. Create the certificates and profiles

1. Create two certificates in the developer portal: **Apple Distribution** and **Mac Installer Distribution**. Each needs a certificate signing request from Keychain Access.
2. Install both, then export each from Keychain Access, with its private key, as a `.p12` file with a password.
3. Create four App Store provisioning profiles that use the Apple Distribution certificate, and download them:

| Profile type | App ID |
| --- | --- |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app` |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app.watchkitapp` |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app.watchkitapp.widgets` |
| Mac App Store | `ca.furrypaws.healthtracker.app` |

If you change an App ID's capabilities later, create its profile again.

## 5. Create an API key

In App Store Connect, under Users and Access > Integrations > App Store Connect API, create a **team** key with the **Developer** role. Apple lists that role as able to upload builds; confirm it here, and write down the role you chose. Note the key ID and issuer ID. You can download the `.p8` file only once.

## 6. Create the `testflight` environment

In the GitHub repository, under Settings > Environments:

1. Create an environment named `testflight`.
2. Add yourself as a required reviewer. Leave **Prevent self-review** off, since you're the only reviewer.
3. Under Deployment branches and tags, allow `main` only.

## 7. Add the secrets

Add these as secrets of the `testflight` environment only, never as repository secrets. To encode a file, run `base64 -i file | pbcopy` and paste the result.

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | Your team ID, as text |
| `DISTRIBUTION_CERTIFICATE_P12` | The Apple Distribution `.p12`, base64 |
| `DISTRIBUTION_CERTIFICATE_PASSWORD` | Its password |
| `MAC_INSTALLER_CERTIFICATE_P12` | The Mac Installer Distribution `.p12`, base64 |
| `MAC_INSTALLER_CERTIFICATE_PASSWORD` | Its password |
| `PROFILE_IOS_APP` | The iPhone app's profile, base64 |
| `PROFILE_WATCH_APP` | The watch app's profile, base64 |
| `PROFILE_WATCH_WIDGETS` | The watch complications' profile, base64 |
| `PROFILE_MAC_APP` | The Mac app's profile, base64 |
| `ASC_KEY_ID` | The API key's ID, as text |
| `ASC_ISSUER_ID` | The issuer ID, as text |
| `ASC_KEY_P8` | The `.p8` file, base64 |

The workflow names any missing secret and stops before building.

## 8. Upload a build

To upload `main` by hand:

```sh
gh workflow run testflight.yml --ref main
```

Then open the run in the repository's Actions tab, choose **Review deployments** and approve `testflight`. Nothing reads the secrets until you do.

Merging a release-please PR starts the same upload: once release-please tags the release, its workflow calls the TestFlight workflow with the release commit. That run also waits for your approval.

Each upload's build number is the UTC time (`YYYYMMDDHHMM`). The version comes from release-please, so a manual run between releases has the current version with a newer build number.

Uploaded builds have iCloud on and Private Cloud Compute off. The workflow sets this itself. They don't sync until step 9 is done.

The upload command is `xcrun altool --upload-app`, with `--api-key` and `--api-issuer`.

## 9. Deploy the CloudKit schema to Production

**Wait until plan 85 (encrypting synced data) has merged and its manual CloudKit check has passed.** A field's encryption can't change once it's in Production.

1. Check out `main`. In `Config/Local.xcconfig`, set `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM` to your team ID, then run `xcodegen generate`.
2. Run a Debug build with plan 85's schema launch argument (added by plan 85). It creates the full schema in the Development environment.
3. In CloudKit Console, open `iCloud.ca.furrypaws.healthtracker` and check that every model field exists, that fields are encrypted as plan 85 specifies, and that nothing is left over from other branches.
4. Deploy the schema changes to Production.

From then on, schema changes must be additive: add, never rename or remove.

## 10. Add internal testers

In App Store Connect, open the app's TestFlight tab, create an internal testing group and add testers. They must be users of your App Store Connect team (up to 100). Each installs the TestFlight app and accepts the invitation.

Internal testing needs no Beta App Review. External testing would: it also needs a beta description, a feedback email and a privacy policy.

## Renewing and revoking

- **Each year:** certificates and profiles expire. Create new ones (step 4) and replace their secrets.
- **To rotate the API key:** create a new key, replace `ASC_KEY_ID` and `ASC_KEY_P8` (and `ASC_ISSUER_ID` if it differs), then revoke the old key.
- **If a secret leaks:** revoke the certificate in the developer portal or the key in App Store Connect, then replace the secrets.

## Switching between Dev and TestFlight

Debug builds from Xcode are "HealthTracker Dev" (`ca.furrypaws.healthtracker.app.dev`). TestFlight builds are "HealthTracker" (`ca.furrypaws.healthtracker.app`). They install side by side as separate apps with separate data and permissions.

- A build you installed from Xcode under `ca.furrypaws.healthtracker.app` is replaced by the TestFlight app, which keeps its data. Dev starts empty.
- With iCloud on, both use the same container, but Dev uses CloudKit's development environment and TestFlight its production one. Synced data never mixes. Synced settings are separate too, because they are stored per bundle ID.
- **Apple Health:** leave it off in Dev unless you are testing it. On one iPhone, neither app imports the other's weights, but each writes its own food and weights to Health, so you get duplicates.
- Both apps open the same backup and recipe files and answer to the same names in Siri, so either one may open a file or answer a request.

## Upload limits

- Apple documents no daily limit on uploads.
- A build expires 90 days after upload.
- A build number can't repeat within a version, and must keep increasing.
