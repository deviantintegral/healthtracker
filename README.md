# HealthTracker

HealthTracker is a food, calorie and weight tracker for iPhone, iPad and Mac, with a small Apple Watch companion.

Your data stays on your devices, and in your own iCloud account if sync is on. There is no account to create, no server, and nothing to subscribe to. HealthTracker is free software under the GPL.

**Status:** HealthTracker is in development and isn't on the App Store. It needs iOS 27, macOS 27 and watchOS 26. Test builds go to a small group through TestFlight, and anyone can [build it from source](docs/development.md).

## What it does

- **Log what you eat.** Log a food into a meal in a few taps, log a favourite in one, or type in calories when there is no label. [Log food](docs/guide/log-food.md)
- **Scan packaged food.** Scan a barcode, or photograph the label and let your device read it. You review every value before it is saved. [Scan a food](docs/guide/scan-food.md)
- **Search 22,000 foods offline.** A catalogue from Health Canada, the USDA and UK data ships inside the app. [Foods and Reference Foods](docs/guide/foods.md)
- **Build recipes.** Combine foods into a dish, import one from a web page or a cookbook photo, and share it as a file. [Recipes](docs/guide/recipes.md)
- **Import a restaurant's menu.** Give the app a restaurant's nutrition PDF or link, then search its foods and log them. [Restaurant menus](docs/guide/restaurant-menus.md)
- **Set goals.** Set a daily calorie goal, or a goal weight and let the app suggest one. [Calories and goals](docs/guide/goals.md)
- **See trends.** Chart your weight, calories and macros. [Weight and Trends](docs/guide/weight-and-trends.md)
- **Glance at a widget.** See today's calories on your Home Screen, Lock Screen or Mac desktop. [Widgets](docs/guide/widgets.md)
- **Work with Apple Health, Siri and Apple Watch.** [Apple Health](docs/guide/apple-health.md), [Siri and Shortcuts](docs/guide/siri.md), [Apple Watch](docs/guide/apple-watch.md)
- **Keep your data yours.** Back up everything to one file in an open, documented format. [Back up and restore](docs/guide/backup.md)

On the Mac it is a Mac app, with menu commands, keyboard shortcuts, undo and multiple windows.

## What it doesn't do

- **It doesn't guess.** HealthTracker never estimates the calories in a photo of your plate or a food it doesn't know. Scanning reads what the label prints, and Siri logs only foods you already have or calories you state yourself.
- **It has no server.** Food and barcode lookups use data inside the app. Apart from iCloud sync, the app downloads only the recipe pages and restaurant menus whose links you give it.
- **It isn't medical advice.** Goal figures are estimates.

Some features haven't been tested on real devices yet. Where that is so, the feature's guide page says it under *Limits*.

## Documentation

Start with [A tour of the app](docs/guide/tour.md). The [documentation index](docs/README.md) lists every page.

| If you want to… | Read |
| --- | --- |
| Use the app | [The user guide](docs/README.md#using-healthtracker) |
| Build and run it | [Set up a development environment](docs/development.md) |
| Read your own backup file | [Backup format](docs/backup-format.md) |
| Know where the food data comes from | [Data sources and licences](docs/data-sources.md) |
| See what changed | [Changelog](CHANGELOG.md) |

## For developers and coding agents

HealthTracker is a SwiftUI app. Its logic lives in `Packages/HealthCore`, a Swift package with no Apple-only imports, so it builds and tests on Linux. Everything else needs a Mac.

```sh
# Linux or Mac: test the logic
cd Packages/HealthCore && swift test

# Mac: generate the Xcode project, then open it
brew install xcodegen
xcodegen generate
open HealthTracker.xcodeproj
```

| Read | For |
| --- | --- |
| [Set up a development environment](docs/development.md) | Building, running and testing, on Linux and on a Mac |
| [Architecture](docs/architecture.md) | What each package owns, and the data model |
| [`AGENTS.md`](AGENTS.md) | The rules a change must follow. Coding agents read this first. |
| [Continuous integration](docs/ci.md) | What CI runs on a pull request |
| [Writing guide](docs/writing-guide.md) | How these docs are written |

Every change goes through a pull request with a [Conventional Commits](https://www.conventionalcommits.org/) title. `AGENTS.md` has the details.

## Data sources

The Reference Foods come from the Canadian Nutrient File, USDA FoodData Central and the UK's CoFID. The barcode data comes from Open Food Facts and USDA FoodData Central. Each keeps its own licence, separate from the app's. No source endorses the app. See [Data sources and licences](docs/data-sources.md).

## License

Copyright (C) 2026 Andrew Berry and HealthTracker contributors.

HealthTracker is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [`LICENSE`](LICENSE).

It includes an additional permission under GPLv3 section 7 that allows distribution through app stores such as the Apple App Store, as long as the full source stays freely available under the same terms. See [`LICENSE-EXCEPTION.md`](LICENSE-EXCEPTION.md). Contributions are accepted under the same license and exception.

HealthTracker is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.

The app icon is temporary. It is an original drawing under the same licence: see its [README](HealthTracker/Resources/AppIcon/README.md).
