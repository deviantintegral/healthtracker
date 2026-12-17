import AppIntents
import HealthIntents

/// Phrases that work in Siri, Shortcuts and Spotlight before Siri has
/// learned the app. Every phrase names the app.
struct HealthShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogFoodIntent(),
            phrases: [
                "Log food in \(.applicationName)",
                "Log a meal in \(.applicationName)",
                "Add food to \(.applicationName)",
            ],
            shortTitle: "Log Food",
            systemImageName: "fork.knife"
        )
        AppShortcut(
            intent: LogQuickCaloriesIntent(),
            phrases: [
                "Log quick calories in \(.applicationName)",
            ],
            shortTitle: "Quick Calories",
            systemImageName: "flame"
        )
        AppShortcut(
            intent: LogWeightIntent(),
            phrases: [
                "Log my weight in \(.applicationName)",
                "Record my weight in \(.applicationName)",
            ],
            shortTitle: "Log Weight",
            systemImageName: "figure.arms.open"
        )
        AppShortcut(
            intent: AskCaloriesLeftIntent(),
            phrases: [
                "How many calories do I have left in \(.applicationName)",
                "Calories left in \(.applicationName)",
            ],
            shortTitle: "Calories Left",
            systemImageName: "flame"
        )
        AppShortcut(
            intent: AskDayLogIntent(),
            phrases: [
                "What did I eat in \(.applicationName)",
                "What have I logged in \(.applicationName)",
            ],
            shortTitle: "What I Ate",
            systemImageName: "list.bullet.rectangle"
        )
    }
}
