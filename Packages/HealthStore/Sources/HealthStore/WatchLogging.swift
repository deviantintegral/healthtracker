import Foundation
import HealthCore
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Watch")

// The iPhone's side of the Apple Watch app, without WatchConnectivity: the
// snapshot the watch shows, and logging what the watch asks for. The rules
// live in HealthCore (`WatchSnapshot`, `WatchFoodList`, `WatchLogRequest`,
// `WatchRequestLedger`); logging reuses Siri's helpers (`SpokenLogTarget`,
// `FoodEntry.log`, `WeightEntry.log`). Like the other helpers,
// `WatchLogRequest.apply` doesn't save: `WatchRequestHandler`, which the
// app calls, wraps it in `ModelContext.edit(undoManager:_:)`.

/// Builds the watch's snapshot. Not an extension of `WatchSnapshot`, whose
/// nested `Food` would hide the model.
public enum WatchSnapshotStore {
    /// Today's snapshot from the store: the day's calories and saved
    /// meals, the favourite and recent foods with the amount a tap logs
    /// (`Food.suggestedAmount`), and the latest weight of any origin, which
    /// the watch may edit only if it was entered in HealthTracker. `identifier` turns
    /// a model's identifier into the string the watch sends back;
    /// `amountText` describes an amount. `requestOutcomes` passes on what
    /// happened to the latest requests.
    public static func snapshot(
        now: Date = .now,
        timeZone: TimeZone = .current,
        energyUnit: EnergyUnit,
        weightUnit: SiriAnswers.WeightUnit,
        identifier: (PersistentIdentifier) -> String,
        amountText: (EntryAmount) -> String,
        requestOutcomes: [WatchLogOutcome] = [],
        in context: ModelContext
    ) throws -> WatchSnapshot {
        let day = LoggedDay(date: now, timeZone: timeZone)
        let summary = try DaySummary.load(day: day, in: context)
        let foods = WatchFoodList.build(
            favorites: try context.fetch(Food.favorites).map { candidate($0, identifier: identifier) },
            recents: try Food.recents(in: context, limit: WatchSnapshot.maximumFoods).map { candidate($0.food, identifier: identifier) },
            amountText: amountText
        )
        // From the meal records, not `DaySummary.entries`: two meals of the
        // same type and time stay apart.
        let meals = WatchMealList.build(try Meal.on(day, in: context).map { meal in
            let entries = meal.sortedEntries.map { WatchSnapshot.Entry(name: $0.name, kilocalories: $0.nutrients[.energy] ?? 0) }
            return WatchSnapshot.Meal(
                id: identifier(meal.persistentModelID),
                mealType: meal.mealType,
                time: meal.timestamp,
                kilocalories: meal.nutrients[.energy] ?? 0,
                entries: entries
            )
        })
        var newestWeight = WeightEntry.newestFirst
        newestWeight.fetchLimit = 1
        let latestWeight = try context.fetch(newestWeight).first.map { weight in
            WatchSnapshot.LatestWeight(
                id: identifier(weight.persistentModelID),
                kilograms: weight.kilograms,
                timestamp: weight.timestamp,
                isEditable: weight.origin == .app
            )
        }
        let weightGoal = try WeightGoalStatus.load(today: day, timeZone: timeZone, in: context).summary
        return WatchSnapshot(
            day: day,
            eatenKilocalories: summary.eatenKilocalories,
            goalKilocalories: summary.goalKilocalories,
            remaining: summary.remaining,
            createdAt: now,
            energyUnit: energyUnit,
            weightUnit: weightUnit,
            latestWeight: latestWeight,
            meals: meals,
            foods: foods,
            requestOutcomes: requestOutcomes,
            weightGoal: weightGoal
        )
    }

    /// The watch picker's search: the user's own foods and recipes whose
    /// name or brand match `text` (never the bundled reference catalogue),
    /// recently logged first (`WatchFoodSearch.results`), each with the
    /// amount a tap logs. Foods with no amount to suggest are left out, as
    /// in the snapshot's list.
    public static func search(
        _ text: String,
        identifier: (PersistentIdentifier) -> String,
        amountText: (EntryAmount) -> String,
        in context: ModelContext
    ) throws -> [WatchSnapshot.Food] {
        let matches = try Food.matching(text, in: context)
        let recents = try Food.recents(in: context, limit: FoodEntry.recentHistoryLimit)
        let ranked = WatchFoodSearch.ranked(matches, id: { identifier($0.persistentModelID) }, recentIDs: recents.map { identifier($0.food.persistentModelID) })
        // Lazy, so amounts (which read each food's entries) are worked out
        // only for the foods the capped list reaches.
        let favoriteIDs = Set(matches.filter(\.isFavorite).map { identifier($0.persistentModelID) })
        return withoutActuallyEscaping(identifier) { identifier in
            WatchFoodSearch.results(
                ranked: ranked.lazy.map { candidate($0, identifier: identifier) },
                favoriteIDs: favoriteIDs,
                amountText: amountText
            )
        }
    }

    private static func candidate(_ food: Food, identifier: (PersistentIdentifier) -> String) -> WatchFoodCandidate {
        // `suggestedAmount` always has a default now, so a never-logged food,
        // or one whose last amount no longer fits the label, is kept off the
        // watch by checking the last amount itself.
        var amount: EntryAmount?
        if let last = food.lastLoggedAmount, ServingScaler.canScale(last, basis: food.labelBasis, servings: food.servingSizes) {
            amount = food.suggestedAmount
        }
        return WatchFoodCandidate(id: identifier(food.persistentModelID), name: food.name, brand: food.brand, amount: amount)
    }
}

/// Handles the requests the watch sends, from their encoded form to the
/// reply. The app's `WatchLink` only carries the data in and out and keeps
/// the ledger.
@MainActor
public enum WatchRequestHandler {
    /// Applies the request in `data` unless `ledger` says it was applied
    /// before, saves it, and returns the reply for the watch with the ledger
    /// to keep. The caller stores that ledger before it answers, so a request
    /// sent again (or an undo) finds it.
    ///
    /// - A request applied before is answered as logged and changes nothing.
    /// - An undo looks up what its log made (`WatchRequestLedger.undoLookup`).
    ///   One of a log that failed, or that made no entries, succeeds with
    ///   nothing to delete; one of a log the ledger doesn't know fails with
    ///   `undoNotFound`.
    /// - Changes already waiting in `context` are saved first, on their own,
    ///   so rolling back a request never discards them. If they can't be
    ///   saved they stay pending, and the request isn't applied but answered
    ///   with `notSaved`.
    /// - A save that fails is rolled back and answered with `notSaved`. The
    ///   ledger keeps that outcome (the watch's snapshot carries it), but not
    ///   the request as applied, nor any entries, so it can be sent again.
    /// - Data that can't be read changes nothing, and the reply names no
    ///   request.
    ///
    /// `identifier` turns a string from the snapshot back into a model's
    /// identifier (`nil` if it can't be read).
    public static func handle(
        _ data: Data,
        ledger: WatchRequestLedger,
        identifier: (String) -> PersistentIdentifier?,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) -> (reply: WatchLogReply, ledger: WatchRequestLedger) {
        let request: WatchLogRequest
        do {
            request = try WatchLogRequest.decode(data)
        } catch WatchMessageError.unsupportedVersion {
            return (WatchLogReply(requestID: nil, failure: .unsupportedVersion), ledger)
        } catch {
            return (WatchLogReply(requestID: nil, failure: .notSaved), ledger)
        }
        if ledger.contains(request.id) {
            // A retry of a request that got through: logged already.
            return (WatchLogReply(requestID: request.id, failure: nil), ledger)
        }

        var foodID: PersistentIdentifier?
        var weightID: PersistentIdentifier?
        var entryIDs: [UUID] = []
        var failure: WatchLogFailure?
        var needsEdit = true
        switch request.payload {
        case .food(let id, _): foodID = identifier(id)
        case .updateWeight(let id, _): weightID = identifier(id)
        case .weight, .quickCalories: break
        case .undoFood(let requestID):
            switch ledger.undoLookup(for: requestID) {
            case .unknown:
                failure = .undoNotFound
                needsEdit = false
            case .nothingToDelete:
                // The request logged nothing (it failed): nothing to take
                // back.
                needsEdit = false
            case .entries(let syncIDs):
                entryIDs = syncIDs
            }
        }
        var loggedEntryIDs: [UUID] = []
        // `rollback` below discards everything unsaved in the context (the
        // app's main one), so nothing but the request may be unsaved then.
        if needsEdit, !save(context) {
            failure = .notSaved
            needsEdit = false
        }
        if needsEdit {
            // No undo manager: like Siri, the watch isn't one of the windows
            // whose Edit > Undo would reach it.
            let result = context.edit(undoManager: nil) {
                request.apply(food: foodID, weight: weightID, entries: entryIDs, timeZone: timeZone, in: context)
            }
            failure = result.failure
            loggedEntryIDs = result.loggedEntryIDs
            // `edit` saves without reporting an error. Save again to see one,
            // so a request that didn't reach the store is neither reported as
            // done nor recorded as applied.
            if !save(context) {
                context.rollback()
                failure = .notSaved
            }
        }
        // Entries are kept for an undo only if the log was saved.
        var ledger = ledger
        ledger.record(request.id, failure: failure, entries: failure == nil ? loggedEntryIDs : [])
        return (WatchLogReply(requestID: request.id, failure: failure), ledger)
    }

    /// Saves any unsaved changes in `context`. `false` if that failed.
    private static func save(_ context: ModelContext) -> Bool {
        guard context.hasChanges else { return true }
        do {
            try context.save()
            return true
        } catch {
            logger.error("Couldn’t save for a watch request: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}

/// What applying a watch request did.
public struct WatchApplyResult: Equatable, Sendable {
    /// Why nothing was logged, or `nil`.
    public var failure: WatchLogFailure?
    /// The `syncID`s of the entries a food or quick calories request
    /// created, which its undo deletes. Empty for other requests and
    /// failures.
    public var loggedEntryIDs: [UUID]

    public init(failure: WatchLogFailure? = nil, loggedEntryIDs: [UUID] = []) {
        self.failure = failure
        self.loggedEntryIDs = loggedEntryIDs
    }
}

extension WatchLogRequest {
    /// Applies the request at its tap time: a food is logged into the meal
    /// Siri would pick for that time (`SpokenLogTarget`) and the result
    /// carries the new entries' `syncID`s; quick calories go into the same
    /// meal as a quick calories entry (through `FoodEntry.log`, as Siri's
    /// do), named "Quick Calories", and the result carries its `syncID` too,
    /// so the same undo takes it back; an app-origin weight is saved,
    /// which the next Health sync writes to Apple Health. An `updateWeight`
    /// changes only that weight's value, through `WeightEntry.update`, so
    /// its Health sync version goes up; whatever value it has now is
    /// overwritten. An `undoFood` deletes the entries with the `syncIDs`
    /// (those the undone request created, from the iPhone's ledger) through
    /// `HealthRecords.delete`, which records their Health tombstones, and
    /// any meal that leaves empty; entries already gone are skipped.
    /// `food`, `weight` and `entries` are the payload's identifiers,
    /// already decoded by the caller (`nil` or empty if they couldn't be,
    /// or the payload has none). Nothing is saved.
    @discardableResult
    public func apply(
        food foodID: PersistentIdentifier?,
        weight weightID: PersistentIdentifier? = nil,
        entries syncIDs: [UUID] = [],
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) -> WatchApplyResult {
        if let failure = validationFailure { return WatchApplyResult(failure: failure) }
        var logged: [UUID] = []
        switch payload {
        case .food(_, let amount):
            guard let foodID, let food = Food.withID(foodID, in: context) else { return WatchApplyResult(failure: .foodNotFound) }
            do {
                let target = try Meal.spokenTarget(meal: nil, day: nil, now: tappedAt, timeZone: timeZone, in: context)
                do {
                    let result = try FoodEntry.log([SpokenLogItem(food: food, amount: amount)], into: target, timeZone: timeZone, now: tappedAt, in: context)
                    logged = result.entries.map(\.syncID)
                } catch {
                    return WatchApplyResult(failure: .amountDoesNotFit)
                }
            } catch {
                return WatchApplyResult(failure: .notSaved)
            }
        case .quickCalories(let value):
            // `validationFailure` has already turned away an invalid value.
            do {
                let target = try Meal.spokenTarget(meal: nil, day: nil, now: tappedAt, timeZone: timeZone, in: context)
                let result = try FoodEntry.log([SpokenLogItem(quickCalories: value)], into: target, timeZone: timeZone, now: tappedAt, in: context)
                logged = result.entries.map(\.syncID)
            } catch {
                return WatchApplyResult(failure: .notSaved)
            }
        case .undoFood:
            do {
                try Self.deleteEntries(withSyncIDs: syncIDs, in: context)
            } catch {
                return WatchApplyResult(failure: .notSaved)
            }
        case .weight(let kilograms):
            WeightEntry.log(kilograms: kilograms, at: tappedAt, in: context)
        case .updateWeight(_, let kilograms):
            guard let weightID, let weight = WeightEntry.withID(weightID, in: context) else { return WatchApplyResult(failure: .weightNotFound) }
            do {
                try weight.update(kilograms: kilograms)
            } catch HealthRecordError.readOnly {
                return WatchApplyResult(failure: .weightNotEditable)
            } catch {
                return WatchApplyResult(failure: .notSaved)
            }
        }
        return WatchApplyResult(loggedEntryIDs: logged)
    }

    /// Deletes every entry with one of `syncIDs` (sync may have duplicated
    /// one) and each meal that leaves empty, with exactly one Health
    /// tombstone per entry. Which meals empty is worked out before
    /// deleting, as in `FoodEntry.move`.
    private static func deleteEntries(withSyncIDs syncIDs: [UUID], in context: ModelContext) throws {
        var doomed: [FoodEntry] = []
        var doomedIDs = Set<PersistentIdentifier>()
        for syncID in syncIDs {
            let target = syncID
            let descriptor = FetchDescriptor<FoodEntry>(predicate: #Predicate { $0.syncID == target })
            for entry in try context.fetch(descriptor) where doomedIDs.insert(entry.persistentModelID).inserted {
                doomed.append(entry)
            }
        }
        var emptied: [Meal] = []
        for meal in doomed.compactMap(\.meal) where !emptied.contains(where: { $0 === meal }) {
            if (meal.entries ?? []).allSatisfy({ doomedIDs.contains($0.persistentModelID) }) {
                emptied.append(meal)
            }
        }
        for entry in doomed where !emptied.contains(where: { $0 === entry.meal }) {
            HealthRecords.delete(entry, in: context)
        }
        for meal in emptied {
            HealthRecords.delete(meal, in: context)
        }
    }
}
