# HealthTracker documentation

Start here to find a page. The docs come in two parts: a guide for people who use the app, and pages for people who work on it.

## Using HealthTracker

Start with the tour, then go to whatever you want to do.

| Page | Read it to |
| --- | --- |
| [A tour of the app](guide/tour.md) | Learn the five sections, undo, the inspector and units |
| [Log food](guide/log-food.md) | Log a meal, log faster, and move or change what you logged |
| [Foods and Reference Foods](guide/foods.md) | Add your own foods, search the bundled catalogue, and merge duplicates |
| [Scan a food](guide/scan-food.md) | Add a packaged food from its barcode or a photo of its label |
| [Recipes](guide/recipes.md) | Build, import, log and share recipes |
| [Restaurant menus](guide/restaurant-menus.md) | Import a restaurant's nutrition PDF or page, and log its foods |
| [Calories and goals](guide/goals.md) | Understand *Calories Remaining*, and set a daily goal and a weight goal |
| [Weight and Trends](guide/weight-and-trends.md) | Log your weight and read the charts |
| [Connect Apple Health](guide/apple-health.md) | Sync activity, weight and food with Apple Health |
| [Widgets](guide/widgets.md) | See today's calories on the Home Screen, Lock Screen or Mac desktop |
| [Use the Apple Watch app](guide/apple-watch.md) | See your day and log from your wrist |
| [Siri and Shortcuts](guide/siri.md) | Log and ask by voice |
| [Reminders](guide/reminders.md) | Get a daily nudge to log a meal or your weight |
| [Back up and restore](guide/backup.md) | Save your data to a file, export a spreadsheet, restore, or start over |
| [iCloud sync](guide/icloud.md) | Know what syncs, what the status means, and what Apple can read |
| [Welcome, tips and What's New](guide/welcome.md) | See the welcome or the tips again |

## Working on HealthTracker

Read these three first.

| Page | Read it to |
| --- | --- |
| [Set up a development environment](development.md) | Build, run and test the app on Linux or a Mac |
| [Architecture](architecture.md) | Learn what each package owns and how data is stored |
| [`AGENTS.md`](../AGENTS.md) | Follow the rules a change must keep. Written for coding agents, and useful to people. |

Then the page for the area you are changing.

| Page | Read it to |
| --- | --- |
| [Continuous integration](ci.md) | Know what CI runs, and why it failed |
| [UI tests](ui-tests.md) | Write a UI test, and understand which tests a run chooses |
| [Mac VMs](mac-vm.md) | Build and test Apple code from a Linux machine |
| [Test on real devices](device-testing.md) | Run every check that needs a real iPhone, iPad, Mac or Apple Watch, in one pass |
| [Releases](releases.md) | Cut a release and word its notes |
| [TestFlight](testflight.md) | Set up signing and upload builds |
| [iCloud sync for developers](icloud-sync.md) | Turn sync on, and change the schema safely |
| [Apple Health sync](health-sync.md) | Understand the sync engine |
| [Label scanning and barcodes](label-scanning.md) | Understand how a label is read and checked |
| [Restaurant menus for developers](restaurant-menus.md) | Understand how a menu is read, and measure it on real files |
| [Regenerate the bundled data](regenerate-data.md) | Rebuild the Reference Foods and barcode files |
| [UI text rules](ui-text.md) | Word anything the app shows or says |
| [Writing guide](writing-guide.md) | Write or review these docs |

## Reference

| Page | What it holds |
| --- | --- |
| [Backup format](backup-format.md) | The `.htbackup` and `.htrecipe` file formats, and the CSV export |
| [Data sources and licences](data-sources.md) | Where the bundled food and barcode data comes from |
| [Changelog](../CHANGELOG.md) | What changed in each release |
