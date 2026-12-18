import Foundation

// Rules for logging something again: which foods are recent, which amount
// to suggest, which nutrition a re-logged entry uses, which of today's meals
// receives it, and when a pasted meal happens. HealthStore maps its models
// to these value types; the identifiers are whatever it uses for its models.

/// One logged entry, as the recents ranking sees it.
public struct LoggedFoodUse<FoodID: Hashable & Sendable>: Hashable, Sendable {
    /// The entry's food, or `nil` if the food was deleted.
    public var foodID: FoodID?
    /// A stable, unique key for the entry (its sync identifier). Breaks
    /// ties between entries logged at the same instant.
    public var key: String
    public var loggedAt: Date
    public var amount: EntryAmount

    public init(foodID: FoodID?, key: String, loggedAt: Date, amount: EntryAmount) {
        self.foodID = foodID
        self.key = key
        self.loggedAt = loggedAt
        self.amount = amount
    }
}

/// A food the user logged recently, with what they logged last time.
public struct RecentFood<FoodID: Hashable & Sendable>: Hashable, Sendable {
    public var foodID: FoodID
    public var lastAmount: EntryAmount
    public var lastLoggedAt: Date
}

public enum RecentFoods {
    /// How many recent foods the Add Food picker shows.
    public static let defaultLimit = 10

    /// Distinct foods, most recently logged first, each with its latest
    /// amount. Entries whose food was deleted are skipped. Entries logged
    /// at the same instant are ordered by key, so the result doesn't depend
    /// on the order `uses` arrive in.
    public static func rank<FoodID>(_ uses: [LoggedFoodUse<FoodID>], limit: Int = defaultLimit) -> [RecentFood<FoodID>] {
        var seen = Set<FoodID>()
        var ranked: [RecentFood<FoodID>] = []
        for use in newestFirst(uses) {
            guard ranked.count < limit else { break }
            guard let foodID = use.foodID, seen.insert(foodID).inserted else { continue }
            ranked.append(RecentFood(foodID: foodID, lastAmount: use.amount, lastLoggedAt: use.loggedAt))
        }
        return ranked
    }

    /// The amount of the most recently logged of one food's entries.
    public static func lastAmount<FoodID>(in uses: [LoggedFoodUse<FoodID>]) -> EntryAmount? {
        newestFirst(uses).first?.amount
    }

    private static func newestFirst<FoodID>(_ uses: [LoggedFoodUse<FoodID>]) -> [LoggedFoodUse<FoodID>] {
        uses.sorted { ($0.loggedAt, $1.key) > ($1.loggedAt, $0.key) }
    }
}

/// The amount the amount screen starts with.
public enum AmountPrefill {
    /// The amount to start with (`AmountRules.defaultAmount`): the food's
    /// last logged amount, in the unit it was logged in, if it still scales
    /// against the current label (a serving size may have been removed
    /// since); else one of the label's serving, else 100 ml for a per-100 ml
    /// label or a drink, else 100 g, else 100 ml, else one of a named size.
    /// `nil` only when the food can't be logged in any amount.
    public static func initialAmount(lastAmount: EntryAmount?, basis: LabelBasis, servingSizes: [ServingSize], foodName: String? = nil) -> EntryAmount? {
        AmountRules(basis: basis, servings: servingSizes, foodName: foodName).defaultAmount(lastAmount: lastAmount)
    }
}

/// What an amount is scaled against: a label's basis and serving sizes.
public struct FoodLabelScale: Hashable, Sendable {
    public var basis: LabelBasis
    public var servingSizes: [ServingSize]

    public init(basis: LabelBasis, servingSizes: [ServingSize]) {
        self.basis = basis
        self.servingSizes = servingSizes
    }
}

/// Where a re-logged entry's name and nutrition come from.
public enum RelogSource: Hashable, Sendable {
    /// A fresh snapshot of the food's current label, picking up corrections.
    case currentLabel
    /// The source entry's own snapshot.
    case previousSnapshot
}

public enum RelogRule {
    /// The food's current label when the food still exists and the amount
    /// scales against it; otherwise the old entry's snapshot. The amount is
    /// always kept.
    ///
    /// - Parameter currentLabel: the linked food's label, or `nil` if the
    ///   food was deleted.
    public static func source(amount: EntryAmount, currentLabel: FoodLabelScale?) -> RelogSource {
        guard let currentLabel, ServingScaler.canScale(amount, basis: currentLabel.basis, servings: currentLabel.servingSizes) else {
            return .previousSnapshot
        }
        return .currentLabel
    }
}

/// A meal, as the Log Again rules see it.
public struct MealSlot<MealID: Hashable & Sendable>: Hashable, Sendable {
    public var id: MealID
    public var mealType: MealType
    public var timestamp: Date
    /// The logged day, in the meal's own time zone.
    public var day: LoggedDay

    public init(id: MealID, mealType: MealType, timestamp: Date, day: LoggedDay) {
        self.id = id
        self.mealType = mealType
        self.timestamp = timestamp
        self.day = day
    }
}

/// Where Log Again puts something.
public enum LogAgainTarget<MealID: Hashable & Sendable>: Hashable, Sendable {
    /// Add to this existing meal.
    case existing(MealID)
    /// Make a new meal of this type, timestamped now.
    case newMeal(MealType)
}

public enum LogAgainRule {
    /// Where Log Again puts an entry from `source`. An entry already on
    /// today goes back into its own meal as another copy. Otherwise it goes
    /// to the latest of today's meals of the same type, or a new one.
    public static func target<MealID>(forEntryIn source: MealSlot<MealID>, today: LoggedDay, todaysMeals: [MealSlot<MealID>]) -> LogAgainTarget<MealID> {
        if source.day == today {
            return .existing(source.id)
        }
        return target(forMealType: source.mealType, today: today, todaysMeals: todaysMeals)
    }

    /// Today's meal of a type: the latest of today's meals of `mealType`,
    /// or a new one. Meals in `todaysMeals` that aren't on `today` are
    /// ignored.
    public static func target<MealID>(forMealType mealType: MealType, today: LoggedDay, todaysMeals: [MealSlot<MealID>]) -> LogAgainTarget<MealID> {
        let sameType = todaysMeals.filter { $0.day == today && $0.mealType == mealType }
        if let latest = sameType.max(by: { $0.timestamp < $1.timestamp }) {
            return .existing(latest.id)
        }
        return .newMeal(mealType)
    }

    /// Whether a whole meal can be logged again: only from another day.
    /// Copy and Paste covers repeating one of today's meals.
    public static func canLogMealAgain<MealID>(_ meal: MealSlot<MealID>, today: LoggedDay) -> Bool {
        meal.day != today
    }

    /// Where Log Again puts a whole meal, or `nil` if it's on today.
    public static func target<MealID>(forMeal source: MealSlot<MealID>, today: LoggedDay, todaysMeals: [MealSlot<MealID>]) -> LogAgainTarget<MealID>? {
        guard canLogMealAgain(source, today: today) else { return nil }
        return target(forEntryIn: source, today: today, todaysMeals: todaysMeals)
    }
}

public enum PasteRule {
    /// When a pasted meal happens: the source's local time of day (in the
    /// zone it was logged in) on `day`, in `timeZone`. This holds for today
    /// too, even when that time is still to come, so the copy groups with
    /// meals of the same time.
    public static func timestamp(of source: Date, sourceTimeZone: TimeZone, onto day: LoggedDay, timeZone: TimeZone) -> Date {
        var sourceCalendar = Calendar(identifier: .gregorian)
        sourceCalendar.timeZone = sourceTimeZone
        let time = sourceCalendar.dateComponents([.hour, .minute, .second], from: source)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = DateComponents(year: day.year, month: day.month, day: day.day, hour: time.hour, minute: time.minute, second: time.second)
        // A time skipped by a daylight saving change resolves to the next
        // valid time.
        return calendar.date(from: components) ?? day.start(in: timeZone)
    }
}

public enum FavoriteRule {
    /// The favourite flag Save in the food form writes: the form's value
    /// when the user changed it there, otherwise the food's current value,
    /// which another window or iCloud may have changed while the form was
    /// open. `whenOpened` is `nil` for a new food, which takes the form's
    /// value.
    public static func savedValue(form: Bool, whenOpened: Bool?, current: Bool) -> Bool {
        guard let whenOpened, form == whenOpened else { return form }
        return current
    }
}

/// A meal of the day shown, as Move To lists it.
public struct MoveToMeal<ID: Hashable>: Hashable {
    public let id: ID
    public let type: MealType
    /// The time the Log shows for it.
    public let time: Date
    /// Whether it's stored; an empty meal is stored with the moved foods.
    public let isSaved: Bool

    public init(id: ID, type: MealType, time: Date, isSaved: Bool) {
        self.id = id
        self.type = type
        self.time = time
        self.isSaved = isSaved
    }
}

/// One item of a Move To menu.
public struct MoveToTarget<ID: Hashable>: Hashable {
    public let meal: MoveToMeal<ID>
    /// Whether the label adds the meal's time: another meal of the day
    /// has the same name.
    public let showsTime: Bool
    /// Every chosen food is already in this meal: the context menu leaves
    /// it out and the Mac's Food menu disables it.
    public let isCurrent: Bool
    /// The meal type whose ⌃⌘ shortcut (on the Mac) lands on this item.
    public let shortcut: MealType?
}

/// Move To for logged foods: which of the day's meals they can move to.
public enum MoveToRule {
    /// Every meal of the day, in `meals`' order (the Log's), as Move To
    /// targets. `chosenMeals` are the meals the chosen foods are in; when
    /// that's one meal, its item is marked current. A label adds the time
    /// when two of the day's meals share a name. Each meal type's shortcut
    /// lands on its latest saved meal, else its first empty one: the meal a
    /// new food of that type goes into (`EmptyMeals.savedMeal`).
    public static func targets<ID: Hashable>(meals: [MoveToMeal<ID>], chosenMeals: some Sequence<ID>) -> [MoveToTarget<ID>] {
        let chosen = Set(chosenMeals)
        let current = chosen.count == 1 ? chosen.first : nil
        var counts: [MealType: Int] = [:]
        for meal in meals { counts[meal.type, default: 0] += 1 }
        var shortcuts: [ID: MealType] = [:]
        for type in MealType.allCases {
            let ofType = meals.filter { $0.type == type }
            let saved = EmptyMeals.savedMeal(for: type, among: ofType.filter(\.isSaved).map { (id: $0.id, type: $0.type, time: $0.time) })
            if let id = saved ?? ofType.first(where: { !$0.isSaved })?.id {
                shortcuts[id] = type
            }
        }
        return meals.map { meal in
            MoveToTarget(
                meal: meal,
                showsTime: counts[meal.type, default: 0] > 1,
                isCurrent: meal.id == current,
                shortcut: shortcuts[meal.id]
            )
        }
    }
}

/// Where a logged food goes when its meal type or day is changed in the
/// logged-food editor.
public enum MealDestination<ID: Hashable>: Equatable {
    /// The same type on the same day: the food stays in its meal.
    case unchanged
    /// The latest saved meal of that type on that day.
    case existing(ID)
    /// A new meal at this time, stored together with the food.
    case newMeal(Date)
}

public enum MealDestinationRule {
    /// The destination for a food in a meal of `sourceType` at `sourceTime`
    /// (logged in `sourceTimeZone`, on `sourceDay`) moved to `type` on
    /// `day`. With the type and day unchanged it stays put, even if its
    /// meal isn't the latest of its type. Otherwise it joins the latest of
    /// `dayMeals` (the target day's saved meals) of `type`. With none, a
    /// new meal is made: at `unsavedMealTime` when the Log's window shows
    /// an unsaved meal of that type on that day (`EmptyMeals.unsavedMeal`,
    /// which the food fills, as Move To does); else at the source meal's
    /// time of day when the type is unchanged (`PasteRule.timestamp`);
    /// else where the Log's empty meal of that type would be
    /// (`EmptyMeals.time`: the current minute on today, the type's typical
    /// time on other days).
    ///
    /// The Log's rule, not Siri's (`SpokenLogTarget`), whose new meals are
    /// timed differently.
    public static func destination<ID: Hashable>(
        type: MealType,
        day: LoggedDay,
        dayMeals: [(id: ID, type: MealType, time: Date)],
        sourceType: MealType,
        sourceTime: Date,
        sourceTimeZone: TimeZone,
        sourceDay: LoggedDay,
        unsavedMealTime: Date? = nil,
        now: Date,
        timeZone: TimeZone
    ) -> MealDestination<ID> {
        if type == sourceType, day == sourceDay { return .unchanged }
        if let id = EmptyMeals.savedMeal(for: type, among: dayMeals) { return .existing(id) }
        if let unsavedMealTime { return .newMeal(unsavedMealTime) }
        if type == sourceType {
            return .newMeal(PasteRule.timestamp(of: sourceTime, sourceTimeZone: sourceTimeZone, onto: day, timeZone: timeZone))
        }
        return .newMeal(EmptyMeals.time(for: type, on: day, now: now, timeZone: timeZone))
    }
}
