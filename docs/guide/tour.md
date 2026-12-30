# A tour of the app

HealthTracker has five sections, and they are the same on iPhone, iPad and Mac. This page says what each one is for, and how undo, the inspector and units work everywhere.

## The five sections

| Section | What it is for | More |
| --- | --- | --- |
| *Today* | Calories left today, today's meals and today's nutrients | [Calories and goals](goals.md) |
| *Log* | The meals of any day, and where you log food | [Log food](log-food.md) |
| *Foods* | Your own foods and recipes, saved restaurant menus, and the bundled Reference Foods | [Foods and Reference Foods](foods.md) |
| *Weight* | Your weigh-ins and progress to your goal weight | [Weight and Trends](weight-and-trends.md) |
| *Trends* | Charts of weight, calories and macros | [Weight and Trends](weight-and-trends.md) |

On iPhone the sections are tabs. On iPad they are a sidebar. *Settings* is the button at the leading edge of the bar on *Today*.

On the Mac the sections are a sidebar in each window. *View* has a command for each (⌘1 to ⌘5), *File* has *New Food* (⌃⌘N) and *Log Weight…* (⌃⌘W), and *Settings* is its own window (⌘,). You can open several windows. Each one remembers its section and whether its sidebar and inspector are showing.

## The inspector on the Mac and iPad

On the Mac, and on iPad when the window is wide enough, each section has an inspector column on the right. Show or hide it with *View* > *Show Inspector* (⌃⌘I) or the toolbar button. It does on those devices what a sheet does on iPhone:

- **Log:** edit the selected food's meal, date and amount, or the selected meal's time, type and note. Each change is one undo step.
- **Foods:** see the selected food's details: its servings and nutrients, a recipe's photo, ingredients, method and source, a food's notes, or a Reference Food's portions. *Log…* logs it to today, and *Edit…* opens its editor. On iPhone, tapping a food opens the same details.
- **Weight:** edit the selected weight. A weight from Apple Health is read-only.
- **Today:** select a row or a figure to see where its number came from: the foods behind a nutrient (and, for protein or sodium, its goal), the sum behind *Calories Remaining*, the source of *Active Energy*, and since when the *Daily Goal* applies. Select a food or meal in today's log to edit it, as in the Log.
- **Trends:** see a day's calories, nutrients and weight, or a week's or month's averages.

## Undo

Changes you make in the app can be undone.

- **On the Mac,** use *Edit* > *Undo* (⌘Z) and *Redo*. Each window has its own undo history.
- **On iPhone and iPad,** a banner at the bottom offers *Undo* after every delete and every edit that loses something: "Deleted Rolled oats", "Deleted Breakfast", "Merged 2 Foods into Oikos Yogurt", "Cleared Weight Goal".

The banner goes after 5 seconds, when you swipe it down, or when you leave the screen. It also goes as soon as anything else changes, so its *Undo* only ever undoes the change it names. With VoiceOver or Switch Control on, it has no timer and stays until you dismiss it.

A few changes can't be undone this way:

- A restore or a Fresh Start. Use *Restore Previous Data* instead. See [Back up and restore](backup.md).
- What Siri or the Apple Watch logs. Ask Siri to change it, use the watch's own *Undo*, or fix it in the app.

## When the app asks first

- **Deleting a food that is in use.** If a recipe contains the food, or you have logged it, the app says how many recipes and logs use it before it deletes. See [Foods and Reference Foods](foods.md#delete-a-food).
- **Deleting a meal.** The app asks, because the meal's foods go with it.
- **Closing a form with unsaved changes.** The food form, the recipe editor, a scan's review, recipe import and restaurant menu import ask *Discard Changes* or *Keep Editing* before *Cancel* (or Escape on the Mac) throws your changes away. You can't swipe such a form away while it has changes. A form you haven't touched closes at once.

## Units

*Settings* > *Units* sets how weight (kg or lb) and energy (kcal or kJ) are shown. The defaults follow your region: lb in the United States, kJ in Australia and New Zealand.

The app stores kilograms and kilocalories whatever you choose, so you can switch at any time without changing your data. With iCloud sync on, the two units follow you to your other devices.

## Related

- [Log food](log-food.md)
- [Calories and goals](goals.md)
- [Welcome, tips and What's New](welcome.md)
