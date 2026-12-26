# Siri and Shortcuts

You can log food and weight, ask about your day, and fix the last thing you logged by asking Siri. Every action is also in the Shortcuts app. This page lists what to say, and what Siri will and won't do.

## What you can say

| To | Say, for example |
| --- | --- |
| Log food | "Log a medium apple for lunch" or "Log two eggs and a slice of toast for breakfast" |
| Log quick calories | "Log two slices of pizza at 260 calories each" |
| Log your weight | "Log my weight, 82.4 kilograms" |
| Ask about today | "How many calories do I have left?" or "How much protein have I had today?" |
| Ask about the past | "What did I have for breakfast yesterday?" or "What's my weight trend this month?" |
| Fix something | "Change that to two servings", "Move the banana to lunch" or "Delete the last thing I logged" |

Phrases that name the app work before Siri has learned it: "Log food in HealthTracker", "Calories left in HealthTracker". Say the name as two words, "Health Tracker", so Siri matches the installed app.

Your device must be unlocked for every action, including questions. Your health data is never read out from the Lock Screen.

## How Siri logs food

Siri logs only your own foods and recipes. It matches each food you say against *My Foods* and their serving sizes, ignoring case, accents, plurals and words like "a" or "the".

- **One exact match** is logged straight away.
- **No amount** logs the amount the amount screen would start at: your last amount, else one serving, else 100 g or 100 ml.
- **Several possible foods** make Siri ask which one.
- **An amount that fits nothing**, such as "two slices" of a food with no slice size, makes Siri ask how much.
- **Several foods** in one request go into one meal. Without a meal or a day, that is today's meal for the current time.

Recipes work the same way: "log a portion of turkey chili" logs one serving.

### Siri never estimates

If any food in a request isn't in your foods, nothing is logged. Siri says which food it couldn't find and offers to open *New Food* with the name filled in.

The exception is when you say the energy yourself. "Two slices of pizza at 260 calories each" logs Pizza, 2 slices, 520 kcal as Quick Calories, with no food created. For "two slices of pizza, 260 calories", Siri asks whether that is each or in total.

## Fix or delete with Siri

- Siri always asks before it deletes.
- In *Log* and *Weight*, Siri knows which entry is on screen, so "delete that" acts on the one you are looking at.
- Weights from Apple Health are read-only. Siri tells you to change or delete them in the Health app.

Siri's changes are saved at once but don't join a window's undo history. To correct one, ask Siri ("change that", "delete that") or fix it in the app.

## Find foods with Spotlight

Your foods and logged foods are added to the Spotlight index on your device, so Siri and Spotlight can find "the granola I had Tuesday". The index stays on the device. Weights, goals and totals aren't indexed: Siri reads them when you ask.

## Limits

- **Reference Foods and restaurant menus aren't matched.** Copy a food into *My Foods* first, by logging it once in the app.
- **On the Mac,** the same actions appear in Shortcuts and Spotlight. Whether Siri itself reaches them on macOS 27 hasn't been checked.
- **Unverified on a device.** Siri can't run in automated tests. Live Siri, the Spotlight results, and a Siri-logged weight reaching Apple Health still need checking on a device.

## Related

- [Log food](log-food.md)
- [Foods and Reference Foods](foods.md)
- [Weight and Trends](weight-and-trends.md)
