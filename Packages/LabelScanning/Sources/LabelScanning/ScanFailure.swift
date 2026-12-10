import Foundation
import FoundationModels

/// Why a model couldn't read a label or a recipe, in plain words with a
/// next step. The review never shows the system's own error text (rules 6
/// and 8 in `docs/ui-text.md`).
public enum ScanFailureReason: Equatable, Sendable {
    /// More text than the model can take at once.
    case tooMuchText
    /// The model declined the request (a guardrail or a refusal).
    case declined
    /// Too many requests lately.
    case busy
    /// A language the model doesn't read.
    case unsupportedLanguage
    /// A network model (Private Cloud Compute) couldn't be reached.
    case offline
    case other

    /// The reason for an error a model threw.
    public init(_ error: any Error) {
        if let error = error as? LanguageModelError {
            switch error {
            case .contextSizeExceeded: self = .tooMuchText
            case .guardrailViolation, .refusal: self = .declined
            case .rateLimited: self = .busy
            case .unsupportedLanguageOrLocale: self = .unsupportedLanguage
            // Non-exhaustive: cases added later read as `.other`.
            default: self = .other
            }
        } else if let error = error as? URLError,
                  [.notConnectedToInternet, .networkConnectionLost, .dataNotAllowed].contains(error.code) {
            self = .offline
        } else {
            self = .other
        }
    }

    /// For the label review, after a label scan.
    public var labelMessage: String {
        switch self {
        case .tooMuchText: String(localized: "The photos have too much text to read at once. Try a closer photo of the nutrition table, or fill in the form from the photos.")
        case .declined: String(localized: "Apple Intelligence couldn't read these photos. Try other photos, or fill in the form from the photos.")
        case .busy: String(localized: "Apple Intelligence is busy, so the label wasn't read. Try again in a moment, or fill in the form from the photos.")
        case .unsupportedLanguage: String(localized: "Apple Intelligence can't read this label's language. Fill in the form from the photos.")
        case .offline: String(localized: "You're offline, so the label wasn't read. Connect to the internet and try again, or fill in the form from the photos.")
        case .other: String(localized: "The label couldn't be read. Try clearer photos, or fill in the form from the photos.")
        }
    }

    /// For a recipe import, after reading a recipe.
    public var recipeMessage: String {
        switch self {
        case .tooMuchText: String(localized: "The recipe has too much text to read at once. Try fewer photos at a time, or add the ingredients yourself.")
        case .declined: String(localized: "Apple Intelligence couldn't read this recipe. Try other photos, or add the ingredients yourself.")
        case .busy: String(localized: "Apple Intelligence is busy, so the recipe wasn't read. Try again in a moment, or add the ingredients yourself.")
        case .unsupportedLanguage: String(localized: "Apple Intelligence can't read this recipe's language. Add the ingredients yourself.")
        case .offline: String(localized: "You're offline, so the recipe wasn't read. Connect to the internet and try again, or add the ingredients yourself.")
        case .other: String(localized: "The recipe couldn't be read. Try clearer photos, or add the ingredients yourself.")
        }
    }
}
