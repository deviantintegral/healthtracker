import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct QuickLoggingTests {
    private let context: ModelContext
    private let toronto = TimeZone(identifier: "America/Toronto")!
    /// 10:00 in Toronto on 10 March 2026.
    private let now = try! Date("2026-03-10T14:00:00Z", strategy: .iso8601)
    private var today: LoggedDay { LoggedDay(year: 2026, month: 3, day: 10) }
    private var yesterday: LoggedDay { LoggedDay(year: 2026, month: 3, day: 9) }

    init() throws {
        context = ModelContext(try HealthStoreContainer.make(.inMemory))
    }

    private func food(_ name: String, serving: String = "1 serving", grams: Double? = nil, kcal: Double) -> Food {
        let food = Food(name: name, labelBasis: .serving(ServingSize(name: serving, grams: grams)), nutrients: NutrientValues([.energy: kcal]))
        context.insert(food)
        return food
    }

    /// A meal at a Toronto local time on `day`, with one entry per food.
    @discardableResult
    private func meal(_ type: MealType, on day: LoggedDay, hour: Int, _ items: [(Food, EntryAmount)]) throws -> Meal {
        let meal = Meal(timestamp: day.start(in: toronto).addingTimeInterval(Double(hour) * 3600), timeZone: toronto, mealType: type)
        context.insert(meal)
        for (offset, (food, amount)) in items.enumerated() {
            let entry = try FoodEntry.make(food: food, amount: amount)
            context.insert(entry)
            entry.meal = meal
            entry.createdAt = meal.timestamp.addingTimeInterval(Double(offset))
        }
        return meal
    }

    private func meals(on day: LoggedDay) throws -> [Meal] {
        try Meal.on(day, in: context)
    }

    /// Runs `body` through `ModelContext.edit`, as the app does, in one undo
    /// group. Tests have no run loop to close event groups, so the group is
    /// opened and closed by hand.
    private func undoably(_ body: () throws -> Void) throws -> UndoManager {
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        undoManager.beginUndoGrouping()
        defer { undoManager.endUndoGrouping() }
        try context.edit(undoManager: undoManager, body)
        return undoManager
    }

    /// Counts in the store, read through a new context.
    private func stored<M: PersistentModel>(_ type: M.Type) throws -> Int {
        try ModelContext(context.container).fetchCount(FetchDescriptor<M>())
    }

    @Test func searchRanksOwnFoodsByNameThenFavouriteThenRecency() throws {
        _ = food("Chocolate milk", kcal: 160)
        _ = food("Milk", kcal: 130)
        let oat = food("Oat milk", kcal: 120)
        _ = food("Milk, skim", kcal: 90)
        let whole = food("Milk, whole", kcal: 150)
        let shake = food("Milkshake", kcal: 300)
        _ = food("Bread", kcal: 90)
        try meal(.breakfast, on: yesterday, hour: 8, [(oat, .servings(1, servingName: "1 serving")), (whole, .servings(1, servingName: "1 serving"))])
        try meal(.lunch, on: yesterday, hour: 12, [(oat, .servings(1, servingName: "1 serving"))])
        shake.isFavorite = true
        try context.save()

        let foods = try context.fetch(Food.byName)
        let history = try context.fetch(FoodEntry.recentHistory)
        // The whole name; names starting with it (the favourite, the one
        // logged, then by name); then names with the word elsewhere, the
        // most recently logged first.
        #expect(Food.search(foods, for: "milk", history: history).map(\.name) == ["Milk", "Milkshake", "Milk, whole", "Milk, skim", "Oat milk", "Chocolate milk"])
        // The same foods `matches(_:)` finds.
        #expect(Set(Food.search(foods, for: "milk", history: history).map(\.name)) == Set(foods.filter { $0.matches("milk") }.map(\.name)))
        #expect(Food.search(foods, for: " ", history: history).map(\.name) == foods.map(\.name))
    }

    @Test func recentsAndFavourites() throws {
        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, kcal: 150)
        let yogurt = food("Greek yogurt", kcal: 146)
        let bread = food("Whole wheat bread", serving: "1 slice", kcal: 90)
        let gone = food("Old cereal", kcal: 120)
        try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "½ cup (40 g)")), (gone, .servings(1, servingName: "1 serving"))])
        try meal(.lunch, on: yesterday, hour: 12, [(bread, .servings(2, servingName: "1 slice"))])
        try meal(.snack, on: yesterday, hour: 15, [(oats, .grams(60))])
        context.delete(gone)
        yogurt.isFavorite = true
        try context.save()

        let recents = try Food.recents(in: context)
        #expect(recents.map(\.food.name) == ["Rolled oats", "Whole wheat bread"])
        #expect(recents.map(\.lastAmount) == [.grams(60), .servings(2, servingName: "1 slice")])
        #expect(try Food.recents(in: context, limit: 1).map(\.food.name) == ["Rolled oats"])
        #expect(try context.fetch(Food.favorites).map(\.name) == ["Greek yogurt"])

        #expect(oats.lastLoggedAmount == .grams(60))
        #expect(oats.suggestedAmount == .grams(60))
        #expect(yogurt.lastLoggedAmount == nil)
        // The serving was renamed, so the last amount no longer prefills.
        bread.labelBasis = .serving(ServingSize(name: "1 thin slice"))
        #expect(bread.lastLoggedAmount == .servings(2, servingName: "1 slice"))
        #expect(bread.suggestedAmount == .servings(1, servingName: "1 thin slice"))
        // Never logged: there is still a default.
        #expect(yogurt.suggestedAmount != nil)
    }

    @Test func relogUsesTheCurrentLabelOrFallsBackToTheSnapshot() throws {
        let bread = food("Whole wheat bread", serving: "1 slice", grams: 35, kcal: 90)
        let oldMeal = try meal(.lunch, on: yesterday, hour: 12, [(bread, .servings(2, servingName: "1 slice"))])
        let source = try #require(oldMeal.entries?.first)

        // The label was corrected: the re-logged entry picks it up.
        bread.nutrients = NutrientValues([.energy: 100])
        let fresh = FoodEntry.relog(source, createdAt: now)
        #expect(fresh.nutrients[.energy] == 200)
        #expect(fresh.food === bread)
        #expect(fresh.syncID != source.syncID)
        #expect(fresh.healthSyncVersion == 1)
        #expect(fresh.createdAt == now)
        #expect(fresh.meal == nil)

        // The serving no longer exists: the old snapshot is used, still
        // linked to the food.
        bread.labelBasis = .per100Grams
        let fallback = FoodEntry.relog(source)
        #expect(fallback.nutrients[.energy] == 180)
        #expect(fallback.amount == .servings(2, servingName: "1 slice"))
        #expect(fallback.food === bread)

        // The food was deleted: the old snapshot, unlinked.
        context.delete(bread)
        try context.save()
        let orphan = FoodEntry.relog(source)
        #expect(orphan.food == nil)
        #expect(orphan.name == "Whole wheat bread")
        #expect(orphan.nutrients[.energy] == 180)
    }

    @Test func logMealAgainCreatesTodaysMealThenReusesIt() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let breakfast = try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (banana, .servings(1, servingName: "1 serving"))])
        try context.save()

        let created = try #require(try breakfast.logAgain(now: now, timeZone: toronto, in: context))
        #expect(created.mealType == .breakfast)
        #expect(created.timestamp == now)
        #expect(created.loggedDay == today)
        #expect(created.sortedEntries.map(\.name) == ["Rolled oats", "Banana"])
        #expect(created.nutrients == breakfast.nutrients)

        // A second time goes into the same breakfast.
        let reused = try breakfast.logAgain(now: now.addingTimeInterval(60), timeZone: toronto, in: context)
        #expect(reused === created)
        #expect(try meals(on: today).count == 1)
        #expect(created.entries?.count == 4)

        // Today's meals can't be logged again as a whole.
        #expect(!created.canLogAgain(now: now, timeZone: toronto))
        #expect(try created.logAgain(now: now, timeZone: toronto, in: context) == nil)
        #expect(breakfast.entries?.count == 2)
    }

    @Test func todaysMealOfATypeIsTheLatestOrNone() throws {
        try meal(.lunch, on: yesterday, hour: 15, [])
        try meal(.lunch, on: today, hour: 11, [])
        let lateLunch = try meal(.lunch, on: today, hour: 13, [])
        try meal(.dinner, on: today, hour: 14, [])
        try context.save()

        #expect(try Meal.todaysMeal(ofType: .lunch, now: now, timeZone: toronto, in: context) === lateLunch)
        #expect(try Meal.todaysMeal(ofType: .breakfast, now: now, timeZone: toronto, in: context) == nil)
    }

    @Test func logEntriesAgainUsesTodaysMealOrTheEntrysOwnOnToday() throws {
        let coffee = food("Coffee with milk", kcal: 40)
        let bread = food("Whole wheat bread", kcal: 90)
        let lunch = try meal(.lunch, on: yesterday, hour: 12, [(bread, .servings(2, servingName: "1 serving"))])
        let snack = try meal(.snack, on: yesterday, hour: 15, [(coffee, .servings(1, servingName: "1 serving"))])
        let todaysEarlyLunch = try meal(.lunch, on: today, hour: 11, [])
        let todaysLateLunch = try meal(.lunch, on: today, hour: 13, [])
        try context.save()

        let entries = (lunch.sortedEntries + snack.sortedEntries)
        let targets = try FoodEntry.logAgain(entries, now: now, timeZone: toronto, in: context)
        #expect(targets.count == 2)
        #expect(targets.first === todaysLateLunch)
        #expect(todaysEarlyLunch.entries?.isEmpty == true)
        #expect(todaysLateLunch.sortedEntries.map(\.name) == ["Whole wheat bread"])
        let newSnack = try #require(targets.last)
        #expect(newSnack.mealType == .snack && newSnack.loggedDay == today)

        // Logging one of today's entries again adds a second copy to its
        // own meal (a second coffee).
        let todaysCoffee = try #require(newSnack.entries?.first)
        let again = try FoodEntry.logAgain([todaysCoffee], now: now, timeZone: toronto, in: context)
        #expect(again.first === newSnack)
        #expect(newSnack.sortedEntries.map(\.name) == ["Coffee with milk", "Coffee with milk"])
    }

    @Test func pastingCopiesAddsThemAfterTheMealsOwnEntries() throws {
        let oats = food("Rolled oats", kcal: 150)
        let yogurt = food("Greek yogurt", kcal: 146)
        let banana = food("Banana", kcal: 105)
        let lunch = try meal(.lunch, on: yesterday, hour: 12, [(oats, .servings(1, servingName: "1 serving")), (yogurt, .servings(1, servingName: "1 serving"))])
        let dinner = try meal(.dinner, on: today, hour: 19, [(banana, .servings(1, servingName: "1 serving"))])
        dinner.note = "At home"
        try context.save()

        // Pasted after dinner was logged, so after its banana.
        let later = today.start(in: toronto).addingTimeInterval(20 * 3600)
        let pasted = dinner.paste(lunch.sortedEntries, now: later, in: context)
        #expect(pasted.count == 2)
        #expect(dinner.sortedEntries.map(\.name) == ["Banana", "Rolled oats", "Greek yogurt"])
        #expect(dinner.mealType == .dinner && dinner.note == "At home" && dinner.loggedDay == today)
        #expect(Set(pasted.map(\.syncID)).isDisjoint(with: lunch.sortedEntries.map(\.syncID)))
        // Lunch is unchanged.
        #expect(lunch.sortedEntries.map(\.name) == ["Rolled oats", "Greek yogurt"])

        // Copies can be pasted again.
        dinner.paste(lunch.sortedEntries, now: later.addingTimeInterval(60), in: context)
        #expect(dinner.sortedEntries.map(\.name) == ["Banana", "Rolled oats", "Greek yogurt", "Rolled oats", "Greek yogurt"])
    }

    @Test func pastingIntoAnEmptyMealStoresItWithItsFoods() throws {
        let banana = food("Banana", kcal: 105)
        let lunch = try meal(.lunch, on: yesterday, hour: 12, [(banana, .servings(1, servingName: "1 serving"))])
        try context.save()
        let time = today.start(in: toronto).addingTimeInterval(18 * 3600)

        #expect(Meal.paste([], moving: false, intoNewMealAt: time, timeZone: toronto, mealType: .dinner, in: context) == nil)
        #expect(try meals(on: today).isEmpty)

        let dinner = try #require(Meal.paste(lunch.sortedEntries, moving: false, intoNewMealAt: time, timeZone: toronto, mealType: .dinner, note: "Leftovers", now: now, in: context))
        #expect(dinner.timestamp == time && dinner.mealType == .dinner && dinner.note == "Leftovers")
        #expect(dinner.sortedEntries.map(\.name) == ["Banana"])
        #expect(lunch.entries?.count == 1)
    }

    @Test func movingCutEntriesKeepsThemAndTheirLoggedTime() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let coffee = food("Coffee", kcal: 45)
        let breakfast = try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (banana, .servings(1, servingName: "1 serving"))])
        let snack = try meal(.snack, on: yesterday, hour: 15, [(coffee, .servings(1, servingName: "1 serving"))])
        let dinner = try meal(.dinner, on: today, hour: 19, [(oats, .servings(2, servingName: "1 serving"))])
        try context.save()
        let movedBanana = try #require(breakfast.sortedEntries.last)
        let movedCoffee = try #require(snack.sortedEntries.first)
        let (bananaID, bananaLogged, bananaVersion) = (movedBanana.syncID, movedBanana.createdAt, movedBanana.healthSyncVersion)
        let snackID = snack.persistentModelID

        // Includes an entry already in dinner, which stays put.
        let stay = try #require(dinner.sortedEntries.first)
        let stayVersion = stay.healthSyncVersion
        dinner.moveIn([movedBanana, movedCoffee, stay], in: context)
        try context.save()

        // Same entries with the same logged time, so they sort by it:
        // yesterday's banana and coffee come before today's oats.
        #expect(dinner.sortedEntries.map(\.name) == ["Banana", "Coffee", "Rolled oats"])
        #expect(movedBanana.syncID == bananaID && movedBanana.createdAt == bananaLogged)
        #expect(movedBanana.healthSyncVersion == bananaVersion + 1)
        #expect(stay.healthSyncVersion == stayVersion)
        #expect(breakfast.sortedEntries.map(\.name) == ["Rolled oats"])
        // The snack was left empty, so it's gone; no entry was lost.
        #expect(Meal.withID(snackID, in: ModelContext(context.container)) == nil)
        #expect(try stored(FoodEntry.self) == 4)
    }

    @Test func aCopiedMealResolvesInAnotherContextUntilDeleted() throws {
        let source = try meal(.lunch, on: yesterday, hour: 12, [(food("Banana", kcal: 105), .servings(1, servingName: "1 serving"))])
        try context.save()
        let id = source.persistentModelID

        let otherWindow = ModelContext(context.container)
        let resolved = try #require(Meal.withID(id, in: otherWindow))
        Meal.paste(resolved.sortedEntries, moving: false, intoNewMealAt: now, timeZone: toronto, mealType: .snack, now: now, in: otherWindow)
        try otherWindow.save()
        #expect(try meals(on: today).first?.sortedEntries.map(\.name) == ["Banana"])

        context.delete(source)
        try context.save()
        #expect(Meal.withID(id, in: ModelContext(context.container)) == nil)
    }

    /// A copied meal has nothing to paste once deleted, and pastes again
    /// once undo re-creates it with a new identifier (issue #52).
    @Test func aCopiedMealPastesAgainAfterItsDeletionIsUndone() throws {
        let banana = food("Banana", kcal: 105)
        let oats = food("Rolled oats", kcal: 150)
        let lunch = try meal(.lunch, on: yesterday, hour: 12, [(banana, .servings(1, servingName: "1 serving")), (oats, .servings(1, servingName: "1 serving"))])
        try context.save()
        let lunchID = lunch.persistentModelID
        let copy = LogClipboardContent.copying(meal: lunchID)
        #expect(Meal.entriesToPaste(copy, in: context).map(\.name) == ["Banana", "Rolled oats"])

        let undoManager = try undoably { HealthRecords.delete(lunch, in: context) }
        #expect(Meal.entriesToPaste(copy, in: context).isEmpty)

        undoManager.undo()
        let restored = try #require(try meals(on: yesterday).first)
        #expect(restored.persistentModelID != lunchID)
        #expect(Meal.entriesToPaste(copy, in: context).map(\.name) == ["Banana", "Rolled oats"])
    }

    /// Copied or cut foods: only those still logged paste, following any
    /// that undo re-created.
    @Test func copiedFoodsPasteOnlyWhileLoggedAndFollowUndo() throws {
        let banana = food("Banana", kcal: 105)
        let oats = food("Rolled oats", kcal: 150)
        let lunch = try meal(.lunch, on: yesterday, hour: 12, [(banana, .servings(1, servingName: "1 serving")), (oats, .servings(1, servingName: "1 serving"))])
        try context.save()
        let entries = lunch.sortedEntries
        let cut = try #require(LogClipboardContent.cutting(entries: entries.map(\.persistentModelID)))

        let undoManager = try undoably { HealthRecords.delete(entries[0], in: context) }
        #expect(Meal.entriesToPaste(cut, in: context).map(\.name) == ["Rolled oats"])

        undoManager.undo()
        #expect(Meal.entriesToPaste(cut, in: context).map(\.name) == ["Banana", "Rolled oats"])
    }

    /// One undo puts moved entries back in their meal, restoring the meal
    /// the move deleted; redo moves them again.
    @Test func movingUndoesInOneStep() throws {
        let oats = food("Rolled oats", kcal: 150)
        let breakfast = try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "1 serving"))])
        try context.save()
        let entryID = try #require(breakfast.entries?.first).persistentModelID

        let undoManager = try undoably {
            Meal.paste(breakfast.sortedEntries, moving: true, intoNewMealAt: now, timeZone: toronto, mealType: .snack, now: now, in: context)
        }
        func mealType() throws -> MealType? {
            try ModelContext(context.container).fetch(FetchDescriptor<FoodEntry>()).first { $0.persistentModelID == entryID }?.meal?.mealType
        }
        #expect(try mealType() == .snack)
        #expect(try stored(Meal.self) == 1)

        undoManager.undo()
        #expect(try mealType() == .breakfast)
        #expect(try stored(Meal.self) == 1)
        #expect(try stored(FoodEntry.self) == 1)
        // Undo deletes the meal it moved into, but not the entry's Health
        // samples: the entry left that meal first.
        #expect(try stored(PendingHealthDeletion.self) == 0)

        undoManager.redo()
        #expect(try mealType() == .snack)
        #expect(try stored(Meal.self) == 1)
        #expect(try stored(FoodEntry.self) == 1)
        #expect(try stored(PendingHealthDeletion.self) == 0)
    }

    /// A drop moving foods onto another saved meal (plan 45): one undo puts
    /// them back, re-creating the source meal the move emptied and deleted;
    /// redo moves them again.
    @Test func movingIntoAnotherMealUndoesInOneStep() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let coffee = food("Coffee", kcal: 45)
        let breakfast = try meal(.breakfast, on: today, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (banana, .servings(1, servingName: "1 serving"))])
        let snack = try meal(.snack, on: today, hour: 10, [(coffee, .servings(1, servingName: "1 serving"))])
        let dinner = try meal(.dinner, on: today, hour: 19, [(oats, .servings(2, servingName: "1 serving"))])
        try context.save()
        let movedBanana = try #require(breakfast.sortedEntries.last)
        let movedCoffee = try #require(snack.sortedEntries.first)
        let coffeeID = movedCoffee.syncID

        let undoManager = try undoably { dinner.moveIn([movedBanana, movedCoffee], in: context) }
        func names(of type: MealType) throws -> [String]? {
            try ModelContext(context.container).fetch(FetchDescriptor<Meal>()).first { $0.mealType == type }?.sortedEntries.map(\.name)
        }
        #expect(try names(of: .dinner) == ["Banana", "Coffee", "Rolled oats"])
        #expect(try names(of: .snack) == nil)
        #expect(try stored(Meal.self) == 2)

        undoManager.undo()
        #expect(try names(of: .breakfast) == ["Rolled oats", "Banana"])
        #expect(try names(of: .snack) == ["Coffee"])
        #expect(try names(of: .dinner) == ["Rolled oats"])
        #expect(try stored(Meal.self) == 3)
        #expect(try stored(FoodEntry.self) == 4)
        // The re-created snack holds the same entry, not a copy, and keeps
        // its type and time.
        let restoredSnack = try #require(try ModelContext(context.container).fetch(FetchDescriptor<Meal>()).first { $0.mealType == .snack })
        #expect(restoredSnack.sortedEntries.map(\.syncID) == [coffeeID])
        #expect(restoredSnack.timestamp == today.start(in: toronto).addingTimeInterval(10 * 3600))
        #expect(try stored(PendingHealthDeletion.self) == 0)

        undoManager.redo()
        #expect(try names(of: .dinner) == ["Banana", "Coffee", "Rolled oats"])
        #expect(try names(of: .snack) == nil)
        #expect(try stored(FoodEntry.self) == 4)
    }

    /// A drop moving foods onto the Log's empty meal (plan 45) stores the
    /// meal with the same entries, keeping their identity, snapshot and
    /// logged time; one undo removes the new meal and puts them back.
    @Test func movingIntoANewMealKeepsTheEntriesAndUndoes() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let breakfast = try meal(.breakfast, on: today, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (banana, .servings(1, servingName: "1 serving"))])
        try context.save()
        let moved = try #require(breakfast.sortedEntries.last)
        let (syncID, logged, version) = (moved.syncID, moved.createdAt, moved.healthSyncVersion)
        // The label changes after logging: a move keeps the old snapshot.
        banana.nutrients = NutrientValues([.energy: 120])
        try context.save()
        let snackTime = today.start(in: toronto).addingTimeInterval(15 * 3600)

        var snack: Meal?
        let undoManager = try undoably {
            snack = Meal.paste([moved], moving: true, intoNewMealAt: snackTime, timeZone: toronto, mealType: .snack, now: now, in: context)
        }
        let newSnack = try #require(snack)
        #expect(newSnack.timestamp == snackTime && newSnack.mealType == .snack)
        #expect(newSnack.sortedEntries.map(\.persistentModelID) == [moved.persistentModelID])
        #expect(moved.syncID == syncID && moved.createdAt == logged)
        #expect(moved.healthSyncVersion == version + 1)
        #expect(moved.nutrients[.energy] == 105)
        #expect(breakfast.sortedEntries.map(\.name) == ["Rolled oats"])

        undoManager.undo()
        let meals = try ModelContext(context.container).fetch(FetchDescriptor<Meal>())
        #expect(meals.map(\.mealType) == [.breakfast])
        #expect(meals.first?.sortedEntries.map(\.name) == ["Rolled oats", "Banana"])
        #expect(try stored(FoodEntry.self) == 2)
        #expect(try stored(PendingHealthDeletion.self) == 0)
    }

    /// A copy dropped onto a saved meal, its own included (plan 45's
    /// Option-drag), adds re-logged entries after the meal's own; one undo
    /// removes only the copies.
    @Test func copyingIntoAMealUndoesInOneStep() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let lunch = try meal(.lunch, on: today, hour: 12, [(oats, .servings(1, servingName: "1 serving")), (banana, .servings(1, servingName: "1 serving"))])
        try context.save()
        let originals = lunch.sortedEntries.map(\.syncID)

        let undoManager = try undoably { lunch.paste([lunch.sortedEntries[1]], now: now.addingTimeInterval(3 * 3600), in: context) }
        #expect(lunch.sortedEntries.map(\.name) == ["Rolled oats", "Banana", "Banana"])
        #expect(try stored(FoodEntry.self) == 3)

        undoManager.undo()
        let restored = try #require(try ModelContext(context.container).fetch(FetchDescriptor<Meal>()).first)
        #expect(restored.sortedEntries.map(\.syncID) == originals)
        #expect(try stored(Meal.self) == 1)
        #expect(try stored(FoodEntry.self) == 2)

        undoManager.redo()
        #expect(try stored(FoodEntry.self) == 3)
    }

    enum UndoableAction: CaseIterable {
        case logMealAgain, logEntriesAgain, paste
    }

    /// One undo removes everything an action added, including a meal made
    /// for it, from the store; redo brings it back.
    @Test(arguments: UndoableAction.allCases)
    func anActionUndoesInOneStep(_ action: UndoableAction) throws {
        let oats = food("Rolled oats", kcal: 150)
        let breakfast = try meal(.breakfast, on: yesterday, hour: 8, [(oats, .servings(1, servingName: "1 serving")), (oats, .servings(2, servingName: "1 serving"))])
        try context.save()
        let (meals, entries) = (try stored(Meal.self), try stored(FoodEntry.self))

        let undoManager = try undoably {
            switch action {
            case .logMealAgain: _ = try breakfast.logAgain(now: now, timeZone: toronto, in: context)
            case .logEntriesAgain: _ = try FoodEntry.logAgain(breakfast.sortedEntries, now: now, timeZone: toronto, in: context)
            case .paste:
                Meal.paste(breakfast.sortedEntries, moving: false, intoNewMealAt: now, timeZone: toronto, mealType: .breakfast, now: now, in: context)
            }
        }
        #expect(try stored(Meal.self) == meals + 1)
        #expect(try stored(FoodEntry.self) == entries + 2)

        undoManager.undo()
        #expect(try stored(Meal.self) == meals)
        #expect(try stored(FoodEntry.self) == entries)

        undoManager.redo()
        #expect(try stored(Meal.self) == meals + 1)
        #expect(try stored(FoodEntry.self) == entries + 2)
    }

    @Test func favouritingUndoes() throws {
        let yogurt = food("Greek yogurt", kcal: 146)
        try context.save()
        let undoManager = try undoably { yogurt.isFavorite = true }
        #expect(try ModelContext(context.container).fetch(Food.favorites).map(\.name) == ["Greek yogurt"])
        undoManager.undo()
        #expect(try ModelContext(context.container).fetch(Food.favorites).isEmpty)
    }

    /// The logged-food editor's Meal and Date fields (plan 71): a move to
    /// another type or day joins that day's latest meal of the type, or a
    /// new meal stored with the food; the food keeps its identity and
    /// logged time, its sync version is bumped, an emptied meal goes, and
    /// one undo puts it back.
    @Test func movingToADayAndMealType() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let one = EntryAmount.servings(1, servingName: "1 serving")
        let breakfast = try meal(.breakfast, on: today, hour: 8, [(oats, one), (banana, one)])
        try meal(.snack, on: today, hour: 15, [(oats, one)])
        let lateSnack = try meal(.snack, on: today, hour: 16, [(oats, one)])
        let yesterdaysLunch = try meal(.lunch, on: yesterday, hour: 12, [(banana, one)])
        try context.save()
        let moved = try #require(breakfast.sortedEntries.last)
        let (syncID, logged, version) = (moved.syncID, moved.createdAt, moved.healthSyncVersion)

        // Same type and day: nothing changes.
        #expect(try FoodEntry.move(moved, toDay: today, mealType: .breakfast, now: now, timeZone: toronto, in: context) === breakfast)
        #expect(moved.healthSyncVersion == version)

        // Same day, another type with two meals: joins the latest.
        var joined: Meal?
        let undoManager = try undoably {
            joined = try FoodEntry.move(moved, toDay: today, mealType: .snack, now: now, timeZone: toronto, in: context)
        }
        #expect(joined === lateSnack)
        #expect(moved.meal === lateSnack)
        #expect(moved.syncID == syncID && moved.createdAt == logged && moved.healthSyncVersion == version + 1)
        undoManager.undo()
        #expect(moved.meal === breakfast)

        // Another day, same type, no meal there: a new Breakfast at 8:00
        // yesterday, stored with the food.
        var destination: Meal?
        _ = try undoably {
            destination = try FoodEntry.move(moved, toDay: yesterday, mealType: .breakfast, now: now, timeZone: toronto, in: context)
        }
        let newBreakfast = try #require(destination)
        #expect(newBreakfast.mealType == .breakfast && newBreakfast.loggedDay == yesterday)
        #expect(newBreakfast.timestamp == yesterday.start(in: toronto).addingTimeInterval(8 * 3600))
        #expect(newBreakfast.sortedEntries.map(\.persistentModelID) == [moved.persistentModelID])

        // The last food of a meal moved away: the emptied meal is deleted.
        let lastFood = try #require(newBreakfast.sortedEntries.first)
        _ = try undoably {
            _ = try FoodEntry.move(lastFood, toDay: yesterday, mealType: .lunch, now: now, timeZone: toronto, in: context)
        }
        #expect(lastFood.meal === yesterdaysLunch)
        #expect(try meals(on: yesterday).map(\.mealType) == [.lunch])
        #expect(try stored(PendingHealthDeletion.self) == 0)
    }

    /// The editor's move from a window showing an unsaved meal of the type
    /// (issue #354): with no saved meal of that type on the day, the new
    /// meal is the unsaved one, with its time and note; a saved meal still
    /// comes first; one undo puts the food back and removes the meal.
    @Test func movingFillsTheWindowsUnsavedMeal() throws {
        let oats = food("Rolled oats", kcal: 150)
        let banana = food("Banana", kcal: 105)
        let one = EntryAmount.servings(1, servingName: "1 serving")
        let breakfast = try meal(.breakfast, on: today, hour: 8, [(oats, one), (banana, one)])
        let lunch = try meal(.lunch, on: today, hour: 12, [(oats, one)])
        try context.save()
        let moved = try #require(breakfast.sortedEntries.last)
        let unsaved = UnsavedMealValues(time: today.start(in: toronto).addingTimeInterval(19.5 * 3600), note: "Restaurant")

        var result: EntryMove?
        let undoManager = try undoably {
            result = try FoodEntry.move(moved, toDay: today, mealType: .dinner, filling: unsaved, now: now, timeZone: toronto, in: context)
        }
        let dinner = try #require(result?.meal)
        #expect(result?.filledUnsavedMeal == true)
        #expect(dinner.mealType == .dinner && dinner.timestamp == unsaved.time && dinner.note == "Restaurant")
        #expect(dinner.sortedEntries.map(\.persistentModelID) == [moved.persistentModelID])
        #expect(try meals(on: today).map(\.mealType) == [.breakfast, .lunch, .dinner])
        undoManager.undo()
        #expect(moved.meal === breakfast)
        #expect(try meals(on: today).map(\.mealType) == [.breakfast, .lunch])

        // A saved meal of the type: the food joins it, and the unsaved
        // meal stays unsaved.
        let joined = try FoodEntry.move(moved, toDay: today, mealType: .lunch, filling: unsaved, now: now, timeZone: toronto, in: context)
        #expect(joined.meal === lunch && !joined.filledUnsavedMeal)
        #expect(lunch.note == nil)

        // No change of type or day: nothing moves or fills.
        let stayed = try FoodEntry.move(moved, toDay: today, mealType: .lunch, filling: unsaved, now: now, timeZone: toronto, in: context)
        #expect(stayed.meal === lunch && !stayed.filledUnsavedMeal)
    }

    @Test func addFoodLogsIntoTheMealItMadeUntilItIsDeleted() throws {
        let oats = food("Rolled oats", serving: "½ cup (40 g)", grams: 40, kcal: 150)
        let banana = food("Banana", kcal: 105)
        let lunch = try meal(.lunch, on: today, hour: 12, [])
        try context.save()
        let lunchTime = today.start(in: toronto).addingTimeInterval(13 * 3600)

        // Into a stored meal.
        let first = try FoodEntry.log(oats, amount: .grams(60), into: lunch, orNewMealOf: .lunch, at: lunchTime, timeZone: toronto, in: context)
        #expect(first.meal === lunch)
        #expect(first.nutrients[.energy] == 225)

        // No meal yet: a new one, from the plain values.
        let made = try FoodEntry.log(banana, amount: .servings(1, servingName: "1 serving"), into: nil, orNewMealOf: .snack, at: lunchTime, timeZone: toronto, note: "Desk", in: context)
        let snack = try #require(made.meal)
        try context.save()
        #expect(snack.mealType == .snack)
        #expect(snack.timestamp == lunchTime)
        #expect(snack.note == "Desk")

        // A second log passed that meal goes into it: still one snack.
        let second = try FoodEntry.log(oats, amount: .grams(40), into: snack, orNewMealOf: .snack, at: lunchTime, timeZone: toronto, in: context)
        try context.save()
        #expect(second.meal === snack)
        #expect(snack.entries?.count == 2)
        #expect(try meals(on: today).count == 2)

        // The meal was deleted (Undo of its first log): a new meal again.
        context.delete(snack)
        try context.save()
        let third = try FoodEntry.log(banana, amount: .servings(1, servingName: "1 serving"), into: snack, orNewMealOf: .snack, at: lunchTime, timeZone: toronto, in: context)
        try context.save()
        #expect(third.meal !== snack)
        #expect(third.meal?.mealType == .snack)
        #expect(try meals(on: today).count == 2)
    }

    @Test func addFoodLogsNothingWhenTheAmountDoesNotScale() throws {
        let banana = food("Banana", kcal: 105)
        try context.save()
        let entriesBefore = try stored(FoodEntry.self)
        #expect(throws: ScalingError.self) {
            try FoodEntry.log(banana, amount: .grams(100), into: nil, orNewMealOf: .lunch, at: now, timeZone: toronto, in: context)
        }
        try context.save()
        #expect(try stored(FoodEntry.self) == entriesBefore)
        #expect(try stored(Meal.self) == 0)
    }
}
