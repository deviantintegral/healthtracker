# Calories and goals

*Today* shows how many calories you have left, and *Settings* > *My Goals* is where you set the goals behind that number. This page explains the number, the daily goal, the weight goal, and the protein goal and sodium limit.

Every figure the weight goal gives you is an estimate. HealthTracker uses about 7,700 kcal per kilogram of body change, and real bodies vary. It is a tool for tracking, not medical advice.

## Read Today

*Calories Remaining* is a sum:

> Daily Goal − Food + Active Energy = Remaining

- *Daily Goal* is the goal you set.
- *Food* is what you have logged today.
- *Active Energy* is what Apple Health says you burned by moving. It shows only when there is activity data. See [Connect Apple Health](apple-health.md).

The day's budget is your goal plus *Active Energy*. *Today* shows *Calories Remaining* and *Active Energy* at the top in large type. Once you eat more than the budget, it shows *Calories Over*. The bar under it compares the food you ate with the budget.

Below are the *Calories* section, which shows the same sum line by line, then today's log, then the day's *Nutrients*. Today's log is the Log's own view of today, with the same editing. See [Log food](log-food.md).

With no goal, *Calories Remaining* shows "No goal", and *Set a Goal* opens *Settings* > *My Goals*.

A nutrient total marked "≥" is incomplete: some of the day's foods don't state that nutrient, so the real total may be higher. See [Read a protein or sodium row](#read-a-protein-or-sodium-row) for what that means against a goal.

## Set a daily calorie goal

1. Open *Settings* > *My Goals*. On iPhone, the *Daily Goal* row on *Today* opens it directly. Where *Today* has an inspector (the Mac and a wide iPad), use *Change Goal* in the inspector.
2. Type the goal into the *Daily Goal* field.

There is no *Save* button. The field saves when you leave it, close *Settings*, or press Return on the Mac. An empty or unchanged value saves nothing.

A goal applies from the day you set it. Setting it twice on one day updates that day's goal. *Goal History* lists the goals you have had.

## Set a protein goal or sodium limit

A *Protein Goal* is an amount to reach, in grams. A *Sodium Limit* is an amount to stay under, in milligrams. Both are optional. HealthTracker never suggests an amount for either, so type the one you want.

1. Open *Settings* > *My Goals* and find *Protein and Sodium*.
2. Type a whole number into *Protein Goal*, *Sodium Limit* or both.

As with *Daily Goal*, there is no *Save* button, and an empty field or zero saves nothing. A goal applies from today, so past days keep the goal they had. *Protein and Sodium History* lists your changes.

To remove one, choose *Clear Protein Goal* or *Clear Sodium Limit*. Emptying the field doesn't remove it. You can undo a clear.

An older version of HealthTracker doesn't show these goals, and it [can't restore a backup](backup.md#restore-from-a-backup) made by a version that has them.

### Read a protein or sodium row

Once you have set a goal and logged something that day, the nutrient's row in *Nutrients* shows the total against the goal ("84 g of 120 g"), a bar, and one of these lines:

| Line | What it means |
| --- | --- |
| "36 g under goal" | The protein still to eat to reach your goal. |
| "Goal Reached" | Your protein is at or over the goal. |
| "600 mg under limit" | The sodium left before your limit. |
| "At limit" | Your sodium equals the limit. |
| "200 mg over limit" | Your sodium is past the limit. |
| "At least 200 mg over limit" | The foods that list sodium already put you this far over. |
| "May be higher: some foods don’t list it" | The total so far doesn't reach your protein goal or pass your sodium limit, but the missing amounts could change that. |
| "Goal 120 g. None of the foods list it" or "Limit 2,300 mg. None of the foods list it" | The row reads "Not listed" and has no bar. |

"≥" before a total means it is incomplete: some foods don't state the nutrient, so the real total is at least that much. HealthTracker never calls an incomplete total under its limit.

Where *Today* has an inspector, select the row to see the foods behind the total, those that don't list the nutrient, and since when the goal applies. The day details in the *Trends* inspector show the same rows for a past day, against the goal it had.

## Set a weight goal

In *Settings* > *My Goals*, under *Weight Goal*, enter a *Goal Weight*. A *Target Date* is optional, and it changes what the app tells you:

- **With a target date,** you get a recommendation: "To reach 70.0 kg by Mar 12, set your daily goal to 1,850 calories." *Use This Goal* saves that number as today's daily goal. Nothing changes until you choose it, and you can undo it.
- **Without a target date,** you get a projection from your current daily goal: when you would reach the goal weight ("around Mar 12"), that your weight isn't moving towards it, or that it would take more than 2 years.

We recommend setting a target date if you want the app to suggest a daily goal, and leaving it out if you already have a daily goal you like and want to know where it leads.

A goal saved with *Use This Goal* says "From your weight goal" under *Daily Goal* on *Today* and in *Goal History*. A goal you type never gets that line.

To remove the goal, choose *Clear Weight Goal*. *Target Date* and *Birth Date* are rows with *Add*. A date is saved only when you pick one and choose *Done*, and the picker's *Remove* clears it.

### When the target date is out of reach

HealthTracker never recommends a daily goal of zero or less. When a target date would need one, it gives no number: "You can’t reach 70.0 kg by Jan 16, 2027 by eating less. Choose a later target date." It then offers a later date that works, as one tap. When no date within 2 years works, it says only that you can't reach the weight with a daily goal above zero.

### Warnings

A warning appears beside the *Daily Goal* field and the recommendation when:

- the goal is below 1,200 kcal a day, or 1,500 when your profile's sex is male;
- the goal would change your weight faster than 1% of your body weight a week.

A warning says why the number is a concern. It never stops you saving or using a goal. When a later target date would clear a recommendation's warnings, the app offers the earliest such date within 2 years: "Change Target Date to May 30". That changes only the date. *Use This Goal* is still your choice.

## Fill in your profile

*Profile*, in *Settings* > *My Goals*, holds your birth date, sex and height. The app uses them to estimate your maintenance calories before it has enough history, and your sex sets the level of the low-goal warning. Enter them, or on iPhone and iPad choose *Fill from Apple Health*.

## See your progress

Progress shows in four places: *Settings* > *My Goals*, *Trends* (a dashed goal line on the weight chart, and a progress line), *Weight* (a progress header) and the Apple Watch's *Weight* screen. *Trends* words it like this:

- "Trend 79.6 kg · 2.4 kg to go · by Mar 12" with a target date.
- "Trend 79.6 kg · 2.4 kg to go · Projected Mar 12" without one.
- "Goal Reached · Trend 75.2 kg" once your trend weight is within 0.5 kg of the goal weight.

The other places say the same thing more briefly: the *Weight* header leaves out the trend weight, and *My Goals* writes a sentence ("2.4 kg to go from your trend weight of 79.6 kg").

Progress is measured from your trend weight, not your latest weigh-in. See [Weight and Trends](weight-and-trends.md#how-the-trend-weight-is-calculated).

## How it works

### Maintenance

Maintenance is the daily energy that keeps your weight steady. The recommendation and the projection both start from it.

- **From your history.** When at least 21 of the last 28 days have food logged, and your weigh-ins span at least 14 days, maintenance is your average intake, adjusted by the change in your trend weight.
- **From your profile.** Otherwise it is estimated from your profile, with the Mifflin-St Jeor formula for resting energy, times 1.2 for little exercise.

*My Goals* says which one it used: "Your maintenance is currently estimated to be about 2,090 calories a day, from your last 28 days." or "…from your profile."

### Limits

- The 7,700 kcal per kilogram figure is a common approximation. Your own results will differ.
- A projection assumes you eat exactly your daily goal every day.
- Maintenance from your profile assumes little exercise. Maintenance from your history is only as good as your logging.

## Related

- [Weight and Trends](weight-and-trends.md)
- [Connect Apple Health](apple-health.md)
- [Log food](log-food.md)
