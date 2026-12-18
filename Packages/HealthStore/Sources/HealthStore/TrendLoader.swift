import Foundation
import HealthCore
import SwiftData

/// Loads the Trends charts' data for a range. Read-only: it fetches the
/// range's meals, every goal, the range's Active Energy, every weight and
/// the first meal ever logged, and leaves all the maths to HealthCore's
/// `TrendReport`. All's range is the whole history, from the first weigh-in
/// or logged day.
public enum TrendLoader {
    /// - Parameters:
    ///   - today: the last day of the range.
    ///   - firstWeekday: the locale's first day of the week (1 = Sunday).
    ///   - timeZone: assigns weigh-ins, which record no time zone, to days.
    public static func report(
        range: TrendRange,
        today: LoggedDay,
        firstWeekday: Int,
        timeZone: TimeZone = .current,
        in context: ModelContext
    ) throws -> TrendReport {
        let goalKilograms = try WeightGoal.current(in: context)?.goalKilograms
        let firstLoggedDay = try firstLoggedDay(in: context)
        // All weights, not just the range's: the trend is seeded from
        // earlier history. A weight history is small.
        let weighIns = deduplicated(try context.fetch(FetchDescriptor<WeightEntry>())).map {
            WeighIn(date: $0.timestamp, kilograms: $0.kilograms)
        }
        // Where All starts; `TrendReport.make` works out the same day.
        let firstDayWithData = TrendReport.firstDayWithData(weighIns: weighIns, firstLoggedDay: firstLoggedDay, today: today, timeZone: timeZone)
        let days = range.days(endingOn: today, firstWeekday: firstWeekday, firstDayWithData: firstDayWithData)
        guard let first = days.first, let last = days.last else {
            return TrendReport.make(range: range, today: today, firstWeekday: firstWeekday, days: [], weighIns: weighIns, timeZone: timeZone, goalKilograms: goalKilograms, firstLoggedDay: firstLoggedDay)
        }

        let (start, end) = DayWindow.bounds(from: first, through: last)
        let meals = try context.fetch(FetchDescriptor<Meal>(predicate: #Predicate { $0.timestamp >= start && $0.timestamp < end }))
        var entries: [LoggedDay: [NutrientValues]] = [:]
        for meal in meals {
            let day = meal.loggedDay
            guard first <= day, day <= last else { continue }
            entries[day, default: []] += (meal.entries ?? []).map(\.nutrients)
        }

        let inputs = TrendDayInput.make(
            days: days,
            entries: entries,
            goals: try context.fetch(FetchDescriptor<CalorieGoal>()).map(\.record),
            activity: try DailyActivityStore.activity(from: first, through: last, in: context)
        )
        return TrendReport.make(
            range: range, today: today, firstWeekday: firstWeekday, days: inputs, weighIns: weighIns, timeZone: timeZone,
            goalKilograms: goalKilograms, firstLoggedDay: firstLoggedDay
        )
    }

    /// The day of the earliest meal that has entries, in all history: with
    /// the first weigh-in, where the charts start when history is shorter
    /// than the range. `nil` when nothing was ever logged.
    ///
    /// Normally that is the earliest meal, so only a few are fetched. An
    /// empty meal is never stored on purpose, but sync can leave one; when
    /// every one of the first few is empty, all meals are read instead.
    static func firstLoggedDay(in context: ModelContext) throws -> LoggedDay? {
        var earliest = FetchDescriptor<Meal>(sortBy: [SortDescriptor(\.timestamp)])
        earliest.fetchLimit = firstMealFetchLimit
        let first = try context.fetch(earliest)
        if let meal = first.first(where: { $0.entries?.isEmpty == false }) { return meal.loggedDay }
        guard first.count == firstMealFetchLimit else { return nil }
        return try context.fetch(FetchDescriptor<Meal>(sortBy: [SortDescriptor(\.timestamp)]))
            .first { $0.entries?.isEmpty == false }?
            .loggedDay
    }

    private static let firstMealFetchLimit = 8

    /// Health weights that two devices imported at once share a sample UUID
    /// until `WeightEntry.upsertFromHealth` merges them. Count each sample
    /// once, keeping the entry that merge would keep (lowest `syncID`).
    static func deduplicated(_ weights: [WeightEntry]) -> [WeightEntry] {
        var kept: [UUID: WeightEntry] = [:]
        var result: [WeightEntry] = []
        for weight in weights {
            guard let sample = weight.healthSampleUUID else {
                result.append(weight)
                continue
            }
            if let current = kept[sample], current.syncID.uuidString <= weight.syncID.uuidString { continue }
            kept[sample] = weight
        }
        return result + kept.values
    }

    /// A cheap value that changes whenever anything `report` reads changes,
    /// so a view can cache the report and rebuild it only then. Pass the
    /// records a view observes: the range's meals, entries and activity,
    /// and every weight and goal. The order of each array doesn't matter.
    /// Valid within one process only (`Hasher` is seeded per launch).
    public static func changeToken(
        meals: [Meal],
        entries: [FoodEntry],
        activities: [DailyActivity],
        weights: [WeightEntry],
        goals: [CalorieGoal]
    ) -> Int {
        var token = 0
        // Wrapping sums of per-record hashes, so the order is irrelevant.
        func add(_ build: (inout Hasher) -> Void) {
            var hasher = Hasher()
            build(&hasher)
            token = token &+ hasher.finalize()
        }
        func addEntry(_ entry: FoodEntry) {
            add {
                $0.combine(entry.persistentModelID)
                $0.combine(entry.meal?.persistentModelID)
                $0.combine(entry.healthSyncVersion)
                $0.combine(entry.amountData)
                $0.combine(entry.basisData)
                $0.combine(entry.servingSizesData)
                $0.combine(entry.labelNutrientsData)
            }
        }
        for meal in meals {
            add {
                $0.combine(meal.persistentModelID)
                $0.combine(meal.timestamp)
                $0.combine(meal.timeZoneIdentifier)
            }
            // A meal's entries, whenever they were created.
            meal.entries?.forEach(addEntry)
        }
        // The observed entries too. One already added through its meal is
        // added twice, which is harmless: a sum doesn't cancel.
        entries.forEach(addEntry)
        for activity in activities {
            add {
                $0.combine(activity.persistentModelID)
                $0.combine(activity.day)
                $0.combine(activity.timeZoneIdentifier)
                $0.combine(activity.activeKilocalories)
                $0.combine(activity.updatedAt)
            }
        }
        for weight in weights {
            add {
                $0.combine(weight.persistentModelID)
                $0.combine(weight.timestamp)
                $0.combine(weight.kilograms)
                $0.combine(weight.healthSampleUUID)
            }
        }
        for goal in goals {
            add {
                $0.combine(goal.persistentModelID)
                $0.combine(goal.effectiveFrom)
                $0.combine(goal.kilocalories)
                $0.combine(goal.createdAt)
            }
        }
        return token
    }
}
