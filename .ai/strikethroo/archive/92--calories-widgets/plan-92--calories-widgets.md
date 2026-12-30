---
id: 92
summary: "Add a Calories widget to the iPhone and iPad Home and Lock Screens and the Mac desktop, fed by a small App Group snapshot the app writes, with the watch complication's figures and wording"
created: 2026-12-29
---

# Plan: Calories Widgets for iPhone, iPad and Mac

## Original Work Order

> You are drafting Strikethroo plan 92 for deviantintegral/healthtracker: **Home Screen, Lock Screen and Mac desktop widgets for the iPhone, iPad and Mac apps.** Today only the Apple Watch has a widget (the Calories complication).
>
> **Product direction (the coordinator's answers)**
>
> - **Purpose:** see the day's calories without opening the app. One widget, *Calories*, the same figures and wording as the watch complication (HealthCore's `WatchComplication`: "820 kcal left", "120 over", eaten of goal, the no-goal state), so the watch face, the app and the widgets agree. Energy in the user's unit.
> - **Families:** iPhone and iPad Home Screen small and medium; iPhone and iPad Lock Screen circular, rectangular and inline; Mac desktop and Notification Centre small and medium. The medium size adds today's protein, carbohydrate and fat eaten (computed totals, with the app's "≥" marker when a total is incomplete). Nothing larger in this version.
> - **Tap** opens the app on *Today*.
> - **No logging from a widget in this version** (no interactive buttons, no Control Centre controls, no Live Activities). List them as follow-ups.
> - **Privacy:** Siri never reads health data from the Lock Screen (every intent requires authentication). Hold widgets to the same standard: figures are marked privacy-sensitive so the system redacts them while the device is locked. State how that behaves and what stays unverified.
> - **Never stale without saying so.** After midnight, a widget must not show yesterday's numbers as today's. Decide the rule (for example a timeline entry at the start of the next day that shows the goal with nothing eaten, or a "open HealthTracker" state) and put the rule in HealthCore, tested on Linux. Active Energy can't be known by the widget for a new day: don't guess it.
> - **Architecture, following the watch's pattern:** the widget extension links HealthCore only (never HealthStore or `HealthCoreReferenceData`), keeps no store and reads only a small snapshot file the app writes into an App Group container. Investigate reusing `WatchSnapshot` / `WatchSnapshotFile` / `WatchComplication` versus a sibling type, and where the app should write the snapshot and reload timelines on iOS and, separately, on macOS (the Mac has no `WatchLink`). Don't move the SwiftData store into the App Group. The App Group ID comes from an xcconfig variable, never hard-coded, with separate Debug (`….app.dev…`) and Release values, as `HEALTHTRACKER_WATCH_APP_GROUP` does. CI's `.github/scripts/check-app-bundles.sh` must check the new extension's links.
> - **Mac rule:** widgets are system entry points with no menu commands; record that as an exception in AGENTS.md beside Siri's.
> - **Signing and TestFlight (important):** a new extension needs new bundle IDs, an App Group for the iPhone/iPad and Mac apps, and provisioning profiles the owner must create, and `testflight.yml` must sign it. Work out exactly what the owner has to do in the Apple Developer account and the `testflight` environment's secrets, and what happens to a TestFlight upload before they do it. The plan must (a) update `docs/testflight.md`, (b) make the workflow name what is missing instead of failing obscurely, (c) include a task to open one `manual testing` setup issue listing the owner's steps and the on-device checks, as #452 did for plan 91, and (d) say plainly whether merging before that setup breaks uploads. Also check the default (unsigned, no paid account) build and the Debug build still work, and whether macOS needs a different App Group form.
> - **Tests:** logic in HealthCore on Linux. Don't add widget UI tests or a new CI job without need; say how the views are checked (previews, a snapshot-style unit test, the build) and what is unverified. CI fails on any build warning.
> - **Docs:** a guide page or section for widgets, a line in `docs/README.md`, the README's feature list, the architecture page.
> - **Out of scope:** watch changes, nutrient goals (plan 93 is adding protein and sodium goals at the same time and touches Today and Settings > My Goals; avoid depending on it and note any overlap), StandBy-specific or CarPlay layouts.

The work order's instructions about process (skills, branch, report) are left out.

## Plan Clarifications

The plan was written autonomously. The coordinator answered the product questions in the work order. The rows below are what that direction left open, decided while planning. The user hasn't seen any of them.

| Question | Answer | Decided by |
| --- | --- | --- |
| What does a widget show after midnight? | **A waiting state, not a full goal.** "Waiting for Today’s Calories" and "Open HealthTracker to update", with no figures. The goal with nothing eaten would look like a real figure, but food may already be logged on another device, and nothing has looked. A closed Mac app would show the full goal all day. The watch's *Today* page already follows this rule. | Coordinator (for the user to review) |
| Can a widget be stale within a day? | Yes: on a Mac with the app closed, while the iPhone logs. So the small and medium sizes always end with **"As of 10:12"**, the time the app last wrote the figures. The Lock Screen sizes have no room for it, and the guide says so. | Coordinator (for the user to review) |
| Is `privacySensitive` enough to hide figures on a locked iPhone? | **No.** Apple's documentation says iOS redacts such views on the Lock Screen only when the person has chosen that, by turning Lock Screen widgets off under *Allow Access When Locked*. To meet Siri's standard, the iOS extension also takes the **Data Protection entitlement, `NSFileProtectionComplete`**: the system shows a placeholder until the device is unlocked. The cost is that Lock Screen widgets show no figures until Face ID or Touch ID succeeds, nor on the Always-On display. | Coordinator (for the user to review) |
| Reuse `WatchSnapshot`? | **No, a sibling `WidgetSnapshot`.** The watch's carries meals, food names, weight and request outcomes, which a widget doesn't need and shouldn't leave in a shared file, and it lacks macros. The *wording* is reused: `WatchComplication` gains an initialiser from plain figures, and its watch output doesn't change. | Coordinator (for the user to review) |
| One extension target or two? | One, `HealthTrackerWidgets`, for iOS and macOS, as the app target is. | Coordinator (for the user to review) |
| Share the watch's widget views? | No. Watch changes are out of scope, and the new views need redaction. Only two small layouts are repeated: every string and gauge value comes from HealthCore. | Coordinator (for the user to review) |
| Reuse the watch's App Group? | No. A new group, `HEALTHTRACKER_APP_GROUP`: `group.ca.furrypaws.healthtracker.widgets` (Release) and `group.ca.furrypaws.healthtracker.app.dev.widgets` (Debug). | Coordinator (for the user to review) |
| Does macOS need another App Group form? | No. Apple recommends the `group.` form on macOS too. It must be authorised by the Mac app's provisioning profile, or macOS asks the user for access. An unsigned Mac build has no profile, so the app doesn't touch the group there. | Coordinator (for the user to review) |
| Tapping a widget while a form is open? | The app comes forward and the form stays, as issue #436 requires for menu commands. Otherwise *Today* opens. | Coordinator (for the user to review) |
| Does energy get the "≥" marker? | No. The watch complication doesn't show it, and the figures must match. Only the macros get it. | Coordinator (for the user to review) |
| Merge before the owner's signing setup? | **Hold the merge until the setup is done.** All of it can be done before the merge without affecting uploads of today's `main`. | Coordinator (for the user to review) |
| Does the iPhone stay in the waiting state all morning? | Not with Apple Health connected: HealthSync asks for hourly background delivery of Active Energy, which launches the app, and a launch writes the new day's figures. Without it, the widget waits until the app next runs. A scheduled background refresh is a follow-up. | Auto-resolved from `HealthKitGateway`, unverified on a device |
| Could hourly Active Energy use up the reload budget? | Unlikely: at most 24 a day against about 40 to 70, and only when a shown figure changes. | Auto-resolved |
| Who may write the snapshot file? | Only `WidgetUpdater`. The extension reads it and never writes. | Auto-resolved from the watch's pattern |
| Backwards compatibility? | None needed. A snapshot with another format version is ignored, and the app rewrites it at launch. | Coordinator (for the user to review) |

## Executive Summary

HealthTracker gets one widget, *Calories*, on the iPhone and iPad Home and Lock Screens and the Mac desktop and Notification Centre. It shows the day's calories with the watch complication's figures and wording. The medium size adds protein, carbohydrate and fat eaten. Clicking or tapping it opens *Today*.

The design copies the watch's. The app computes today's figures from the store, writes them to one small file in an App Group, and asks WidgetKit to reload. The extension links HealthCore only and draws what HealthCore makes of that file, including the rule that yesterday's numbers are never shown as today's. A sibling snapshot type keeps meals, food names and weights out of the shared file.

The largest risk is signing, not code. The extension needs two new App IDs, two App Groups, two new provisioning profiles and two re-created ones, which only the owner can make. **Merging before that setup stops every TestFlight upload.** The run fails before it signs anything and names what is missing. Doing the setup first avoids any gap, so the setup issue is opened while the pull request is still open.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Only the watch face shows calories outside the app. | A *Calories* widget on iPhone, iPad and Mac. | See the day without opening the app. |
| `WatchComplication` builds its text only from a `WatchSnapshot`. | It can also be built from plain figures. | One owner for the wording, so all surfaces agree. |
| The iPhone and Mac app has no App Group. | It has one, used only for the widget's snapshot file. | An extension is a separate process and can't read the app's container. |
| The default Mac build has no entitlements file. | It has one that declares the App Group. | The Mac app writes the file too. |
| `WatchLink` watches the store, on iPhone only, to feed the watch. | A separate `WidgetUpdater` does so for widgets on iPhone, iPad and Mac. | iPads and Macs have no `WatchLink`. |
| `testflight.yml` signs four bundles and checks that secrets exist. | It signs six, and checks that each profile covers its bundle ID, App Group and Data Protection. | A profile made before the App Group would otherwise fail deep in `xcodebuild`. |
| `onOpenURL` handles files only. | It also handles the widget's Today link. | The tap opens *Today*. |

### Background

What was checked for this plan, on 2026-12-29, in Apple's documentation unless stated:

- **App Groups on macOS.** Apple recommends `group.` identifiers. They must be in the app's provisioning profile. Without that, macOS 15 and later asks the user before the app reaches the container. App Store and TestFlight (macOS 15.1 and later) installs don't ask, according to Apple DTS on the developer forums. The Team ID form needs no profile but doesn't exist on iOS, so it would mean two identifiers. `REGISTER_APP_GROUPS` makes Xcode's automatic signing create a Mac profile with the group.
- **Free teams.** Apple's capability tables list App Groups (iOS and macOS) and Data Protection (iOS) for accounts without a paid membership. macOS has no Data Protection row.
- **Redaction.** See the clarification above. With `NSFileProtectionComplete`, the iPhone's widget also isn't offered as an "iPhone widget" on a Mac. That suits this app, whose Mac app has its own.
- **Reloads.** A widget that is viewed often gets about 40 to 70 reloads a day. Reloads while the app is in the foreground don't count.
- **Taps.** Apple says the system opens the containing app and passes `widgetURL` to `onOpenURL`. Forum posts report Mac apps that opened without receiving the URL.

`WatchLink` waits 500 ms to group saves before it sends. A widget can't copy that unchanged: someone who logs a food and goes straight to the Home Screen may have the app suspended first, and that is when they look at the widget.

**Overlap with plan 93** (protein and sodium goals): none in the schema, since this plan stores nothing. Both may edit `AGENTS.md`, the README, `docs/README.md` and possibly `HealthTrackerApp.swift` or `RootView.swift`. The widget reads macro totals from `DaySummary.nutrition` and ignores nutrient goals. Whichever merges second resolves small text conflicts.

## Architectural Approach

```mermaid
flowchart LR
  Store[(SwiftData store)] --> WSS[HealthStore: WidgetSnapshotStore]
  WSS --> UPD[App: WidgetUpdater, iOS and macOS]
  UPD -- atomic write --> FILE[App Group file: WidgetSnapshot.json]
  UPD -- reload when figures change --> WK[WidgetKit]
  FILE --> EXT[HealthTrackerWidgets extension]
  WK --> EXT
  HC[HealthCore: WidgetSnapshot, WidgetTimeline, WatchComplication wording] --> UPD
  HC --> EXT
  EXT -- tap --> APP[RootView opens Today]
```

### Rules in HealthCore

**Objective**: every decision about what a widget says is tested on Linux.

A new `Widgets/` folder holds:

- **`WidgetSnapshot`**: a versioned, `Codable` value with the day, energy eaten, the goal, what remains (which includes Active Energy as the app last knew it), the three macros with which are lower bounds or not listed, the energy unit and the time it was made. Nothing else: no food names, meals or weights.
- **The display state** for a snapshot at a given time and time zone:
  - *Current*: `WatchComplication`'s text and gauge, the macro lines, and the "As of" time.
  - *Waiting*: there is a snapshot, but its day isn't today. The test is "not equal", not "earlier", so a snapshot from a time zone ahead isn't shown as today's either.
  - *No data*: nothing has been written, or it can't be read. "Open HealthTracker to see today’s calories."
- **`WidgetTimeline`**: the entries and the next refresh. For a current snapshot, one entry now and a waiting entry at the start of the next day, in the device's time zone. The provider is asked again at that moment, so it picks up anything the app wrote since. With no data it asks again an hour later, because after a restart the file can't be read until the first unlock.
- **When to reload**: the figures as shown differ from the last ones written (whole numbers in the user's unit, as `WatchComplication.Figures` does), or the last write is over an hour old, so "As of" keeps moving.
- **The Today link**: the URL and the function that recognises it.

A macro no food lists reads "Not listed", as in the Today inspector. With nothing eaten, each reads "0 g".

`WatchComplication` gains an initialiser from eaten, goal, remaining and unit, which its snapshot initialiser then uses. Its existing tests must pass unedited, which shows the watch is unchanged.

### Snapshot from the Store

**Objective**: the widget's figures are the app's figures.

HealthStore's `WidgetSnapshotStore` builds a `WidgetSnapshot` from `DaySummary.load`, the function *Today* and the watch snapshot use. It only reads. Tests in the package compare it with `DaySummary` for a day with a goal, no goal, over the goal, with Active Energy, and with incomplete and unlisted macros.

### Writing and Reloading in the App

**Objective**: the file is right soon after anything changes, on every platform.

`WidgetUpdater`, in `HealthTracker/Widgets/`, is created in `HealthTrackerApp.init` on iOS and macOS, apart from `WatchLink`. It writes at launch, and after:

- `ModelContext.didSave` from the app's container (logging, undo, Siri, the watch, Health, a restore, Fresh Start);
- `NSPersistentStoreRemoteChange` (iCloud merges, which may not post `didSave`);
- a change of day, clock or time zone, or of the energy unit.

On iOS it also writes when the scene becomes active, and at once when it goes to the background. In the foreground, bursts of saves are grouped for 500 ms. In the background there is no wait, so a write isn't lost to suspension. A Mac app stays running, so launch and the notifications are enough there.

The file is replaced atomically. On iOS it is readable after the first unlock, so a watch log or Health update that arrives while the iPhone is locked can still write it. The Data Protection entitlement decides what is shown.

The updater does nothing under `-ui-testing`. On the Mac it also does nothing when the running app's signature has no Team ID, as in the default build, CI and the Mac VMs. There macOS would interrupt with its permission prompt, which could cover the app and break UI tests. A widget from such a build stays in the *No data* state.

Locating and reading the file lives in one small file compiled into the app and the extension (`HealthTrackerWidgetsShared/`), as `HealthTrackerWatchShared/` does.

### The Widget Extension

**Objective**: draw the state, and decide nothing.

- `HealthTrackerWidgets` is one WidgetKit extension embedded in the app on both platforms, with kind `Calories`. It links HealthCore only.
- **iOS:** `systemSmall`, `systemMedium`, `accessoryCircular`, `accessoryRectangular`, `accessoryInline`. **macOS:** `systemSmall`, `systemMedium`.
- **Small:** the ring and figure, eaten of goal, "As of". **Medium:** the same plus three macro lines. With no goal there is no ring, as on the watch.
- "Over" is shown by the word and the full ring as well as by colour. The views work in the tinted and clear Home Screen styles, dark mode and larger text.
- Figures are marked `privacySensitive`. When redacted, the VoiceOver label also drops the figures: a combined label would otherwise read them aloud.
- The placeholder shows dashes, never sample numbers, because the system may show it on a locked device. The widget gallery shows invented sample figures when there is no current snapshot.
- Views take the family as a parameter, so a unit test can render them.

**Tap:** `widgetURL` carries the Today link. `RootView.route` recognises it and selects *Today*, unless a form is open. No URL scheme is registered: the system hands a widget's URL to its own app, a registered scheme would let any web page or app open HealthTracker, and Debug and Release would compete for it.

### Project, Entitlements and Build

**Objective**: every kind of build still works.

- **App Group setting.** `HEALTHTRACKER_APP_GROUP` is defined once in a small xcconfig that the app's and the extension's configurations both include, with a Debug value and an override in `Local.xcconfig`. Code reads it from the Info.plist.
- **App entitlements.** The App Group is added to all seven existing app entitlements files. The default Mac build, which has none today, gets a file.
- **Extension entitlements.** iOS: the App Group and Data Protection. macOS: the App Group, with the App Sandbox on.
- **Bundle IDs.** `ca.furrypaws.healthtracker.app.widgets` and `ca.furrypaws.healthtracker.app.dev.widgets`. The version line carries release-please's marker, so the extension's version stays the app's.
- **Default Mac build: the first thing to prove.** `REGISTER_APP_GROUPS` is on for the app and the extension, so Xcode's automatic signing gets a Mac profile. Whether Xcode then still builds with `CODE_SIGN_IDENTITY=-` and no team isn't documented. The first implementation step builds this on a Mac VM, or in CI if none is reachable. If Xcode refuses, the setting moves to `Local.xcconfig`, with a line in the example file. If the entitlement itself is refused, the unsigned Mac build keeps no entitlements file.
- **Free Personal Team.** The tables above say the entitlements are allowed. The developer must select the team for one more target, and set their own group if they changed the bundle ID. `docs/development.md` says so.
- **`check-app-bundles.sh`** checks, on iOS and macOS, that the app embeds `HealthTrackerWidgets.appex`, that the extension has no HealthCore resource bundle or data file, and that its binaries don't link SwiftData, which is how HealthStore would show.
- The new folders are added to the apostrophe check, `scripts/ui-strings.py` and the UI test map (`smoke`: the updater is off in UI tests).

### Signing and TestFlight

**Objective**: the owner knows exactly what to do, and the workflow says so if it isn't done.

**The owner's steps, before the merge:**

1. Register two App Groups: `group.ca.furrypaws.healthtracker.widgets` and `group.ca.furrypaws.healthtracker.app.dev.widgets`.
2. Turn on App Groups for the two existing app IDs, each with its own group: `ca.furrypaws.healthtracker.app` (Release) and `ca.furrypaws.healthtracker.app.dev` (Debug).
3. Register two App IDs, `ca.furrypaws.healthtracker.app.widgets` and `ca.furrypaws.healthtracker.app.dev.widgets`, with App Groups (the matching group) and Data Protection.
4. Re-create the two profiles for `ca.furrypaws.healthtracker.app` (App Store Connect for iOS, and Mac App Store), because changing an App ID's capabilities invalidates its profiles. Replace the secrets `PROFILE_IOS_APP` and `PROFILE_MAC_APP`.
5. Create two profiles for `ca.furrypaws.healthtracker.app.widgets` (App Store Connect for iOS, and Mac App Store). Add the secrets `PROFILE_IOS_WIDGETS` and `PROFILE_MAC_WIDGETS`.

No new certificate, API key or App Store Connect record is needed. The watch's IDs, group and profiles don't change.

**What happens to an upload:**

| State | Result |
| --- | --- |
| Setup done, not merged | Uploads of today's `main` should keep working: the new profiles allow everything it claims, and more. |
| **Merged, setup not done** | **Every upload fails**, after the owner's approval and before anything is signed. The run names the missing secrets. A release is still tagged on GitHub. Builds already in TestFlight keep working. |
| Merged, new secrets added, old app profiles kept | The upload fails before archiving and names the profile and the App Group it lacks. |
| Merged, setup done | Uploads work. A failed one is repeated with `gh workflow run testflight.yml --ref main`. |

Making the widget optional in uploads until the secrets exist was rejected: it would ship a build shape CI never tests.

**Workflow changes:**

- The secrets check lists the two new secrets.
- After decoding, each of the six profiles is checked for its bundle ID, its App Group and, for the iOS widget, Data Protection. All problems are reported at once, each with the step of `docs/testflight.md` to repeat. This is a script with fixture tests, so it can be proved without secrets.
- The archive and export options cover the extension on both platforms. The exported-app check reads the signed App Group and Data Protection entitlements, and requires a profile inside the Mac extension as well as the Mac app. The new build setting is `HEALTHTRACKER_PROFILE_APP_WIDGETS`, since `HEALTHTRACKER_PROFILE_WIDGETS` is already the watch's.

**The setup issue.** One issue, labelled `manual testing`, is opened as soon as the pull request exists, so the owner can finish the setup before the merge. It holds the five steps and the on-device checks below.

### Checking the Views

**Objective**: evidence without widget UI tests or a new CI job.

- HealthCore tests cover every string, state and timeline on Linux.
- CI's iPhone and Mac builds compile the extension, and any warning fails them.
- A unit test in `HealthTrackerTests` compiles the widget's views, renders each family in its main states and attaches the images. It fails if a view doesn't render. The images are the pull request's screenshots. They lack the system's background, tinting and redaction.
- Xcode previews cover each family for work on a Mac.

**Unverified until someone tries it on real devices** (the setup issue's checklist):

- the figures are hidden on a locked iPhone and iPad, in Today View and on the Always-On display, and appear after unlocking;
- VoiceOver doesn't read hidden figures;
- a tap opens *Today*, above all on the Mac;
- the widget updates after logging in the app, by Siri, on the watch and from another device;
- the waiting state appears at midnight, and after a time zone change;
- the Mac widget appears in the gallery and no permission prompt appears, in a TestFlight build and in a signed Debug build;
- the tinted and clear styles are readable.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The unsigned Mac build refuses the App Group**: Xcode may demand a profile, which would break CI and the default build.
    - **Mitigation**: prove it first. Two fallbacks are named above.
- **macOS shows a permission prompt**: a build whose profile lacks the group would ask at each launch.
    - **Mitigation**: the app skips the group without a Team ID, and the workflow checks the profiles.
- **Hidden Lock Screen figures disappoint**: they appear only once the device is unlocked.
    - **Mitigation**: the guide explains it. Removing one entitlement hands the choice to the iOS setting, if the user prefers that.
- **The Mac app opens but doesn't receive the link**.
    - **Mitigation**: the app still opens. The setup issue checks it, and handling the widget's user activity is the documented alternative.
- **A reload is delayed**: background reloads count against WidgetKit's budget.
    - **Mitigation**: reload only when shown figures change. "As of" and the midnight entry stay truthful without a reload.
</details>

<details>
<summary>Implementation Risks</summary>

- **No Mac is reachable**: both Mac VMs were off when this run started, and nothing here but HealthCore builds on Linux.
    - **Mitigation**: mark the pull request ready when `run.sh` exits 75, and let CI build it.
- **The watch's text changes by accident**.
    - **Mitigation**: `WatchComplicationTests` pass without edits.
- **The workflow can't be tried before the merge**: it runs only on `main`.
    - **Mitigation**: the profile check is a tested script, and `actionlint` covers the rest. The first upload proves it, and it stops before uploading if a check fails.
</details>

<details>
<summary>Release Risks</summary>

- **Merged before the setup**: uploads stop.
    - **Mitigation**: hold the merge, and say so at the top of the pull request.
</details>

## Success Criteria

### Primary Success Criteria

1. The app offers a *Calories* widget in five families on iPhone and iPad and two on the Mac, and its text for a given day equals the watch complication's.
2. No timeline shows a snapshot's figures on another day of the time zone it was built in, and one built after a time zone change uses the new zone's day. Linux tests prove it. A timeline that already exists keeps its midnight until WidgetKit or the app reloads it, which the guide's *Limits* says.
3. The extension links HealthCore only, on both platforms, and CI's bundle check fails otherwise.
4. The snapshot file holds no food names, meals or weights.
5. The iOS extension carries `NSFileProtectionComplete`, and every figure is marked privacy-sensitive.
6. The default unsigned builds and all package tests pass with no warnings, and `WatchComplicationTests` pass unedited.
7. With a secret missing, or a profile that lacks the App Group, the TestFlight workflow names it before archiving.
8. The setup issue exists, and the docs list the same steps.
9. The pull request shows rendered images of every family in its main states, and lists what is unverified.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`. Confirm the tests cover the current, over, no-goal, waiting and no-data states, midnight, a daylight-saving change, a time zone change in both directions and kilojoules, and that `git diff origin/main -- '*WatchComplicationTests.swift'` is empty.
2. Encode a sample `WidgetSnapshot` in a test run, print the JSON and read it: only the listed fields are there.
3. Run `scripts/mac-vm/run.sh packages` and `build`. If they exit 75, use the pull request's CI run. Confirm from the log that the widget extension was compiled for iOS and macOS.
4. In the same run's log, read the output of `check-app-bundles.sh ios` and `macos`. Then run the script against a copy of the products without the extension, and confirm it fails.
5. Download the `ui-media` artifacts and look at every rendered image: small and medium on both platforms, the three Lock Screen sizes on iPhone, light and dark, for 820 kcal left, over the goal, no goal, incomplete macros, waiting, no data, and large kJ figures. Check for cut-off text. Attach them to the pull request.
6. Run the profile check against fixtures for a good profile, a wrong bundle ID, a missing group and missing Data Protection, and read each message. Run `actionlint` on the workflow.
7. Search the diff for the group IDs. They appear only in the xcconfig, the example file and docs.
8. Confirm the setup issue is open, has the label, and matches `docs/testflight.md`.
9. No video: the only flow is a tap from the Home Screen, which CI can't drive. The pull request says so.

## Documentation

This plan updates both the documentation and `AGENTS.md`:

- **`docs/guide/widgets.md`** (new): add the widget on each platform, what it shows, the locked and waiting states, "As of", and *Limits* with the unverified list.
- **`docs/README.md`**: a line for that page. **`README.md`**: a feature line.
- **`docs/architecture.md`**: the extension in the table of parts, and the snapshot file under *Storage*.
- **`docs/testflight.md`**: steps 2, 4 and 7 (App Groups, App IDs, profiles, secrets), and a section for an account set up before widgets.
- **`docs/development.md`**: the layout, the new target's team, and the App Group override. Replace "whether a free Personal Team can sign an App Group is unverified" with what Apple's table says.
- **`docs/ci.md`**: the extension in the build and bundle check.
- **`docs/ui-text.md`**: the widget's name, "As of" and the two waiting texts.
- **`AGENTS.md`**: bundle IDs and App Group, a *Widgets* section (HealthCore only, `WidgetUpdater` is the only writer, no figures in the placeholder, never show another day's figures), and the exception to the menu-command rule beside Siri's.
- **`Config/Local.xcconfig.example`**: the App Group override.

## Resource Requirements

### Development Skills

SwiftUI and WidgetKit, App Groups and code signing on iOS and macOS, XcodeGen, GitHub Actions, and Swift tests on Linux.

### Technical Infrastructure

The Swift toolchain on Linux, a Mac VM or CI for everything Apple, and `actionlint`. No new dependency.

### The Owner

The Apple Developer account and the `testflight` environment's secrets, for the five steps above, and an iPhone and a Mac for the on-device checks.

## Integration Strategy

One pull request, titled as a feature. It stays unmerged until the owner's setup is done. It adds no schema version, backup field, menu command, shortcut or background mode.

## Notes

**Follow-ups, not in this plan:** logging or repeating a food from a widget, Control Centre controls, Live Activities, larger sizes, nutrient goals in the widget (after plan 93), weight or trends widgets, a scheduled background refresh, and layouts for StandBy or CarPlay. The system may show the small size in those places. While the iPhone is locked, it shows the placeholder there too.

**The unsigned build.** Proved in CI run 52675424100: Xcode 27.2 builds the app and the extension with the App Group and `REGISTER_APP_GROUPS`, ad hoc signed on macOS and unsigned for the iPhone simulator, with no warnings. Neither fallback was needed.

**Change log**

- 2026-12-29: During implementation, narrowed success criterion 2. The independent review showed that a timeline built before a flight keeps its old midnight, and Apple doesn't document a reload when the time zone changes.
- 2026-12-29: Refined once, autonomously. Checked the claims against the code. Added how the iPhone leaves the waiting state, the reload budget against hourly Active Energy, the file's single writer, and the signed-entitlements check. Reworded why iOS doesn't redact by default.

## Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore rules] --> 003[Task 003: HealthStore snapshot]
    001 --> 004[Task 004: Updater and Today link]
    002[Task 002: Extension target, unsigned build] --> 004
    003 --> 004
    001 --> 005[Task 005: Widget views]
    002 --> 005
    002 --> 006[Task 006: TestFlight signing, setup issue]
    004 --> 007[Task 007: Docs]
    005 --> 007
    006 --> 007
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rules and Project
**Parallel Tasks:**
- ✔️ Task 001: HealthCore widget snapshot, states and timeline
- ✔️ Task 002: The widget extension, its App Group and the unsigned build

### ✅ Phase 2: Snapshot, Views and Signing
**Parallel Tasks:**
- ✔️ Task 003: HealthStore builds the widget snapshot (depends on: 001)
- ✔️ Task 005: The Calories widget's views (depends on: 001, 002)
- ✔️ Task 006: TestFlight signing and the setup issue (depends on: 002)

### ✅ Phase 3: App Integration
**Parallel Tasks:**
- ✔️ Task 004: Write the snapshot, reload widgets and open Today (depends on: 001, 002, 003)

### ✅ Phase 4: Documentation
**Parallel Tasks:**
- ✔️ Task 007: The guide page, AGENTS.md and developer pages (depends on: 004, 005, 006)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-30

### Results

A *Calories* widget for iPhone and iPad (small, medium, circular, rectangular, inline) and the Mac (small, medium), the app code that feeds it, the TestFlight signing steps and checks, and the docs. The unsigned macOS and iPhone builds accept the App Group and the extension with no warnings, so no fallback was used. Pull request #459 must not be merged until the owner's setup in issue #458 is done.

### Noteworthy Events

- **Code Review:** Failed. The review gate skipped (no reviewer candidate passed its readiness check in this VM), so nothing was certified. It ran once.
- **Independent review:** one Opus subagent reviewed `git diff origin/main...HEAD` before the gate ran, while CI was building. It found no blocker.
  - Fixed: the updater reads through a new context, so it can't compare an old Active Energy value; opening the app always reloads the widget; the ring is hidden with the figures; missing lines in `docs/ui-text.md`, `docs/architecture.md` and the guide.
  - Left, and documented: a timeline built before a flight keeps its old midnight until it is reloaded. Success criterion 2 was narrowed to match.
- **Rendered images** showed three things no test did: redaction left the drawn ring visible, "Carbohydrate" was scaled down on the iPhone's medium size, and the no-goal state said the same thing twice. All three are fixed.
- Both Mac VMs were unreachable, so only CI built the Apple code. The tasks were done in one session instead of by a subagent for each.
- `origin/main` was merged in for its new device test script, which gained a *Widgets* session.

### Necessary follow-ups

- The owner's signing setup and the on-device checks, in issue #458.
- The features under *Notes* that this version leaves out.
