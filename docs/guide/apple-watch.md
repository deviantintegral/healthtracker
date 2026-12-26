# Use the Apple Watch app

The Apple Watch app is a small companion to the iPhone app. Use it to see your calories for the day, log a food you eat often, log quick calories, and log your weight. It comes with the iPhone app and needs watchOS 26, on an Apple Watch Series 7 or later.

The watch keeps no data of its own. Your iPhone sends it today's numbers and your foods, and the iPhone writes everything you log. So the first time, open HealthTracker on your iPhone: until then the watch says "Waiting for Your iPhone".

Swipe up and down between three screens.

## Today

With a daily goal, *Today* shows a ring with what is left in its centre: "820 left", or "120 over" once you pass the goal. The line below reads "1,180 eaten of 2,000 kcal". Energy is in the unit your iPhone uses.

Without a goal there is no ring. You see the calories you have eaten, and a line telling you to set a goal on the iPhone.

Below are today's meals in time order, each with its time, energy and foods. The list is read-only: edit meals on the iPhone.

Each morning, until the iPhone sends the new day's numbers, *Today* says "Waiting for Today's Calories". Logging still works meanwhile.

## Log a food

1. On the *Log* screen, tap *Log Food*.
2. Pick a food. The list shows the iPhone's favourites, then its recent foods. To find another, use the search field.
3. One tap logs it, with the amount shown, into the meal that fits the current time.

The amount is the one you logged last time, in the unit you used. To log a different amount, use the iPhone.

Search looks through your own foods and recipes on the iPhone, not the Reference Foods or your restaurant menus. When the iPhone isn't nearby, search filters the listed foods instead, and says so.

A food you have never logged isn't listed or found, because the watch has no amount to log it with. Neither is a food whose last amount no longer fits its label.

## Log quick calories

1. On the *Log* screen, tap *Quick Calories*.
2. Type the energy of one serving on the number pad.
3. To log more than one serving, use − and +. The total shows under them.
4. Tap *Log*.

It goes into the current meal as "Quick Calories", with no food created. To name it, or to add protein, carbohydrate and fat, edit it on the iPhone afterwards.

## Undo a log

*Undo* appears under the last food or quick calories you logged. It asks the iPhone to delete what that tap logged, even if you have since edited or moved it on the iPhone. The watch then says "Deleted".

*Undo* is offered only for the last log, until you log something else, relaunch the watch app, or the day changes. If the iPhone can't do it (for example, the log is older than the last 100 requests it remembers), the watch says "Couldn't undo this. Delete it on your iPhone."

## Log your weight

1. On the *Weight* screen, turn the Digital Crown to set the weight. It starts at your last weight and moves in steps of 0.1.
2. Tap *Log*.

Below, you see your latest weight and when it was taken: "Last: 72.4 kg · Today 7:42". If you entered it in HealthTracker, *Edit* lets you change its value. A weight from Apple Health says so and can't be edited.

With a weight goal set, a line shows your progress, worded as on the iPhone.

## Add the complication

HealthTracker has one complication, *Calories*, in circular, rectangular, inline and corner styles. It shows what is left of today's goal: "820 kcal left". Tapping it opens the watch app on *Today*.

The ring measures what you have eaten against the day's allowance, so it is full only when you are over. With no goal it shows calories eaten.

## When the iPhone isn't nearby

You can still log. The watch says "Sent, will log when your iPhone is nearby", and the iPhone logs it, at the time you tapped, when iOS next lets the app run. The message then turns into a check, or says why the food wasn't logged. The same goes for *Undo*.

## Limits

- **No new foods and no editing foods** on the watch.
- **Whole servings only** for quick calories, up to 100, and whole numbers below 10,000 kcal a serving.
- **Up to 20 foods** in the picker (favourites first, then recent ones), and up to 30 foods across the day on *Today*.
- **The complication can lag.** watchOS allows about 50 complication updates a day. After midnight the complication keeps the previous day's numbers until the iPhone sends new ones.
- **No watch undo in the app's Undo.** What the watch logs doesn't join a window's undo history. Use the watch's *Undo*, or delete it on the iPhone.
- **iPhone only.** The watch doesn't pair with an iPad or a Mac.
- **Unverified on a real watch.** The watch's *Undo* hasn't been tried on a real Apple Watch and iPhone yet ([issue #358](https://github.com/deviantintegral/healthtracker/issues/358)).

## Related

- [Log food](log-food.md)
- [Weight and Trends](weight-and-trends.md)
- [Calories and goals](goals.md)
