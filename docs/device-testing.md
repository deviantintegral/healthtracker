# Test on real devices

This page is the one script for every check that CI, a simulator and the Mac VMs can't make: Apple Health, iCloud, Siri, the Apple Watch, cameras, Apple Intelligence and TestFlight. Run the sessions in order. They are arranged so that each device is set up as few times as possible, and the steps that erase data come last.

Until a step has passed here, what it checks is **unverified**.

## Before you start

### Devices and accounts

| You need | For |
| --- | --- |
| An iPhone with Apple Intelligence, and Apple Health data: weights, *Active Energy*, birth date, sex and height | Most sessions |
| A Mac with Apple Intelligence, a built-in camera and Xcode | Building, and most sessions |
| An iPad with Apple Health data | [First launch](#first-launch), [Set up again](#set-up-again) and one restaurant step |
| An Apple Watch paired with the iPhone | [Apple Watch](#apple-watch) |
| A USB webcam | [Mac cameras](#mac-cameras) |
| A second Apple Account that has never had HealthTracker | [Set up again](#set-up-again) |
| A paid Apple Developer account | Every session that uses iCloud, and [TestFlight](#testflight) |

Sign the iPhone, iPad and Mac in to the same Apple Account.

### Builds

- **Every session but the last** uses HealthTracker Dev: a Debug build from Xcode with iCloud sync [turned on](icloud-sync.md#turn-on-icloud-sync-in-your-own-build). It syncs through CloudKit's Development environment, so your TestFlight data is never touched. [Run on your own iPhone](development.md#run-on-your-own-iphone) covers signing.
- **[TestFlight](#testflight)** uses an uploaded build, which syncs through Production.

Install the TestFlight app last if you can. Both apps open the same files and answer to the same name in Siri. If it is already on a device, check which app opened the file or answered.

Apple Health is one store for both apps. HealthTracker Dev writes its test food and weights to your real Health data, so read "no duplicates" below as one sample from HealthTracker Dev. [Backup and Fresh Start](#backup-and-fresh-start) ends by removing them.

### Start from empty

First launches can be checked only once for each install, and only while iCloud holds what the step expects.

1. Follow [Reset Development](testflight.md#reset-development). It deletes HealthTracker Dev from every device and empties the Development environment.
2. On the Mac, also delete the folder `~/Library/Containers/ca.furrypaws.healthtracker.app.dev`. Deleting a Mac app leaves its data there.
3. In Xcode, choose *Edit Scheme* > *Run* > *Info* > *Wait for the executable to be launched*. Xcode then installs the app without opening it, so you choose when its first launch is.

"Reinstall" below means the same for one device: delete HealthTracker Dev (and that folder on the Mac), then install it again.

### Sessions

| Order | Session | Skip it without |
| --- | --- | --- |
| 1 | [First launch](#first-launch) | A paid developer account. Skip only the iPad steps without an iPad. |
| 2 | [iCloud sync](#icloud-sync) | A paid developer account, or a second device |
| 3 | [Apple Health](#apple-health) | An iPhone. Connect in *Settings* > *Apple Health* first if you skipped session 1. |
| 4 | [Siri and Shortcuts](#siri-and-shortcuts) | An iPhone |
| 5 | [Apple Watch](#apple-watch) | An Apple Watch |
| 6 | [Widgets](#widgets) | Nothing: skip the steps for a device you don't have |
| 7 | [Mac cameras](#mac-cameras) | A Mac with a camera |
| 8 | [Mac evaluations](#mac-evaluations) | A Mac with Apple Intelligence |
| 9 | [Restaurant menus](#restaurant-menus) | Nothing: skip the steps for a device you don't have |
| 10 | [Set up again](#set-up-again) | A paid developer account. Skip only the iPad steps without an iPad or a second Apple Account. |
| 11 | [Backup and Fresh Start](#backup-and-fresh-start) | Nothing: skip the steps for a device you don't have |
| 12 | [TestFlight](#testflight) | A paid developer account |

Name a step by its session and number, such as "Apple Health 7". The end of each step says where it comes from: an issue, a page whose *unverified* statement it settles, or the *iCloud* or *Health* checklist, which this page replaces.

## First launch

1. **iPad, offline.** Turn on Airplane Mode, then open HealthTracker Dev for the first time. "Syncing with iCloud…" shows and says you're offline, and *Set Up Now* opens the full welcome. ([#385], which also expects the welcome to open by itself after 60 seconds. The check no longer has a time limit, so expect it to wait.)
2. **iPad, profile refused.** In that welcome, connect Apple Health and refuse birth date, sex and height. Those fields stay empty, and the welcome goes on. ([#385]) Then delete the app and turn off Airplane Mode.
3. **iPhone.** Open the app for the first time, go through the welcome and connect Apple Health there, allowing everything. It fills an empty birth date, sex and height, with one permission sheet. ([#385]) Check the *Profile* before you go on.
4. **Mac.** Open the app on a Mac that has never run HealthTracker. "Syncing with iCloud…" shows with "This can take a minute.", then the app, with no welcome. *Settings* > *My Goals* > *Profile* and the units match the iPhone. Note how long the check took. ([#385], iCloud checklist)
5. **iPad.** Reinstall the app and open it. After the check, only the Apple Health page shows. After connecting it, the app opens. ([#385], iCloud checklist)

## iCloud sync

Device A is the iPhone and device B is the Mac.

1. On device A, open *Foods* and add a food with a name, energy and at least two other nutrients (for example protein and sodium). Bring the app to the foreground on device B. Within a minute or so the food appears in *Foods* with the same nutrient values. (iCloud checklist)
2. On device B, open *Log* and use *Add Food* in one of today's empty meals to log one serving of that food. The meal is saved with it. On device A, the meal and entry appear in *Log*, and *Today*'s remaining calories match device B. (iCloud checklist)
3. On device A, delete the meal. On device B it disappears, and the food stays in *Foods*. (iCloud checklist)
4. On the Mac, log an entry, then choose *Edit* > *Undo*. The entry goes away. (iCloud checklist)
5. On device A, star a food in *Foods*. On device B it shows the star and appears under *Favourites* in Add Food. (iCloud checklist)
6. On device A, build a recipe from two foods, and a second recipe that contains the first. On device B both arrive intact: the same ingredients, amounts and nutrition per serving, and the outer recipe still lists the inner one. (iCloud checklist)
7. On device A, edit an ingredient food. On device B both recipes show the recalculated values. (iCloud checklist)
8. On device A, add a photo and a rating to a recipe. On device B, *Foods* shows both, and the recipe editor shows them too. (iCloud checklist)
9. On device A, save a food from a scan. On device B, *Show Photos* opens both its front and its nutrition panel photos. (iCloud checklist)
10. On device A, copy a reference food (*Add to My Foods*, or log it). On device B the same food appears in *Foods*, and using that reference food there reuses it instead of adding a second copy. (iCloud checklist)
11. On device A, change *Settings* > *Units* > *Energy* to kJ. Bring the app to the foreground on device B. It shows energy in kJ, and its Settings shows Kilojoules. (iCloud checklist)
12. Open *Settings* > *Backup & Restore* on each device. *iCloud Sync* says "Last sync completed" with a recent *Last Upload* and *Last Download*. Log a food: it changes to "Waiting for iCloud" or "Syncing…", then back, with a new *Last Upload*. (iCloud checklist)
13. Turn on Airplane Mode and log a food. *iCloud Sync* says "Offline" or "Waiting for iCloud", not "Last sync completed" or "Sync problem", and recovers once online. (iCloud checklist)
14. Run `swift run --package-path Packages/HealthCore CloudKitSchemaTool check Packages/HealthStore/CloudKitSchema.ckdb`, which CI's Linux job also runs. It exits 0 when every field is encrypted or allowed. (iCloud checklist)
15. In CloudKit Console (Development), open `CD_Food` and `CD_RestaurantMenu`. Both exist, `CD_Food` has the menu item ID field, and their value fields have encrypted types, asset fields aside. ([#424], iCloud checklist)

## Apple Health

Use the iPhone from session 1, where Apple Health is connected. Connecting from Settings is checked in [Set up again](#set-up-again), on a device that isn't connected yet. All steps come from the Health checklist.

1. **Backfill**: after the first sync, *Today* shows today's *Active Energy* in remaining calories, and the *Weight* screen lists your Health weight history, each with its source.
2. **Weight, app to Health**: add a weight in the app. It appears in the Health app's Weight data, with HealthTracker as the source.
3. **Weight, Health to app**: add a weight in the Health app. Bring HealthTracker to the foreground. The weight appears on the *Weight* screen, read-only, with its source.
4. **App weight edit**: edit the app weight from step 2. Health shows the new value, with no duplicate sample.
5. **Rapid edits**: edit the same app weight twice in quick succession, then bring HealthTracker to the foreground to sync again. Health shows exactly one sample for it, with the latest value, and the weight is still in the app. HealthKit is expected to keep one sample per sync identifier, replacing it only on a higher sync version. `FakeHealthGateway` assumes a save at an equal or lower version is silently ignored rather than an error. Both are **unverified** on a device.
6. **App weight delete, in the app**: delete that weight in the app. It disappears from Health.
7. **App weight delete, in Health**: add another weight in the app, sync, then delete it in the Health app. It disappears from the app.
8. **Health-sourced weight delete**: confirm the app offers no edit or delete for the weight from step 3 (or a smart-scale weight). Then delete it in the Health app. It disappears from the app.
9. **Food write**: log a food with energy and some other nutrients. Health > Nutrition shows the energy and nutrients at the meal time.
10. **Food edit**: change the entry's amount, and move its meal to another time. Health shows the new values and time, with no duplicates.
11. **Food delete**: delete the entry, then a whole meal. Their nutrition data disappears from Health.
12. **Partial permission**: in the Health app, turn off HealthTracker's write access for weight. *Settings* > *Apple Health* shows weight as "Writing turned off in Apple Health", and logging a weight still works in the app. Turn access back on afterwards.
13. **Nutrient turned off and back on**: log a food with energy and protein and sync. In the Health app, turn off HealthTracker's write access for protein, then delete the food in the app and sync. The energy disappears from Health and the protein stays. Turn protein back on and sync: the protein disappears too.
14. **Across devices**: on the Mac, Health weights and *Active Energy* from the iPhone appear, and food logged there reaches Health once the iPhone syncs.
15. **Background updates**: with HealthTracker in the background, step on a smart scale or add a weight in Health, then wait. Open HealthTracker: the weight is already there. Check that *Active Energy* for today updates within a few hours without opening the app. Carry on with sessions that don't use the iPhone meanwhile, such as [Mac cameras](#mac-cameras).

## Siri and Shortcuts

In *Foods*, have an apple with a medium size, an egg, toast with a slice size and a banana, and no pizza. Unlock the iPhone: Siri refuses every action while it is locked. The [phrases](guide/siri.md#what-you-can-say) are the guide's.

1. Say "Calories left in Health Tracker", then "How many calories do I have left?" Siri's answer matches *Today*. ([Siri guide](guide/siri.md#limits))
2. Say "Log a medium apple for lunch". The apple is in today's lunch. (Siri guide)
3. Say "Log two eggs and a slice of toast for breakfast". Both foods go into one meal. (Siri guide)
4. Ask Siri to log a food that isn't in *My Foods*, with no calories. Nothing is logged, and Siri names the food and offers to open *New Food* with the name filled in. (Siri guide)
5. Use *Log Quick Calories* and say "260 calories". It logs 260 kcal, not 0.26. ([#341])
6. Say "Log 2 slices of pizza at 260 calories each". It logs Pizza, 2 slices, 520 kcal. ([#341])
7. Say "Log 2 slices of pizza, 260 calories". Siri asks "Is that 260 calories each, or in total?" ([#341])
8. Put two unclear items like that in one request. Note whether Siri asks the question once for each item. ([#341])
9. Say "Log my weight, 82.4 kilograms". The weight is in *Weight*, and reaches Apple Health. (Siri guide)
10. Ask "What did I have for breakfast yesterday?" and "What's my weight trend this month?" The answers match *Log* and *Trends*. (Siri guide)
11. Say "Change that to two servings", "Move the banana to lunch" and "Delete the last thing I logged". Each changes the entry you mean, and Siri asks before it deletes. (Siri guide)
12. Search Spotlight for a food you logged. It is in the results. (Siri guide)
13. On the Mac, find the same actions in Shortcuts and Spotlight. Then ask Siri "Calories left in Health Tracker", and note whether Siri itself reaches the app. (Siri guide)

## Apple Watch

1. [Put the watch app on the watch](development.md#put-the-watch-app-on-a-watch) from Xcode, then open HealthTracker Dev on the iPhone. The watch app installs, and shows today's numbers instead of "Waiting for Your iPhone". ([Development](development.md#put-the-watch-app-on-a-watch))
2. Log a food with the iPhone nearby, then *Undo*. The entry goes from the iPhone's *Log*, the watch says "Deleted", and *Today*'s gauge updates. ([#358])
3. Log with the iPhone out of reach ("Sent, will log…"), then *Undo* ("Sent, will delete…"). Bring the iPhone back. Nothing is left in the *Log*, and the watch says "Deleted". ([#358])
4. Undo a log that was the only food in its meal. The meal goes too. ([#358])
5. Undo a log whose meal holds other foods. The meal stays. ([#358])
6. With Apple Health connected, undo a food that has already reached Health. Its samples are removed after the next sync. ([#358])
7. Turn on VoiceOver on the watch. It reads the gauge once ("820 kcal left, 1,180 eaten of 2,000") without a percentage, and the *Undo* button as "Undo Logging ‹food›". ([#358])

## Widgets

[Set up signing](testflight.md#if-testflight-was-set-up-before-the-widget) for the widget first, and set your team on its target. All steps come from [#458].

1. Add the small and medium *Calories* widgets to the iPhone's Home Screen, and the circular, rectangular and inline ones to its Lock Screen. The gallery shows sample figures at worst, and the placed widgets show today's.
2. Lock the iPhone. The Lock Screen figures are hidden, on the Always-On display and in Today View too, and VoiceOver doesn't read them. They appear once Face ID succeeds. Repeat on an iPad.
3. Tap a widget with the app on another section, then with it closed. *Today* opens. With a form open, the form stays.
4. Add the small and medium widgets to the Mac's desktop. macOS never asks whether HealthTracker may access data from other apps.
5. Click the Mac widget. The app opens, and shows *Today*. Note which of the two happens.
6. Log a food in the app and go straight to the Home Screen. Then log one by Siri, on the watch, and on another device. The widget follows each time.
7. Look at the widget after midnight, before you open the app. It says "Waiting for Today’s Calories", or shows the new day if the app has run since. Then change the time zone so that the date changes, and note what it shows before and after you open the app.
8. Choose the tinted and the clear Home Screen styles, and a larger text size. Everything is readable.

## Mac cameras

To see the camera prompt again, quit the app and run `tccutil reset Camera ca.furrypaws.healthtracker.app.dev`. All steps come from [#136].

1. Choose *Scan with Camera…* in Scan Food as the first use of a camera. The camera permission prompt appears.
2. With the iPhone nearby, open the camera sheet. It starts on the iPhone.
3. Unplug the current camera. The sheet switches to another, or shows "No Camera Found" when none is left.
4. Read EAN-13, UPC-A and UPC-E packages live with the built-in camera, a USB webcam and a Continuity Camera iPhone. Each reads. Note how quickly, whether it ever misreads, and the app's CPU use in Activity Monitor while scanning.
5. Switch cameras with the camera menu during a scan. Note whether scanning carries on with the new camera.
6. Scan a barcode from the *Foods* toolbar, then from *Log* > *Add Food*. The camera sheet closes by itself both times.
7. Use *Take Photo…* in the *Front* and *Nutrition Panel* slots. Each photo lands in its slot.

## Mac evaluations

These run from the repository on a Mac with Apple Intelligence turned on, and need no HealthTracker data.

1. **Label scans.** Run the [label scanning evaluation](label-scanning.md#fixtures-and-the-evaluation). Compare the names and brands in its report with the ones listed in the issue. ([#411])

   ```sh
   LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
   ```

2. **Menu columns.** Run the [menu header evaluation](restaurant-menus.md#column-suggestions). Its report compares each suggested nutrient with the expected one. ([Restaurant menus for developers](restaurant-menus.md#column-suggestions))
3. **Real menus, optional.** [Measure the reader on real files](restaurant-menus.md#measure-the-reader-on-real-files). It runs the fixed rules only, not the model. Try any headers it lists under "Columns not read" in the app. ([#424])

## Restaurant menus

The test file is `no-serving-allergens.pdf`, in `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/RestaurantMenus/pdfs/`. Also have a restaurant's own nutrition PDF, a nutrition page to import by link, and a menu with several hundred foods. All steps come from [#424].

1. **iPhone:** share a PDF to HealthTracker from Safari's share sheet. The import opens and reads it.
2. **iPhone:** open a PDF with HealthTracker from Files. The import opens and reads it. Save the menu.
3. **iCloud:** the menu you saved on the iPhone appears on the Mac with all its foods.
4. **iCloud:** on the Mac, rename the menu, add to it from a newer import, then delete it. Each change arrives on the iPhone.
5. **Mac:** open a PDF with HealthTracker from the Finder. The import opens and reads it.
6. **Mac:** drag a PDF from the Finder onto *Foods*. The import opens and reads it.
7. **Mac:** copy a PDF, then choose *Edit* > *Paste* (⌘V) in the import sheet. The import reads it.
8. **Mac, two windows:** *File* > *Import Restaurant Menu…* acts on the frontmost window, and an opened PDF goes to one window only.
9. **iPad:** check the *Restaurants* row, an import, and a restaurant food in the inspector.
10. Open the menu with several hundred foods. It scrolls smoothly in the preview and in the restaurant's menu.
11. With VoiceOver on, go through the preview and the list of differences between *My Foods* and the menu. VoiceOver reads the preview's columns (including "guess") and the differences.
12. Import a menu from a link, then choose *Open Link* in the restaurant's menu. It opens the source page.
13. **Apple Intelligence on,** on the iPhone or Mac: import the test file. "Roughage (g)" is read as fibre and marked Guess, or stays *Not Used*. No other column changes because of the model, and no value differs from the file.
14. **Apple Intelligence off:** import it again. The preview says which columns weren't read. Turn Apple Intelligence back on afterwards.

## Set up again

The iPhone now has data to download. This session reinstalls only the Mac and the iPad, so leave the iPhone as it is.

Don't restore sample data on the iPhone to get a longer history: with Apple Health connected, it would be written to Health.

1. **Mac, long history.** Reinstall and open the app, with a long history on the iPhone. The check stays up until all of it is on the Mac, however long that takes. "This can take a minute." gives way to the line about the first sync after a minute. Turn Wi-Fi off during it: the line says you're offline. Quit and reopen: the check comes back. ([#385], iCloud checklist)
2. **Mac, *Set Up Now*.** Reinstall and open the app. Choose *Set Up Now* at once, and type a height and a unit that differ from the iPhone's. When the offer appears, choose *Use iCloud Data*. The Mac and the iPhone both show the iPhone's profile, goals and units. (iCloud checklist)
3. **iPad, sign out.** Sign out of iCloud on the iPad. *iCloud Sync* says "Not signed in to iCloud". (iCloud checklist)
4. **iPad, signed out.** Reinstall and open the app. The full welcome opens almost at once. ([#385])
5. **iPad, connect from Settings.** Choose *Skip Setup*, open *Settings* > *Apple Health* and tap *Connect Apple Health*. The permission sheet appears (and not before). Allow everything. If no sheet appears, iOS may have kept the iPad's earlier answers, so note that rather than a failure. (Health checklist)
6. **iPad, new account.** Delete the app, sign in to the second Apple Account, then install and open the app. The full welcome opens after a few seconds, well before 60. If it takes 60 seconds, note it on the issue. ([#385], iCloud checklist)
7. **Keychain reset, optional.** Use only a test account: resetting its end-to-end encrypted data also deletes its saved passwords. With some foods in the app and a second device on that account, reset the account's iCloud Keychain, then open the app. It uploads its local data again, and the other device gets it. ([iCloud sync for developers](icloud-sync.md#encryption))

Sign the iPad back in to your own account when you finish.

## Backup and Fresh Start

These steps replace and erase HealthTracker Dev's data on every device. Keep the iPhone's Apple Health connected.

1. **Mac:** choose *File* > *Export Backup…* (⇧⌘E) and save the file with the save panel. The `.htbackup` file is in the folder you chose. ([Backup guide](guide/backup.md#limits))
2. **iPhone:** export a backup from *Settings* > *Backup & Restore*, and save it in Files. The file is there. (Backup guide)
3. **Mac and iPhone:** export as CSV. The app asks for a folder and saves two files into it, the food log and the weights. (Backup guide)
4. **iPhone:** log another food, then restore the backup from step 2, choosing it in the open panel. The Mac ends up with the same foods, meals and weights as the iPhone. (iCloud checklist, Backup guide)
5. **Mac:** restore the older backup from step 1. On the iPhone, weights from Health and past days of *Active Energy* are unchanged. (iCloud checklist)
6. **Fresh Start from another device:** run *File* > *Fresh Start…* on the Mac. Once it reaches the iPhone, the iPhone reads only recent days of *Active Energy* again. (Backup guide) Then choose *File* > *Restore Previous Data…* on the Mac, and wait for the data to reach the iPhone.
7. **Fresh Start, Health kept:** with some app weights and food in Health, run *Settings* > *Backup & Restore* > *Fresh Start…* on the iPhone with *Also remove from Apple Health* off. After a sync, HealthTracker is empty, apart from weights imported from Health, and Health still shows the app's weights and nutrition, once each. *Restore Previous Data* brings them back to the app, with no duplicates in Health. (Health checklist)
8. **Fresh Start, Health removed:** run Fresh Start again with the option on. After a sync, HealthTracker's weights and nutrition are gone from Health, and weights from other sources stay. *Restore Previous Data* writes them back to Health after the next sync. (Health checklist)

To clean up, run Fresh Start on the iPhone once more with *Also remove from Apple Health* on, and let it sync. The test data is then gone from Health.

## TestFlight

[Upload a build](testflight.md#8-upload-a-build) covers the commands and the approval.

1. Start an upload with `gh workflow run testflight.yml --ref main`. The *iCloud schema* check passes, and the run reaches the approval. ([#452])
2. Approve it. Both builds appear in TestFlight as "Ready to Test", with no export compliance question. ([#378])
3. Install the TestFlight app on the iPhone and the Mac, next to HealthTracker Dev. They install side by side, each with its own data. ([#378])
4. Log a food in the TestFlight app on the iPhone. It appears in the TestFlight app on the Mac, and a change on the Mac reaches the iPhone. ([#378])
5. **Optional:** install the watch app from TestFlight and log a food. The food is in the iPhone's *Log*. ([#378])
6. At the next release, merge the release-please pull request. An upload of that release starts and waits for approval. ([#378])

## Record the results

- **A step passed:** tick its box on the issue named at the end of the step. When an issue has no boxes, comment with the result.
- **A step failed:** open an issue for each failure. Name the step ("Apple Health 7"), the device, its system version and the build, and say what happened. Link it from the source issue.
- **A step has no issue:** when every step from that page or checklist has passed, remove the matching **unverified** statement from the docs. For Apple Health, those are in [Connect Apple Health](guide/apple-health.md#limits) and in Apple Health 5 above.

## Limits

These checks are left out on purpose:

- **Data licences** ([issue #153](https://github.com/deviantintegral/healthtracker/issues/153)) are a reading task, not a device test.
- **A free Personal Team.** Whether one can sign HealthKit's background delivery and the watch's App Group is **unverified**. It needs an Apple Account outside the paid team, and bundle IDs of its own.
- **Private Cloud Compute.** Its entitlement is **unverified**, and Apple has to grant it before a build can be signed with it.

## Related

- [Set up a development environment](development.md)
- [iCloud sync for developers](icloud-sync.md)
- [Apple Health sync](health-sync.md)
- [TestFlight](testflight.md)
- [Mac VMs](mac-vm.md), for the tests that don't need a real device

[#136]: https://github.com/deviantintegral/healthtracker/issues/136
[#341]: https://github.com/deviantintegral/healthtracker/issues/341
[#358]: https://github.com/deviantintegral/healthtracker/issues/358
[#378]: https://github.com/deviantintegral/healthtracker/issues/378
[#385]: https://github.com/deviantintegral/healthtracker/issues/385
[#411]: https://github.com/deviantintegral/healthtracker/issues/411
[#424]: https://github.com/deviantintegral/healthtracker/issues/424
[#452]: https://github.com/deviantintegral/healthtracker/issues/452
[#458]: https://github.com/deviantintegral/healthtracker/issues/458
