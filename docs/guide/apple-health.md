# Connect Apple Health

On iPhone and iPad, HealthTracker can sync with Apple Health. Connecting gives you *Active Energy* in your calories for the day, brings in weights from a scale or another app, and writes the food and weights you log to Health.

## What syncs

| Data | Direction | Notes |
| --- | --- | --- |
| *Active Energy* | Health to HealthTracker | Read as a total for each day, so *Calories Remaining* includes your activity, for example from an Apple Watch. |
| Weight | Both ways | Weights you log here are written to Health. Weights from other sources are imported. |
| Food | HealthTracker to Health | Each logged food is written with its energy and every nutrient Health has a type for, at the meal's time. Food is never read back from Health. |
| Birth date, sex and height | Health to HealthTracker | Read only to fill your *Profile*. Never written back. |

## Connect

1. Open *Settings* > *Apple Health* and choose *Connect Apple Health*. You can also connect from the "No activity data" state on *Today*, or in the welcome.
2. iOS shows its permission sheet. Allow the kinds of data you want to sync.

HealthTracker never asks at launch. The permission sheet appears only when you choose to connect.

The first sync imports your whole weight and *Active Energy* history and writes every food you have already logged. That can take a minute.

## See what is syncing

*Settings* > *Apple Health* lists each kind of data (weight, *Active Energy*, nutrition), the last sync time, and a *Sync Now* button.

Sync also runs by itself: when you open the app, a couple of seconds after you save a weight or a food, and in the background when Health has new data. iOS limits background work, so background updates can be late.

## Stop syncing

Turn off HealthTracker's access in the Health app. You can turn off one kind of data and leave the rest:

- A type you stop HealthTracker writing shows "Writing turned off in Health". Logging still works in the app.
- Apple Health doesn't tell an app whether it may read. So when there is no *Active Energy*, the app says "No data from Apple Health" and explains the two possible causes: nothing is recorded yet, or reading is turned off.

## Editing and deleting

- **Your own weights and food.** Edit or delete them in HealthTracker, and Health follows: the sample is replaced or removed, with no duplicate.
- **A weight you logged here, deleted in Health.** It is deleted from HealthTracker too.
- **Weights from other sources.** They are read-only in HealthTracker. See [Weight and Trends](weight-and-trends.md#weights-from-apple-health-are-read-only).

## On the Mac

A Mac has no Apple Health, so the Mac app doesn't connect to it. With iCloud sync on, the Mac sees the weights and *Active Energy* your iPhone imported, and the food and weights you log on the Mac reach Health when the iPhone next syncs. *Settings* > *Apple Health* on the Mac explains this.

Without iCloud sync, each device keeps its own data, and nothing from the Mac reaches Health.

## Limits

- **Real Apple Health behaviour is unverified.** The sync logic is tested against a stand-in for Apple Health, and the [on-device checklist](../health-sync.md#on-device-checklist) hasn't been run yet.
- **A nutrient turned off and on again.** If you turn off write access for a nutrient, food you delete or edit meanwhile leaves that nutrient's old value in Health. HealthTracker remembers, and cleans up once access is back.
- **Two iPhones or iPads without iCloud sync.** Each syncs with its own Health data. Nothing is duplicated, but a deletion on one device can't reach the other.

## Related

- [Calories and goals](goals.md)
- [Back up and restore](backup.md#apple-health-and-icloud), for what a restore does to Health data
- [Apple Health sync](../health-sync.md), for how it is built and the on-device checklist
