# TestFlight

This page sets up TestFlight for HealthTracker, in order. These are the manual steps in the Apple developer portal, App Store Connect, CloudKit Console and GitHub. You do most of them once for an Apple Developer account. Step 9 comes back whenever the schema changes, and the CloudKit management token in it is renewed each year.

`.github/workflows/testflight.yml` does the rest. It builds, signs, checks and uploads the iPhone app, with its widget, the Apple Watch app and the watch's complications, and the Mac app with its widget. It runs when release-please tags a release, or when you start it by hand on `main`, and each run waits for your approval. It is the only workflow that signs, and it never runs on a pull request.

The checks that need real devices are in [Test on real devices](device-testing.md#testflight), and [issue #378](https://github.com/deviantintegral/healthtracker/issues/378) tracks them.

## Before you start

Register every ID and group (step 2) before anything else. An ID that a free Personal Team has already used can be unavailable to the paid team, which is why the app's ID ends in `.app`.

- If Apple refuses a bundle ID or the iCloud container, stop and contact Apple Developer Support.
- If Apple refuses an App Group, set another in `Config/Local.xcconfig` (see `Config/Local.xcconfig.example`; use a `[config=Debug]` line for the Debug group). Then change the committed default, in `Config/AppGroup.xcconfig` for the widget's group or `Config/HealthTrackerWatch.xcconfig` for the watch's, because uploads don't read `Local.xcconfig`.

## 1. Find your team ID

Join the Apple Developer Program. Your team ID is under Membership details in the developer portal.

## 2. Register the identifiers

In the developer portal, under Certificates, Identifiers & Profiles > Identifiers:

1. Register the iCloud container `iCloud.ca.furrypaws.healthtracker`.
2. Register the four App Groups:

| App Group | Build | Shared by |
| --- | --- | --- |
| `group.ca.furrypaws.healthtracker.widgets` | Release | The app and its widget |
| `group.ca.furrypaws.healthtracker.watch` | Release | The watch app and its complications |
| `group.ca.furrypaws.healthtracker.app.dev.widgets` | Debug | The app and its widget |
| `group.ca.furrypaws.healthtracker.app.dev.watch` | Debug | The watch app and its complications |

3. Register eight explicit App IDs and turn on their capabilities:

| App ID | Build | Capabilities |
| --- | --- | --- |
| `ca.furrypaws.healthtracker.app` | Release (iPhone and Mac) | iCloud with CloudKit and the container, Push Notifications, HealthKit, App Groups: the widgets group |
| `ca.furrypaws.healthtracker.app.widgets` | Release (iPhone and Mac) | App Groups: the widgets group. Data Protection: complete |
| `ca.furrypaws.healthtracker.app.watchkitapp` | Release | App Groups: the watch group |
| `ca.furrypaws.healthtracker.app.watchkitapp.widgets` | Release | App Groups: the watch group |
| `ca.furrypaws.healthtracker.app.dev` | Debug (iPhone and Mac) | iCloud with CloudKit and the container, Push Notifications, HealthKit, App Groups: the Debug widgets group |
| `ca.furrypaws.healthtracker.app.dev.widgets` | Debug (iPhone and Mac) | App Groups: the Debug widgets group. Data Protection: complete |
| `ca.furrypaws.healthtracker.app.dev.watchkitapp` | Debug | App Groups: the Debug watch group |
| `ca.furrypaws.healthtracker.app.dev.watchkitapp.widgets` | Debug | App Groups: the Debug watch group |

Data Protection is what hides the widget's figures while an iPhone or iPad is locked.

## 3. Create the app record

1. In App Store Connect, under Apps, add an iOS app with the bundle ID `ca.furrypaws.healthtracker.app`.
2. Set its category to Health & Fitness, which matches the Mac build's `LSApplicationCategoryType`.
3. On the same record, use Add Platform to add macOS.

## 4. Create the certificates and profiles

1. Create two certificates in the developer portal: **Apple Distribution** and **Mac Installer Distribution**. Each needs a certificate signing request from Keychain Access.
2. Install both, then export each from Keychain Access, with its private key, as a `.p12` file with a password.
3. Create six App Store provisioning profiles that use the Apple Distribution certificate, and download them:

| Profile type | App ID |
| --- | --- |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app` |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app.widgets` |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app.watchkitapp` |
| App Store Connect (iOS) | `ca.furrypaws.healthtracker.app.watchkitapp.widgets` |
| Mac App Store | `ca.furrypaws.healthtracker.app` |
| Mac App Store | `ca.furrypaws.healthtracker.app.widgets` |

If you change an App ID's capabilities later, create its profiles again and replace their secrets.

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
| `PROFILE_IOS_WIDGETS` | The iPhone widget's profile, base64 |
| `PROFILE_WATCH_APP` | The watch app's profile, base64 |
| `PROFILE_WATCH_WIDGETS` | The watch complications' profile, base64 |
| `PROFILE_MAC_APP` | The Mac app's profile, base64 |
| `PROFILE_MAC_WIDGETS` | The Mac widget's profile, base64 |
| `ASC_KEY_ID` | The API key's ID, as text |
| `ASC_ISSUER_ID` | The issuer ID, as text |
| `ASC_KEY_P8` | The `.p8` file, base64 |

The workflow names any missing secret and stops before building. It also names any profile that is for another App ID, or that lacks an App Group or Data Protection.

### If TestFlight was set up before the widget

An account set up before the *Calories* widget existed needs these, all from the steps above. [Issue #458](https://github.com/deviantintegral/healthtracker/issues/458) has them as a checklist, with what to check on real devices.

1. Register the two widgets App Groups (step 2).
2. Turn on App Groups for `ca.furrypaws.healthtracker.app` and `ca.furrypaws.healthtracker.app.dev`, each with its own widgets group (step 2).
3. Register `ca.furrypaws.healthtracker.app.widgets` and `ca.furrypaws.healthtracker.app.dev.widgets` (step 2).
4. Create both profiles for `ca.furrypaws.healthtracker.app` again, and replace `PROFILE_IOS_APP` and `PROFILE_MAC_APP` (steps 4 and 7).
5. Create both profiles for `ca.furrypaws.healthtracker.app.widgets`, and add `PROFILE_IOS_WIDGETS` and `PROFILE_MAC_WIDGETS` (steps 4 and 7).

## 8. Upload a build

Set up the schema check in [step 9](#set-up-the-schema-check) first. Each upload starts by comparing CloudKit's Production schema with the committed schema file, and until the setup is done it fails there, naming the missing secrets.

To upload `main` by hand:

```sh
gh workflow run testflight.yml --ref main
```

Then open the run in the repository's Actions tab, choose **Review deployments** and approve `testflight`. Nothing reads the signing secrets until you do.

The schema check, *iCloud schema*, runs before the approval. When Production lacks a record type or field, holds one differently, or can't be checked, the run fails and nothing is signed or archived.

Merging a release-please PR starts the same upload: once release-please tags the release, its workflow calls the TestFlight workflow with the release commit. That run also waits for your approval.

Each upload's build number is the UTC time (`YYYYMMDDHHMM`). The version comes from release-please, so a manual run between releases has the current version with a newer build number.

Uploaded builds have iCloud on and Private Cloud Compute off. The workflow sets this itself. The upload command is `xcrun altool --upload-app`, with `--api-key` and `--api-issuer`.

## 9. Deploy the CloudKit schema to Production

Do this for the first release, and again whenever a schema change adds a record type or a field. CI never writes to Production: you press the button.

`Packages/HealthStore/CloudKitSchema.ckdb` says what Production must hold. After a change to it reaches `main`, the *CloudKit schema* workflow (`cloudkit-schema.yml`) imports it into Development and compares Production with it. When Production is behind, the workflow opens or updates an issue, "CloudKit Production schema is behind", that lists what is missing.

### Set up the schema check

You do this once.

1. Create a management token in the Settings section of [CloudKit Console](https://icloud.developer.apple.com/). Apple says it lasts one year by default. It can change the schema, but can't read or write data.
2. In the GitHub repository, under Settings > Environments, create an environment named `cloudkit-schema`. Under Deployment branches and tags, allow `main` only. Add **no** required reviewer, so the check can run unattended. If the environment already exists, set the same rules on it: GitHub creates it without any when the workflow first runs.
3. Add two secrets to that environment: `CLOUDKIT_MANAGEMENT_TOKEN` and `APPLE_TEAM_ID`.

### Check the file against Core Data

The file is generated from the models. For `SchemaV17` it matched, line for line, what Core Data created. Check again when a model uses a kind of attribute or relationship it hasn't used before, or after an OS update changes how Core Data mirrors to CloudKit. Do it before the change reaches `main`, or the workflow's import has already replaced what Core Data made.

1. Check out `main`. In `Config/Local.xcconfig`, set `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM` to your team ID, then run `xcodegen generate`.
2. In Xcode, add `-initialize-cloudkit-schema` to the scheme's launch arguments (*Edit Scheme* > *Run* > *Arguments*) and run a Debug build, signed in to iCloud. The app opens once CloudKit answers. The console shows "Created the CloudKit Development schema", or the error. Remove the argument afterwards.
3. Export Development with the workflow, then download the file from the finished run:

   ```sh
   gh workflow run cloudkit-schema.yml --ref main -f export=development
   gh run list --workflow cloudkit-schema.yml --limit 1
   gh run download <run-id> -n cloudkit-schema-development -D /tmp/cloudkit-export
   ```

4. Compare in both directions. Both commands must exit 0:

   ```sh
   swift run --package-path Packages/HealthCore CloudKitSchemaTool compare \
     Packages/HealthStore/CloudKitSchema.ckdb /tmp/cloudkit-export/cloudkit-schema-development.ckdb
   swift run --package-path Packages/HealthCore CloudKitSchemaTool compare \
     /tmp/cloudkit-export/cloudkit-schema-development.ckdb Packages/HealthStore/CloudKitSchema.ckdb
   ```

   Exit status 3 means the second file lacks a record type or field, and 4 means a type or encryption differs. If the difference is something another branch left in Development, reset Development (below) and start again from step 2. Otherwise correct the generator, never the export.

### When the issue arrives

1. Run the sessions listed in the [two-device checklist](icloud-sync.md#two-device-checklist).
2. In CloudKit Console, open `iCloud.ca.furrypaws.healthtracker` and choose *Deploy Schema Changes*. Check the list against the issue, then deploy. **A field's type and encryption can't change once it's in Production**, so don't deploy a field you don't recognise or one that should be encrypted and isn't.
3. Check again with `gh workflow run cloudkit-schema.yml --ref main`, which closes the issue when Production has everything. If an upload failed at the schema check, re-run it.

If the issue lists fields under *Different*, a deploy can't fix them: see [When Production holds a field differently](icloud-sync.md#when-production-holds-a-field-differently).

Once a schema is in Production, changes to it must be additive: add, never rename or remove.

### Reset Development

Reset when Development holds a field that is wrong or left over from another branch, before you deploy it. CloudKit can't encrypt a field that already exists.

1. In HealthTracker Dev on each device, export a backup if you want to keep its data.
2. Delete HealthTracker Dev from every device. An older build would create the old field again, and an installed app may not sync correctly after a reset.
3. In CloudKit Console, choose *Reset Environment* for Development. It deletes Development's data and resets its schema to Production's, and doesn't touch Production.
4. Put the schema back: start the *CloudKit schema* workflow by hand.

## 10. Add internal testers

In App Store Connect, open the app's TestFlight tab, create an internal testing group and add testers. They must be users of your App Store Connect team (up to 100). Each installs the TestFlight app and accepts the invitation.

Internal testing needs no Beta App Review. External testing would: it also needs a beta description, a feedback email and a privacy policy.

## Renewing and revoking

- **Each year:** certificates and profiles expire. Create new ones (step 4) and replace their secrets.
- **Each year:** the CloudKit management token expires, and uploads fail at the schema check. Create a new one in the Settings section of CloudKit Console, replace `CLOUDKIT_MANAGEMENT_TOKEN` in the `cloudkit-schema` environment, and re-run.
- **To rotate the API key:** create a new key, replace `ASC_KEY_ID` and `ASC_KEY_P8` (and `ASC_ISSUER_ID` if it differs), then revoke the old key.
- **If a secret leaks:** revoke the certificate in the developer portal or the key in App Store Connect, then replace the secrets. Revoke a leaked CloudKit management token in CloudKit Console.

## Dev and TestFlight side by side

Debug builds from Xcode are "HealthTracker Dev" (`ca.furrypaws.healthtracker.app.dev`). TestFlight builds are "HealthTracker" (`ca.furrypaws.healthtracker.app`). They install side by side as separate apps with separate data and permissions.

- With iCloud on, both use the same container, but Dev uses CloudKit's development environment and TestFlight its production one. Synced data never mixes. Synced settings are separate too, because they are stored per bundle ID.
- **Apple Health:** leave it off in Dev unless you are testing it. On one iPhone, neither app imports the other's weights, but each writes its own food and weights to Health, so you get duplicates.
- Both apps open the same backup and recipe files and answer to the same names in Siri, so either one may open a file or answer a request.

## Upload limits

- Apple documents no daily limit on uploads.
- A build expires 90 days after upload.
- A build number can't repeat within a version, and must keep increasing.

## Related

- [Releases](releases.md)
- [Widgets](guide/widgets.md)
- [iCloud sync for developers](icloud-sync.md)
- [Set up a development environment](development.md#run-on-your-own-iphone)
