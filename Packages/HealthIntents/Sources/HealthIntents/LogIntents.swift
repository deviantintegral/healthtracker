import AppIntents
import Foundation
import HealthCore
import HealthStore

/// Logs one or more foods by voice: "Log two eggs and a slice of toast for
/// breakfast". Each item is matched against the user's own foods. An exact,
/// single match is logged straight away; several matches make Siri ask
/// which, and an amount that fits none of the food's servings makes Siri
/// ask how much. Everything goes into one meal in one save, and only once
/// every item is resolved. If any item matches nothing, nothing is logged:
/// Siri names it and offers to open New Food with the name filled in.
/// Nutrition is never estimated.
public struct LogFoodIntent: AppIntent {
    public static let title: LocalizedStringResource = "Log Food"
    public static let description = IntentDescription("Logs foods from your library to a meal.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    /// Runs in the background, and continues in the app only to open New
    /// Food for a food the library doesn't have.
    public static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// Each item is an amount and a food, such as "two eggs".
    @Parameter(title: "Foods", description: "Each food with its amount, such as “two eggs”.")
    public var items: [String]

    @Parameter(title: "Meal")
    public var meal: MealTypeAppEnum?

    @Parameter(title: "Day")
    public var day: Date?

    /// Asked for only when an item matches several foods.
    @Parameter(title: "Food")
    public var choice: FoodEntity?

    /// Asked for only when an item's amount fits none of its servings.
    @Parameter(title: "Amount")
    public var amount: String?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$items)") {
            \.$meal
            \.$day
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let actions = environment.actions()
        let items = items.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !items.isEmpty else { throw SiriIntentError(SiriActionError.nothingToLog.message) }
        var resolved: [SpokenLogItem] = []
        for item in items {
            switch try actions.resolve(item) {
            case .food(let food, let amount):
                resolved.append(SpokenLogItem(food: food, amount: amount))
            case .several(let foods):
                let chosen = try await $choice.requestDisambiguation(
                    among: foods.map(FoodEntity.init),
                    dialog: IntentDialog("Which one did you mean for “\(item)”?")
                )
                guard let food = EntityID.identifier(from: chosen.id).flatMap({ Food.withID($0, in: actions.context) }) else {
                    throw SiriIntentError(SiriActionError.notFound.message)
                }
                // The amount said with the item, else the forms' default.
                if let amount = actions.amount(inItem: item, for: food) {
                    resolved.append(SpokenLogItem(food: food, amount: amount))
                } else {
                    resolved.append(SpokenLogItem(food: food, amount: try await askAmount(for: food, actions: actions)))
                }
            case .needsAmount(let food):
                resolved.append(SpokenLogItem(food: food, amount: try await askAmount(for: food, actions: actions)))
            case .notFound(let name):
                // Log nothing. Siri says which food it couldn't find and
                // offers to continue in the app, where New Food opens with
                // only the name filled in. Declining ends the intent.
                try await continueInForeground(IntentDialog.spoken(SiriAnswers.foodNotFound(name)), alwaysConfirm: true)
                environment.openNewFood(Self.foodName(name))
                return .result(dialog: IntentDialog.spoken(SiriAnswers.openedNewFood(Self.foodName(name))))
            }
        }
        let day = day.map { LoggedDay(date: $0, timeZone: actions.timeZone) }
        let answer = try actions.log(resolved, meal: meal?.mealType, day: day).answer
        return .result(dialog: IntentDialog.spoken(answer))
    }

    @MainActor
    private func askAmount(for food: Food, actions: SiriActions) async throws -> EntryAmount {
        let spoken = try await $amount.requestValue(IntentDialog.spoken(actions.amountQuestion(for: food)))
        guard let amount = actions.amount(answer: spoken, for: food) else {
            throw SiriIntentError(SiriAnswers.amountDoesntFit(food.name))
        }
        return amount
    }

    /// The name to fill in: the item without a leading article.
    static func foodName(_ item: String) -> String {
        let trimmed = item.trimmingCharacters(in: .whitespaces)
        for article in ["a ", "an ", "the ", "some "] where trimmed.lowercased().hasPrefix(article) {
            return String(trimmed.dropFirst(article.count))
        }
        return trimmed
    }
}

/// Logs a weight by voice: "Log my weight, 82.4 kilograms". Siri accepts
/// any mass unit; the answer uses the user's unit. On iPhone the save is
/// synced to Apple Health like any weight entered in the app.
public struct LogWeightIntent: AppIntent {
    public static let title: LocalizedStringResource = "Log Weight"
    public static let description = IntentDescription("Records your body weight.")
    public static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    public static let supportedModes: IntentModes = .background

    @Parameter(title: "Weight")
    public var weight: Measurement<UnitMass>

    @Parameter(title: "Date")
    public var date: Date?

    @Dependency private var environment: HealthIntentsEnvironment

    public init() {}

    public static var parameterSummary: some ParameterSummary {
        Summary("Log weight \(\.$weight)") {
            \.$date
        }
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let kilograms = weight.converted(to: .kilograms).value
        guard kilograms > 0 else { throw SiriIntentError("That weight doesn't look right, so I didn't log it.") }
        let answer = environment.actions().logWeight(kilograms: kilograms, at: date).answer
        return .result(dialog: IntentDialog.spoken(answer))
    }
}

/// An error whose message Siri says as is.
struct SiriIntentError: Error, CustomLocalizedStringResourceConvertible {
    let message: String

    init(_ message: String) {
        self.message = message
    }

    var localizedStringResource: LocalizedStringResource {
        "\(message)"
    }
}

extension IntentDialog {
    /// A dialog that says `text` as is: answers are worded by HealthCore's
    /// `SiriAnswers`, not looked up in a strings table.
    static func spoken(_ text: String) -> IntentDialog {
        IntentDialog("\(text)")
    }
}
