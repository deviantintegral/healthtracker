import AppIntents
import Foundation
import HealthCore
import HealthStore

// Questions about the log. They only read, answer from the same
// calculations as Today and Trends (`DaySummary`, `TrendLoader`), and need
// an unlocked device like every other intent: health data is never read
// out from the Lock Screen.

/// "How many calories do I have left?"
public struct AskCaloriesLeftIntent: AppIntent {
    public static let title: LocalizedStringResource = "Calories Left"
    public static let description = IntentDescription("Tells you how many calories are left of your goal.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Day")
    public var day: Date?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let actions = environment.actions()
        let answer = try actions.caloriesLeft(on: day.map { LoggedDay(date: $0, timeZone: actions.timeZone) })
        return .result(value: answer, dialog: IntentDialog.spoken(answer))
    }
}

/// "How much protein have I had today?"
public struct AskNutrientTotalIntent: AppIntent {
    public static let title: LocalizedStringResource = "Nutrient Total"
    public static let description = IntentDescription("Tells you a day's total of a nutrient.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Nutrient")
    public var nutrient: NutrientAppEnum

    @Parameter(title: "Day")
    public var day: Date?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Total \(\.$nutrient)") {
            \.$day
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let actions = environment.actions()
        let answer = try actions.nutrientTotal(nutrient.nutrient, on: day.map { LoggedDay(date: $0, timeZone: actions.timeZone) })
        return .result(value: answer, dialog: IntentDialog.spoken(answer))
    }
}

/// "What did I have for breakfast yesterday?"
public struct AskDayLogIntent: AppIntent {
    public static let title: LocalizedStringResource = "What I Ate"
    public static let description = IntentDescription("Tells you what you logged on a day, or for one meal.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Day")
    public var day: Date?

    @Parameter(title: "Meal")
    public var meal: MealTypeAppEnum?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("What I ate") {
            \.$day
            \.$meal
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let actions = environment.actions()
        let answer = try actions.dayLog(on: day.map { LoggedDay(date: $0, timeZone: actions.timeZone) }, meal: meal?.mealType)
        return .result(value: answer, dialog: IntentDialog.spoken(answer))
    }
}

/// "What's my weight trend this month?", "How many calories have I averaged
/// this week?", "What's my latest weight?"
public struct AskTrendIntent: AppIntent {
    public static let title: LocalizedStringResource = "Trend"
    public static let description = IntentDescription("Tells you your weight trend or average calories over a range, or your latest weight.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Trend", default: .weight)
    public var kind: TrendKindAppEnum

    /// Without a range, a weight question answers with the latest weight.
    @Parameter(title: "Range")
    public var range: TrendRangeAppEnum?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("\(\.$kind) trend") {
            \.$range
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let actions = environment.actions()
        let answer: String = switch (kind, range) {
        case (.weight, nil): try actions.latestWeight()
        case (.weight, let range?): try actions.weightTrend(over: range.range)
        case (.calories, let range): try actions.averageCalories(over: range?.range ?? .week)
        }
        return .result(value: answer, dialog: IntentDialog.spoken(answer))
    }
}
