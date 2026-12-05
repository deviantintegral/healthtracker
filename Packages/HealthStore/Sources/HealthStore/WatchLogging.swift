import Foundation
import HealthCore
import SwiftData

// The iPhone's side of the Apple Watch app, without WatchConnectivity: the
// snapshot the watch shows, and logging what the watch asks for. The rules
// live in HealthCore (`WatchSnapshot`, `WatchFoodList`, `WatchLogRequest`);
// logging reuses Siri's helpers (`SpokenLogTarget`, `FoodEntry.log`,
// `WeightEntry.log`). Like the other helpers, nothing here saves: the
// caller wraps `apply` in `ModelContext.edit(undoManager:_:)`.

/// Builds the watch's snapshot. Not an extension of `WatchSnapshot`, whose
/// nested `Food` would hide the model.
public enum WatchSnapshotStore {
    /// Today's snapshot from the store: the day's calories, the favourite
    /// and recent foods with the amount a tap logs (`Food.suggestedAmount`),
    /// and the latest weight. `foodID` turns a food's identifier into the
    /// string the watch sends back; `amountText` describes an amount.
    /// `requestOutcomes` passes on what happened to the latest requests.
    public static func snapshot(
        now: Date = .now,
        timeZone: TimeZone = .current,
        energyUnit: EnergyUnit,
        weightUnit: SiriAnswers.WeightUnit,
        foodID: (PersistentIdentifier) -> String,
        amountText: (EntryAmount) -> String,
        requestOutcomes: [WatchLogOutcome] = [],
        in context: ModelContext
    ) throws -> WatchSnapshot {
        let day = LoggedDay(date: now, timeZone: timeZone)
        let summary = try DaySummary.load(day: day, in: context)
        func candidate(_ food: Food) -> WatchFoodCandidate {
            WatchFoodCandidate(id: foodID(food.persistentModelID), name: food.name, brand: food.brand, amount: food.suggestedAmount)
        }
        let foods = WatchFoodList.build(
            favorites: try context.fetch(Food.favorites).map(candidate),
            recents: try Food.recents(in: context, limit: WatchSnapshot.maximumFoods).map { candidate($0.food) },
            amountText: amountText
        )
        var latestWeight = WeightEntry.newestFirst
        latestWeight.fetchLimit = 1
        return WatchSnapshot(
            day: day,
            eatenKilocalories: summary.eatenKilocalories,
            goalKilocalories: summary.goalKilocalories,
            remaining: summary.remaining,
            createdAt: now,
            energyUnit: energyUnit,
            weightUnit: weightUnit,
            latestWeightKilograms: try context.fetch(latestWeight).first?.kilograms,
            foods: foods,
            requestOutcomes: requestOutcomes
        )
    }
}

extension WatchLogRequest {
    /// Logs the request at its tap time: a food into the meal Siri would
    /// pick for that time (`SpokenLogTarget`), or an app-origin weight,
    /// which the next Health sync writes to Apple Health. `food` is the
    /// payload's food identifier, already decoded by the caller (`nil` if
    /// it couldn't be). Returns why nothing was logged, or `nil`.
    @discardableResult
    public func apply(food foodID: PersistentIdentifier?, timeZone: TimeZone = .current, in context: ModelContext) -> WatchLogFailure? {
        if let failure = validationFailure { return failure }
        switch payload {
        case .food(_, let amount):
            guard let foodID, let food = Food.withID(foodID, in: context) else { return .foodNotFound }
            do {
                let target = try Meal.spokenTarget(meal: nil, day: nil, now: tappedAt, timeZone: timeZone, in: context)
                do {
                    try FoodEntry.log([SpokenLogItem(food: food, amount: amount)], into: target, timeZone: timeZone, now: tappedAt, in: context)
                } catch {
                    return .amountDoesNotFit
                }
            } catch {
                return .notSaved
            }
        case .weight(let kilograms):
            WeightEntry.log(kilograms: kilograms, at: tappedAt, in: context)
        }
        return nil
    }
}
