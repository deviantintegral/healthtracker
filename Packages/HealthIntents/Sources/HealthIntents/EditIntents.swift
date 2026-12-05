import AppIntents
import Foundation
import HealthCore
import HealthStore

/// Changes a logged food: "Change that to two servings", "Move the banana
/// to lunch". A field that wasn't mentioned is left alone. The amount is
/// re-scaled from the entry's logged snapshot, like the Log's Edit Amount.
public struct ChangeFoodEntryIntent: AppIntent {
    public static let title: LocalizedStringResource = "Change Logged Food"
    public static let description = IntentDescription("Changes the amount, meal or time of a logged food.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Logged Food")
    public var entry: FoodEntryEntity

    @Parameter(title: "Amount", description: "Such as “two servings” or “150 grams”.")
    public var amount: String?

    @Parameter(title: "Meal")
    public var meal: MealTypeAppEnum?

    @Parameter(title: "Time")
    public var time: Date?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Change \(\.$entry)") {
            \.$amount
            \.$meal
            \.$time
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let actions = environment.actions()
        guard let model = EntityID.identifier(from: entry.id).flatMap({ FoodEntry.withID($0, in: actions.context) }) else {
            throw SiriIntentError(SiriActionError.notFound.message)
        }
        do {
            let answer = try actions.change(model, amount: amount, meal: meal?.mealType, time: time)
            return .result(dialog: IntentDialog.spoken(answer))
        } catch let error as SiriActionError {
            throw SiriIntentError(error.message)
        }
    }
}

/// Deletes a logged food after the user confirms: "Delete the last thing I
/// logged". Its Health samples are deleted at the next sync.
public struct DeleteFoodEntryIntent: AppIntent {
    public static let title: LocalizedStringResource = "Delete Logged Food"
    public static let description = IntentDescription("Deletes a logged food, after asking.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Logged Food")
    public var entry: FoodEntryEntity

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Delete \(\.$entry)")
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let actions = environment.actions()
        guard let model = EntityID.identifier(from: entry.id).flatMap({ FoodEntry.withID($0, in: actions.context) }) else {
            throw SiriIntentError(SiriActionError.notFound.message)
        }
        // Deletes always confirm.
        try await requestConfirmation(
            actionName: .custom(acceptLabel: "Delete", acceptAlternatives: [], denyLabel: "Cancel", denyAlternatives: [], destructive: true),
            dialog: IntentDialog.spoken(actions.deleteQuestion(for: model))
        )
        return .result(dialog: IntentDialog.spoken(actions.delete(model)))
    }
}

/// Changes a weight entered in the app. Weights from Apple Health are
/// read-only, and Siri says so.
public struct ChangeWeightIntent: AppIntent {
    public static let title: LocalizedStringResource = "Change Weight"
    public static let description = IntentDescription("Changes a weight you recorded in HealthTracker.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Weight Entry")
    public var entry: WeightEntryEntity

    @Parameter(title: "New Weight")
    public var weight: Measurement<UnitMass>?

    @Parameter(title: "Date")
    public var date: Date?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Change \(\.$entry)") {
            \.$weight
            \.$date
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let actions = environment.actions()
        guard let model = EntityID.identifier(from: entry.id).flatMap({ WeightEntry.withID($0, in: actions.context) }) else {
            throw SiriIntentError(SiriActionError.notFound.message)
        }
        do {
            let kilograms = weight.map { $0.converted(to: .kilograms).value }
            let answer = try actions.change(model, kilograms: kilograms, date: date)
            return .result(dialog: IntentDialog.spoken(answer))
        } catch let error as SiriActionError {
            throw SiriIntentError(error.message)
        }
    }
}

/// Deletes a weight entered in the app, after the user confirms. Weights
/// from Apple Health are refused before asking.
public struct DeleteWeightIntent: AppIntent {
    public static let title: LocalizedStringResource = "Delete Weight"
    public static let description = IntentDescription("Deletes a weight you recorded in HealthTracker, after asking.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Weight Entry")
    public var entry: WeightEntryEntity

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Delete \(\.$entry)")
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let actions = environment.actions()
        guard let model = EntityID.identifier(from: entry.id).flatMap({ WeightEntry.withID($0, in: actions.context) }) else {
            throw SiriIntentError(SiriActionError.notFound.message)
        }
        do {
            let question = try actions.deleteQuestion(for: model)
            try await requestConfirmation(
                actionName: .custom(acceptLabel: "Delete", acceptAlternatives: [], denyLabel: "Cancel", denyAlternatives: [], destructive: true),
                dialog: IntentDialog.spoken(question)
            )
            return .result(dialog: IntentDialog.spoken(try actions.delete(model)))
        } catch let error as SiriActionError {
            throw SiriIntentError(error.message)
        }
    }
}
