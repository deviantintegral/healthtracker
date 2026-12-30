# Widgets

HealthTracker has one widget, *Calories*. It shows what is left of today's calories on the Home Screen and Lock Screen of an iPhone or iPad, and on the desktop or in Notification Centre on a Mac. Choosing it opens the app on *Today*.

## Add the widget

Open HealthTracker once first, so the widget has figures to show.

- **Home Screen (iPhone and iPad):** touch and hold an empty area, choose *Edit* > *Add Widget*, and search for HealthTracker.
- **Lock Screen (iPhone and iPad):** touch and hold the Lock Screen, choose *Customize*, and add a widget from HealthTracker.
- **Mac:** Control-click the desktop, choose *Edit Widgets*, and search for HealthTracker.

## What it shows

With a daily goal, a ring fills as you eat, with what is left in its centre: "820 left", or "120 over" once you pass the goal. The figures are those of *Calories Remaining* on *Today*, *Active Energy* included. Without a goal there is no ring, and the widget shows the calories you have eaten.

| Size | Where | Shows |
| --- | --- | --- |
| Small | Home Screen, Mac | The ring, what you have eaten of the goal, and when the figures were last updated |
| Medium | Home Screen, Mac | The same, and today's protein, carbohydrate and fat |
| Circular, rectangular and inline | Lock Screen | What is left. The rectangular one adds what you have eaten. |

"≥ 62 g" means that some foods you logged don't list that nutrient, so the real total is at least that. Energy is in the unit you chose in *Settings* > *Units*.

## When it updates

The widget updates when you log, edit or delete something in the app, by Siri or from the watch, and when the app receives changes from iCloud or Apple Health. "As of 10:12", on the small and medium sizes, is when it last did. The Lock Screen sizes have no room for it.

The figures belong to one day. After midnight the widget says "Waiting for Today’s Calories" until HealthTracker runs again, because it can't know what your other devices have logged. Opening the app updates it.

## While the device is locked

The widget hides its figures while your iPhone or iPad is locked, and shows them when you unlock it. VoiceOver doesn't read them either.

## Limits

- **Read-only.** You can't log from the widget.
- **It can lag behind another device.** Something logged on another device appears once iCloud has delivered it to the app on this one.
- **It can lag after a flight.** When a new time zone changes the date, the widget may keep the previous day's figures until midnight where you left, or until HealthTracker runs again.
- **It keeps an open form.** If a form is open in the app, choosing the widget leaves it open and doesn't change the section.
- **Unverified on real devices.** Hiding figures on a locked device, opening *Today* from the widget (above all on the Mac), and the tinted and clear Home Screen styles haven't been tried on real devices yet ([issue #458](https://github.com/deviantintegral/healthtracker/issues/458)).

## Related

- [Calories and goals](goals.md)
- [Use the Apple Watch app](apple-watch.md)
- [Log food](log-food.md)
