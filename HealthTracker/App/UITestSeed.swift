import Foundation
import HealthCore
import HealthStore
import LabelScanning
import SwiftData
import SwiftUI

/// Sample data and appearance for UI tests and their screenshots. Honoured
/// only together with `AppStore.uiTestingArgument` (an in-memory store).
enum UITestSeed {
    /// `-seed-quick-logging YES`: everyday foods, yesterday's breakfast and
    /// lunch, and one favourite.
    static let quickLoggingArgument = "-seed-quick-logging"
    /// `-seed-duplicate-foods YES`: a library with likely duplicates. A
    /// hand-typed Dole juice that the stubbed scan matches, two Greek
    /// yogurts to merge (each logged once today), and a 2,000 kcal goal.
    static let duplicateFoodsArgument = "-seed-duplicate-foods"
    /// `-seed-empty-meals YES`: today's breakfast and lunch logged, and a
    /// dinner food to log into the empty Dinner. Both logged foods list
    /// protein; only the salad lists sodium, so sodium is "at least".
    static let emptyMealsArgument = "-seed-empty-meals"
    /// `-seed-drag-foods YES`: today's breakfast (Oatmeal), lunch (Turkey
    /// Sandwich, Apple and Iced Tea) and dinner (Salmon with Rice), and no
    /// snack, to drag foods between meals.
    static let dragFoodsArgument = "-seed-drag-foods"
    /// `-seed-log-day YES`: a 2,000 kcal goal from three days ago. Today:
    /// Breakfast 8:00, Lunch 12:00 (two foods), Snack 15:00 and Dinner
    /// 18:00, about 1,500 kcal, so some is left. Yesterday: Lunch and
    /// Dinner, over the goal. Five days ago (before the goal): one Lunch.
    static let logDayArgument = "-seed-log-day"
    /// `-seed-today-inspector YES`: today's breakfast (yogurt, oats, apple)
    /// and lunch (a bowl with a long name and a brand) for the Today
    /// inspector. Protein is listed by every food. Fibre isn't listed by
    /// the yogurt, so its total is "at least". Only the bowl lists sodium.
    static let todayInspectorArgument = "-seed-today-inspector"
    /// `-seed-today-goal 2000`: today's calorie goal, in kcal.
    static let todayGoalKey = "seed-today-goal"
    /// `-seed-today-active 350`: today's Active Energy, in kcal.
    static let todayActiveKey = "seed-today-active"
    /// `-seed-earlier-goal 2100`: a calorie goal, in kcal, that started a
    /// week ago, so a goal set today adds a Goal History row.
    static let earlierGoalKey = "seed-earlier-goal"
    /// `-seed-today-protein-goal 120`: a Protein Goal from today, in grams.
    static let todayProteinGoalKey = "seed-today-protein-goal"
    /// `-seed-today-sodium-limit 2300`: a Sodium Limit from today, in mg.
    static let todaySodiumLimitKey = "seed-today-sodium-limit"
    /// `-ui-appearance dark` (or `light`) forces the colour scheme.
    static let appearanceKey = "ui-appearance"
    /// `-ui-animations NO` turns off UIKit's animations (iOS only), against
    /// #288's stall. The UI tests' `launchApp` passes it for every iPhone
    /// launch unless the test passes `-ui-animations` itself; on iPad only
    /// the tests that ask get it (five iPad tests failed with them off).
    static let animationsKey = "ui-animations"

    /// Whether the test asked for UIKit's animations off.
    static var turnsOffUIKitAnimations: Bool {
        isUITesting && UserDefaults.standard.string(forKey: animationsKey) == "NO"
    }

    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains(AppStore.uiTestingArgument)
    }

    /// The forced colour scheme, or `nil` to follow the system. A view
    /// that reads it in its `body` re-renders when a UI test changes it.
    /// Apply it with `uiTestColorScheme()`.
    @MainActor
    static var colorScheme: ColorScheme? {
        UITestAppearance.shared.colorScheme
    }


    /// `-seed-recipes YES`: foods to cook with, a lentil soup logged for
    /// yesterday's dinner (with a dish photo and 4 stars), and a spice mix
    /// whose cumin was deleted.
    static let recipesArgument = "-seed-recipes"
    /// `-seed-stale-recipe YES`: overnight oats whose oats' amount no
    /// longer converts after the oats' label changed, and chia seeds.
    static let staleRecipeArgument = "-seed-stale-recipe"
    /// `-seed-deleted-food-meal YES`: yesterday's dinner of blueberries and
    /// homemade granola, whose food was deleted after logging, for Save as
    /// Recipe….
    static let deletedFoodMealArgument = "-seed-deleted-food-meal"

    /// `-seed-nested-recipe YES`: a taco soup that contains a taco
    /// seasoning recipe and lentils, to share a recipe that contains another.
    /// Stands alone, so Foods stays short.
    static let nestedRecipeArgument = "-seed-nested-recipe"

    /// `-seed-amounts YES`: oat crackers with a 30 g serving, a 500 g
    /// package and a 1 cup (60 g) size, sourdough with a "1 slice" serving
    /// and no weight, and a chicken chili with a 310 g serving and a 900 g
    /// package, logged today at lunch as 1 serving (stored as servings).
    static let amountsArgument = "-seed-amounts"

    @MainActor
    static func seedIfRequested(_ container: ModelContainer) {
        guard isUITesting else { return }
        let arguments = ProcessInfo.processInfo.arguments
        let context = container.mainContext
        if arguments.contains(recipesArgument) {
            seedRecipes(context)
        }
        if arguments.contains(nestedRecipeArgument) {
            seedNestedRecipe(context)
        }
        if arguments.contains(staleRecipeArgument) {
            seedStaleRecipe(context)
        }
        if arguments.contains(quickLoggingArgument) {
            seedQuickLogging(in: context)
        }
        if arguments.contains(deletedFoodMealArgument) {
            seedDeletedFoodMeal(in: context)
        }
        if arguments.contains(duplicateFoodsArgument) {
            seedDuplicateFoods(in: context)
        }
        if arguments.contains(emptyMealsArgument) {
            seedEmptyMeals(in: context)
        }
        if arguments.contains(dragFoodsArgument) {
            seedDragFoods(in: context)
        }
        if arguments.contains(logDayArgument) {
            seedLogDay(in: context)
        }
        if arguments.contains(todayInspectorArgument) {
            seedTodayInspector(in: context)
        }
        if arguments.contains(amountsArgument) {
            seedAmounts(in: context)
        }
        if arguments.contains(restaurantMenuArgument) {
            seedRestaurantMenu(in: context)
        }
        seedTodayFigures(in: context)
        try? context.save()
    }

    @MainActor
    private static func seedAmounts(in context: ModelContext) {
        let crackers = Food(
            name: "Oat crackers",
            labelBasis: .serving(ServingSize(name: "1 serving (30 g)", grams: 30, kind: .serving)),
            servingSizes: [
                ServingSize(name: "1 box (500 g)", grams: 500, kind: .package),
                ServingSize(name: "1 cup (60 g)", grams: 60),
            ],
            nutrients: NutrientValues([.energy: 130, .protein: 3, .totalCarbohydrate: 20, .totalFat: 4])
        )
        // No weight or volume, so it stays in slices.
        let sourdough = Food(
            name: "Sourdough toast",
            labelBasis: .serving(ServingSize(name: "1 slice")),
            nutrients: NutrientValues([.energy: 90, .protein: 3, .totalCarbohydrate: 17, .totalFat: 1])
        )
        let chili = Food(
            name: "Chicken chili",
            labelBasis: .serving(ServingSize(name: "1 bowl (310 g)", grams: 310, kind: .serving)),
            servingSizes: [ServingSize(name: "1 pot (900 g)", grams: 900, kind: .package)],
            nutrients: NutrientValues([.energy: 470, .protein: 34, .totalCarbohydrate: 18, .totalFat: 29])
        )
        for food in [crackers, sourdough, chili] { context.insert(food) }
        // UI tests run between 12:00 and 13:00, so Lunch is already past.
        meal(.lunch, hour: 12, day: LoggedDay.today.start(in: .current), in: context, [
            (chili, .servings(1, servingName: "1 bowl (310 g)")),
        ])
    }

    @MainActor
    private static func seedQuickLogging(in context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double? = nil, milliliters: Double? = nil, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams, milliliters: milliliters)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }

        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, [.energy: 150, .protein: 5, .totalCarbohydrate: 27, .totalFat: 2.5])
        let yogurt = food("Greek yogurt, plain 2%", serving: "¾ cup (175 g)", grams: 175, [.energy: 146, .protein: 17, .totalCarbohydrate: 7, .totalFat: 3.5])
        let banana = food("Banana", serving: "1 medium (118 g)", grams: 118, [.energy: 105, .protein: 1.3, .totalCarbohydrate: 27, .totalFat: 0.4])
        let bread = food("Whole wheat bread", serving: "1 slice (35 g)", grams: 35, [.energy: 90, .protein: 4, .totalCarbohydrate: 16, .totalFat: 1.2])
        let peanutButter = food("Natural peanut butter", serving: "2 tbsp (32 g)", grams: 32, [.energy: 190, .protein: 8, .totalCarbohydrate: 6, .totalFat: 16])
        let coffee = food("Coffee with 2% milk", serving: "1 mug (300 ml)", milliliters: 300, [.energy: 45, .protein: 3, .totalCarbohydrate: 4, .totalFat: 1.5])
        _ = food("Apple", serving: "1 medium (182 g)", grams: 182, [.energy: 95, .totalCarbohydrate: 25, .totalFat: 0.3])
        yogurt.isFavorite = true

        let yesterday = LoggedDay.today.adding(days: -1).start(in: .current)
        meal(.breakfast, hour: 7.75, day: yesterday, in: context, [
            (oats, .servings(1, servingName: "½ cup (40 g)")),
            (yogurt, .servings(1, servingName: "¾ cup (175 g)")),
            (banana, .servings(1, servingName: "1 medium (118 g)")),
        ])
        meal(.lunch, hour: 12.5, day: yesterday, in: context, [
            (bread, .servings(2, servingName: "1 slice (35 g)")),
            (peanutButter, .servings(1, servingName: "2 tbsp (32 g)")),
            (coffee, .servings(1, servingName: "1 mug (300 ml)")),
        ])
    }

    @MainActor
    private static func seedDeletedFoodMeal(in context: ModelContext) {
        let blueberries = Food(
            name: "Blueberries",
            labelBasis: .serving(ServingSize(name: "1 cup (148 g)", grams: 148)),
            nutrients: NutrientValues([.energy: 84, .protein: 1.1, .totalCarbohydrate: 21, .totalFat: 0.5])
        )
        let granola = Food(
            name: "Homemade granola",
            labelBasis: .serving(ServingSize(name: "½ cup (60 g)", grams: 60)),
            nutrients: NutrientValues([.energy: 270, .protein: 6, .totalCarbohydrate: 36, .totalFat: 12])
        )
        context.insert(blueberries)
        context.insert(granola)
        let yesterday = LoggedDay.today.adding(days: -1).start(in: .current)
        meal(.dinner, hour: 18.5, day: yesterday, in: context, [
            (granola, .servings(1, servingName: "½ cup (60 g)")),
            (blueberries, .servings(1, servingName: "1 cup (148 g)")),
        ])
        // The entry keeps its logged label, as after any food delete.
        RecipeStore.delete([granola], in: context)
    }

    @MainActor
    private static func seedDuplicateFoods(in context: ModelContext) {
        func food(_ name: String, brand: String? = nil, basis: LabelBasis, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(name: name, brand: brand, labelBasis: basis, nutrients: NutrientValues(nutrients))
            context.insert(food)
            return food
        }

        // Typed in by hand from the can, per 100 ml and without a brand. The
        // stubbed scan reads the same product per can, with the brand.
        let juice = food("Dole Pineapple Passion Mango Cocktail", basis: .per100Milliliters, [
            .energy: 44, .totalFat: 0, .totalCarbohydrate: 10.3, .totalSugars: 9.7, .protein: 0.1, .sodium: 3,
        ])
        let cheerios = food("Cheerios", brand: "General Mills", basis: .serving(ServingSize(name: "1 cup (27 g)", grams: 27)), [
            .energy: 100, .totalFat: 2, .totalCarbohydrate: 20, .totalSugars: 1, .protein: 3, .sodium: 140,
        ])
        _ = food("Honey Nut Cheerios", brand: "General Mills", basis: .serving(ServingSize(name: "¾ cup (29 g)", grams: 29)), [
            .energy: 110, .totalFat: 1.5, .totalCarbohydrate: 23, .totalSugars: 9, .protein: 2, .sodium: 150,
        ])
        // The same yogurt entered twice: once from the tub's label, once
        // per 100 g from a nutrition website.
        let plain = food("Plain Greek Yogurt", brand: "Oikos", basis: .serving(ServingSize(name: "¾ cup (175 g)", grams: 175)), [
            .energy: 130, .totalFat: 0, .totalCarbohydrate: 7, .totalSugars: 6, .protein: 23, .sodium: 65,
        ])
        let zero = food("Greek yogurt, plain 0%", basis: .per100Grams, [
            .energy: 59, .totalFat: 0.4, .totalCarbohydrate: 3.6, .totalSugars: 3.2, .protein: 10.3, .sodium: 36,
        ])

        // Today: 100 + 130 + 103 kcal, so 1,667 kcal of the 2,000 kcal goal
        // remain. The juice was yesterday's lunch.
        let today = LoggedDay.today.start(in: .current)
        meal(.breakfast, hour: 7.5, day: today, in: context, [
            (cheerios, .servings(1, servingName: "1 cup (27 g)")),
            (plain, .servings(1, servingName: "¾ cup (175 g)")),
        ])
        meal(.snack, hour: 15, day: today, in: context, [(zero, .grams(175))])
        meal(.lunch, hour: 12.5, day: LoggedDay.today.adding(days: -1).start(in: .current), in: context, [(juice, .milliliters(340))])
        _ = try? CalorieGoal.set(kilocalories: 2000, from: .today, in: context)
    }

    @MainActor
    private static func seedEmptyMeals(in context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }

        let yogurt = food("Greek Yogurt", serving: "¾ cup (175 g)", grams: 175, [.energy: 146, .protein: 17, .totalCarbohydrate: 7, .totalFat: 3.5])
        let salad = food("Chicken Caesar Salad", serving: "1 bowl (310 g)", grams: 310, [.energy: 470, .protein: 34, .totalCarbohydrate: 18, .totalFat: 29, .sodium: 1110])
        _ = food("Salmon with Rice", serving: "1 plate (400 g)", grams: 400, [.energy: 620, .protein: 38, .totalCarbohydrate: 62, .totalFat: 22])

        // UI tests run between 12:00 and 13:00, so both are already past.
        let today = LoggedDay.today.start(in: .current)
        meal(.breakfast, hour: 8, day: today, in: context, [(yogurt, .grams(175))])
        meal(.lunch, hour: 12, day: today, in: context, [(salad, .servings(1, servingName: "1 bowl (310 g)"))])
    }

    @MainActor
    private static func seedDragFoods(in context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> (Food, EntryAmount) {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return (food, .servings(1, servingName: serving))
        }

        let oatmeal = food("Oatmeal", serving: "1 bowl (250 g)", grams: 250, [.energy: 160, .protein: 6, .totalCarbohydrate: 28, .totalFat: 3])
        let sandwich = food("Turkey Sandwich", serving: "1 sandwich (220 g)", grams: 220, [.energy: 380, .protein: 24, .totalCarbohydrate: 40, .totalFat: 12])
        let apple = food("Apple", serving: "1 medium (182 g)", grams: 182, [.energy: 95, .totalCarbohydrate: 25, .totalFat: 0.3])
        let tea = food("Iced Tea", serving: "1 glass (355 ml)", grams: 355, [.energy: 70, .totalCarbohydrate: 18])
        let salmon = food("Salmon with Rice", serving: "1 plate (400 g)", grams: 400, [.energy: 620, .protein: 38, .totalCarbohydrate: 62, .totalFat: 22])

        // Dinner is later than the UI tests' 12:30, which is fine: the Log
        // doesn't mind a meal in the future. Snack stays empty.
        let today = LoggedDay.today.start(in: .current)
        meal(.breakfast, hour: 8, day: today, in: context, [oatmeal])
        meal(.lunch, hour: 12, day: today, in: context, [sandwich, apple, tea])
        meal(.dinner, hour: 18.5, day: today, in: context, [salmon])
    }

    @MainActor
    private static func seedLogDay(in context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> (Food, EntryAmount) {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return (food, .servings(1, servingName: serving))
        }

        let oatmeal = food("Oatmeal", serving: "1 bowl (250 g)", grams: 250, [.energy: 160, .protein: 6, .totalCarbohydrate: 28, .totalFat: 3])
        let sandwich = food("Turkey Sandwich", serving: "1 sandwich (220 g)", grams: 220, [.energy: 380, .protein: 24, .totalCarbohydrate: 40, .totalFat: 12])
        let yogurt = food("Greek Yogurt", serving: "¾ cup (175 g)", grams: 175, [.energy: 146, .protein: 17, .totalCarbohydrate: 7, .totalFat: 3.5])
        let apple = food("Apple", serving: "1 medium (182 g)", grams: 182, [.energy: 95, .totalCarbohydrate: 25, .totalFat: 0.3])
        let salmon = food("Salmon with Rice", serving: "1 plate (400 g)", grams: 400, [.energy: 620, .protein: 38, .totalCarbohydrate: 62, .totalFat: 22])
        let pasta = food("Lasagna", serving: "1 large plate (500 g)", grams: 500, [.energy: 1650, .protein: 60, .totalCarbohydrate: 120, .totalFat: 70])

        let threeDaysAgo = LoggedDay.today.adding(days: -3)
        _ = try? CalorieGoal.set(kilocalories: 2000, from: threeDaysAgo, in: context)

        let today = LoggedDay.today.start(in: .current)
        meal(.breakfast, hour: 8, day: today, in: context, [oatmeal])
        meal(.lunch, hour: 12, day: today, in: context, [sandwich, yogurt])
        meal(.snack, hour: 15, day: today, in: context, [apple])
        meal(.dinner, hour: 18, day: today, in: context, [salmon])

        let yesterday = LoggedDay.today.adding(days: -1).start(in: .current)
        meal(.lunch, hour: 12, day: yesterday, in: context, [sandwich])
        meal(.dinner, hour: 18.5, day: yesterday, in: context, [pasta, yogurt])

        let fiveDaysAgo = LoggedDay.today.adding(days: -5).start(in: .current)
        meal(.lunch, hour: 12.5, day: fiveDaysAgo, in: context, [sandwich, apple])
    }

    @MainActor
    private static func seedTodayInspector(in context: ModelContext) {
        func food(_ name: String, brand: String? = nil, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                brand: brand,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }

        let yogurt = food("Greek yogurt, plain 2%", serving: "¾ cup (175 g)", grams: 175, [.energy: 146, .protein: 17, .totalCarbohydrate: 7, .totalFat: 3.5])
        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, [.energy: 150, .protein: 5, .totalCarbohydrate: 27, .dietaryFiber: 4, .totalFat: 2.5])
        let apple = food("Apple", serving: "1 medium (182 g)", grams: 182, [.energy: 95, .protein: 0.5, .totalCarbohydrate: 25, .dietaryFiber: 4.4, .totalFat: 0.3])
        let bowl = food(
            "Grilled chicken, quinoa and roasted vegetable power bowl with lemon tahini dressing",
            brand: "Sunrise Kitchen",
            serving: "1 bowl (420 g)", grams: 420,
            [.energy: 610, .protein: 42, .totalCarbohydrate: 58, .dietaryFiber: 9, .totalFat: 24, .sodium: 640]
        )

        // UI tests run between 12:00 and 13:00, so both are already past.
        let today = LoggedDay.today.start(in: .current)
        meal(.breakfast, hour: 8, day: today, in: context, [
            (yogurt, .servings(1, servingName: "¾ cup (175 g)")),
            (oats, .servings(1, servingName: "½ cup (40 g)")),
            (apple, .servings(1, servingName: "1 medium (182 g)")),
        ])
        meal(.lunch, hour: 12, day: today, in: context, [(bowl, .servings(1, servingName: "1 bowl (420 g)"))])
    }

    /// Today's goals and Active Energy, when their launch arguments are
    /// given, through the helpers the app writes them with.
    @MainActor
    private static func seedTodayFigures(in context: ModelContext) {
        let defaults = UserDefaults.standard
        if let goal = defaults.string(forKey: earlierGoalKey).flatMap(Double.init) {
            let weekAgo = LoggedDay(date: .now.addingTimeInterval(-7 * 24 * 60 * 60), timeZone: .current)
            _ = try? CalorieGoal.set(kilocalories: goal, from: weekAgo, in: context)
        }
        if let goal = defaults.string(forKey: todayGoalKey).flatMap(Double.init) {
            _ = try? CalorieGoal.set(kilocalories: goal, from: .today, in: context)
        }
        if let grams = defaults.string(forKey: todayProteinGoalKey).flatMap(Double.init) {
            _ = try? NutrientGoal.set(.protein, amount: grams, from: .today, in: context)
        }
        if let milligrams = defaults.string(forKey: todaySodiumLimitKey).flatMap(Double.init) {
            _ = try? NutrientGoal.set(.sodium, amount: milligrams, from: .today, in: context)
        }
        if let active = defaults.string(forKey: todayActiveKey).flatMap(Double.init) {
            _ = try? DailyActivityStore.upsert(day: .today, timeZone: .current, activeKilocalories: active, in: context)
        }
    }

    /// A meal `hour` hours into `day`, its entries a minute apart.
    @MainActor
    private static func meal(_ type: MealType, hour: Double, day: Date, in context: ModelContext, _ items: [(Food, EntryAmount)]) {
        let meal = Meal(timestamp: day.addingTimeInterval(hour * 3600), timeZone: .current, mealType: type)
        context.insert(meal)
        for (index, (food, amount)) in items.enumerated() {
            guard let entry = try? FoodEntry.make(food: food, amount: amount) else { continue }
            context.insert(entry)
            entry.meal = meal
            entry.createdAt = meal.timestamp.addingTimeInterval(Double(index) * 60)
        }
    }

    /// Recipes are saved through `RecipeStore`, as the app saves them.
    @MainActor
    private static func seedRecipes(_ context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }
        func ingredient(_ food: Food, _ count: Double = 1) -> RecipeIngredientDraft {
            guard case .serving(let serving) = food.labelBasis else { return RecipeIngredientDraft(food: food, amount: .grams(100 * count)) }
            return RecipeIngredientDraft(food: food, amount: .servings(count, servingName: serving.name))
        }

        let lentils = food("Lentils, cooked", serving: "1 cup (200 g)", grams: 200, [.energy: 230, .protein: 18, .totalCarbohydrate: 40, .dietaryFiber: 15.6, .totalFat: 0.8])
        // The tomatoes' label doesn't state fat, so recipes with them show
        // fat as incomplete.
        let tomatoes = food("Crushed tomatoes", serving: "½ cup (125 g)", grams: 125, [.energy: 50, .protein: 2, .totalCarbohydrate: 10, .dietaryFiber: 2])
        _ = food("Spaghetti, cooked", serving: "1 cup (140 g)", grams: 140, [.energy: 220, .protein: 8, .totalCarbohydrate: 43, .dietaryFiber: 2.5, .totalFat: 1.3])
        let oil = food("Olive oil", serving: "1 tbsp (14 g)", grams: 14, [.energy: 120, .totalFat: 14])
        let chili = food("Chili powder", serving: "1 tsp (2.7 g)", grams: 2.7, [.energy: 8, .totalCarbohydrate: 1.4, .dietaryFiber: 0.9, .totalFat: 0.4])
        let cumin = food("Ground cumin", serving: "1 tsp (2 g)", grams: 2, [.energy: 8, .totalCarbohydrate: 0.9, .totalFat: 0.5])

        let soup = try? RecipeStore.save(
            nil, name: "Tomato lentil soup", servings: 3, cookedWeightGrams: 900,
            photo: SampleDishPhoto.make().flatMap { LabelImage.thumbnailJPEG(from: $0) }, rating: 4, ingredients: [ingredient(lentils), ingredient(tomatoes, 2), ingredient(oil)],
            method: "Heat the oil in a pot over medium heat.\n\nAdd the tomatoes and lentils with 2 cups of water, and simmer for 20 minutes.\n\nSeason to taste and serve.",
            sourceURL: "https://example.com/tomato-lentil-soup", in: context
        )
        _ = try? RecipeStore.save(
            nil, name: "Taco seasoning", servings: 6, cookedWeightGrams: nil,
            photo: nil, rating: nil, ingredients: [ingredient(chili, 2), ingredient(cumin)], in: context
        )
        // The seasoning keeps the cumin as a deleted ingredient.
        RecipeStore.delete([cumin], in: context)

        if let soup, let entry = try? FoodEntry.make(food: soup, amount: .servings(1, servingName: RecipeCalculator.servingName)) {
            let yesterday = LoggedDay.today.adding(days: -1).start(in: .current)
            let dinner = Meal(timestamp: yesterday.addingTimeInterval(18.5 * 3600), timeZone: .current, mealType: .dinner)
            context.insert(dinner)
            context.insert(entry)
            entry.meal = dinner
            entry.createdAt = dinner.timestamp
        }
        try? context.save()
    }

    /// Taco soup (4 servings) holds 2 cups of lentils and a serving of the
    /// taco seasoning recipe (2 tsp of chili powder over 6 servings).
    @MainActor
    private static func seedNestedRecipe(_ context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }
        let lentils = food("Lentils, cooked", serving: "1 cup (200 g)", grams: 200, [.energy: 230, .protein: 18, .totalCarbohydrate: 40, .dietaryFiber: 15.6, .totalFat: 0.8])
        let chili = food("Chili powder", serving: "1 tsp (2.7 g)", grams: 2.7, [.energy: 8, .totalCarbohydrate: 1.4, .dietaryFiber: 0.9, .totalFat: 0.4])
        let seasoning = try? RecipeStore.save(
            nil, name: "Taco seasoning", servings: 6, cookedWeightGrams: nil,
            photo: nil, rating: nil,
            ingredients: [RecipeIngredientDraft(food: chili, amount: .servings(2, servingName: "1 tsp (2.7 g)"))], in: context
        )
        guard let seasoning else { return }
        _ = try? RecipeStore.save(
            nil, name: "Taco soup", servings: 4, cookedWeightGrams: nil,
            photo: nil, rating: nil,
            ingredients: [
                RecipeIngredientDraft(food: lentils, amount: .servings(2, servingName: "1 cup (200 g)")),
                RecipeIngredientDraft(food: seasoning, amount: .servings(1, servingName: RecipeCalculator.servingName)),
            ], in: context
        )
        try? context.save()
    }

    @MainActor
    private static func seedStaleRecipe(_ context: ModelContext) {
        func food(_ name: String, serving: String, grams: Double, _ nutrients: [Nutrient: Double]) -> Food {
            let food = Food(
                name: name,
                labelBasis: .serving(ServingSize(name: serving, grams: grams)),
                nutrients: NutrientValues(nutrients)
            )
            context.insert(food)
            return food
        }
        // Overnight oats uses 80 g of oats. The oats' label is then
        // re-entered from a box of single packets with no weight stated,
        // so 80 g no longer converts: the recipe keeps the oats' old
        // values and Foods flags it.
        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, [.energy: 150, .protein: 5, .totalCarbohydrate: 27, .dietaryFiber: 4, .totalFat: 2.5])
        let chia = food("Chia seeds", serving: "1 tbsp (12 g)", grams: 12, [.energy: 58, .protein: 2, .totalCarbohydrate: 5, .dietaryFiber: 4, .totalFat: 3.7])
        _ = try? RecipeStore.save(
            nil, name: "Overnight oats", servings: 2, cookedWeightGrams: nil,
            photo: nil, rating: nil, ingredients: [RecipeIngredientDraft(food: oats, amount: .grams(80)), RecipeIngredientDraft(food: chia, amount: .grams(24))],
            in: context
        )
        oats.labelBasis = .serving(ServingSize(name: "1 packet"))
        oats.nutrients = NutrientValues([.energy: 160, .protein: 6, .totalCarbohydrate: 28, .dietaryFiber: 4, .totalFat: 3])
        RecipeStore.foodDidChange(oats, in: context)
        try? context.save()
    }
}
