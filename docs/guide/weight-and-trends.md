# Weight and Trends

*Weight* holds your weigh-ins and shows how far you are from your goal weight. *Trends* charts your weight, calories and macros over time. This page covers both, and explains how the numbers on the charts are calculated.

## Log a weight

Choose *Log Weight* in the *Weight* toolbar, or *File* > *Log Weight…* on the Mac. Enter the weight and, if you like, a note.

To change a weight you entered, open it and edit it. On the Mac and iPad, select it and use the inspector.

Other ways in:

- **Apple Health.** With Apple Health connected, weights from a smart scale, another app or the Health app are imported, and weights you log here are written to Health. See [Connect Apple Health](apple-health.md).
- **Apple Watch.** Turn the Digital Crown on the watch's *Weight* screen. See [Use the Apple Watch app](apple-watch.md).
- **Siri.** "Log my weight, 82.4 kilograms." See [Siri and Shortcuts](siri.md).

### Weights from Apple Health are read-only

A weight that came from another source in Apple Health shows where it came from ("From …") and can't be edited or deleted in HealthTracker. Apple Health only lets an app delete what it saved itself. Change or delete such a weight in the Health app, and it leaves HealthTracker at the next sync.

## Read the Weight header

With a weight goal set, the header shows your trend weight in large type with the goal beside it, a bar from your start weight to the goal, a progress line ("2.4 kg to go · by Mar 12") and the change since you set the goal ("Down 2.4 kg from 82.0 kg"). Tap it to open *My Goals*.

With weigh-ins but no goal, the header shows the trend weight and *Set a Goal*. See [Calories and goals](goals.md#set-a-weight-goal).

## Read the Trends charts

Pick a range at the top. Each window keeps its own range, and every range ends today.

| Range | What each point is |
| --- | --- |
| *Week* | One day, for 7 days |
| *Month* | One day, for the last 30 days |
| *6 Months* | A weekly average, for 26 weeks |
| *Year* | A weekly average, for 52 weeks |
| *All* | Your whole history. It draws what *Year* does while your history fits in a year, and monthly averages after that. |

On the Mac, *View* has the ranges as commands (⌥⌘1 to ⌥⌘5).

- **Weight** shows your weight trend. With a weight goal, a dashed line marks the goal weight.
- **Calories** shows what you ate against the day's budget, which is your daily goal plus that day's *Active Energy*. The goal is a dashed line.
- **Macros** shows protein, carbohydrate and fat in grams, and each one's average share of calories.

### Read a single day, week or month

Hover over a chart on the Mac, or tap it on iPhone and iPad, to read that point's values.

On the Mac and iPad, the inspector shows that day's calories, nutrients and weight, or that week's or month's averages. Its *Previous* and *Next* buttons step through the range. On the Mac, so do *View* > *Previous Day* (⌘[) and *Next Day* (⌘]), and *Go to Today* (⇧⌘T) returns to the latest.

## How it works

Nothing on *Trends* is stored. Every number is worked out from your log each time.

### How the trend weight is calculated

A single weigh-in moves with water, salt and the time of day. The trend weight smooths that out.

1. Weigh-ins on the same day are averaged.
2. Each day's average moves the trend one tenth of the way towards it. After a gap of several days, the next weigh-in counts for more.

The trend is worked out over your whole history, so a chart's range starts at the true trend, not at a fresh one. Progress to your goal weight is measured from the trend weight.

### How averages treat missing days

- A day with nothing logged is a gap, never a zero, and is left out of averages.
- A day whose foods state no energy is unknown, not 0, and is left out too.
- Today is drawn, but left out of averages and the on-budget count until it is over, so a half-logged day doesn't drag an average down.

When today is the only day logged in a range drawn as averages, the *Calories* and *Macros* cards say so and offer *Show Week*.

### How macro shares are calculated

Shares use 4 kcal per gram of protein and carbohydrate, and 9 kcal per gram of fat. They are shares of the three macros' combined energy, so they always add up to 100%.

### Limits

- Weights record no time zone. They are assigned to days in the device's current time zone, so a weigh-in can land on a different day after you change time zone.
- Weeks start on your region's first day of the week. The last week or month on a chart is the current, partial one.

## Related

- [Calories and goals](goals.md)
- [Connect Apple Health](apple-health.md)
- [Use the Apple Watch app](apple-watch.md)
