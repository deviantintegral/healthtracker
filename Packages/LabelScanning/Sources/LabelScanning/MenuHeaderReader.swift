import HealthCore

/// A column header of a restaurant menu that the fixed rules don't
/// recognise, with a few of its cells to say what it might be.
public struct MenuHeaderQuestion: Equatable, Sendable {
    /// The most cells sent with a header.
    public static let sampleLimit = 3

    public var header: String
    /// Cells from the column, at most `sampleLimit`.
    public var samples: [String]

    public init(header: String, samples: [String]) {
        self.header = header
        self.samples = Array(samples.prefix(Self.sampleLimit))
    }
}

/// Says which nutrient an unrecognised column holds. It never reads a value.
/// The seam between menu import and a language model: tests and UI tests
/// use stubs.
public protocol MenuHeaderReader: Sendable {
    /// The nutrient for each header, keyed by the header; a header that
    /// holds no nutrient is absent.
    func suggestions(for questions: [MenuHeaderQuestion]) async throws -> [String: Nutrient]
}

/// Canned suggestions for tests and the app's stub mode: "Roughage (g)" is
/// fibre, and every other header holds no nutrient.
public struct StubMenuHeaderReader: MenuHeaderReader {
    public init() {}

    public func suggestions(for questions: [MenuHeaderQuestion]) async throws -> [String: Nutrient] {
        var suggestions: [String: Nutrient] = [:]
        for question in questions where question.header == "Roughage (g)" {
            suggestions[question.header] = .dietaryFiber
        }
        return suggestions
    }
}

/// What menu import got for its unrecognised headers.
public enum MenuHeaderSuggestions: Equatable, Sendable {
    /// Keyed by header. Empty when there's nothing to suggest, including
    /// when every model failed.
    case suggestions([String: Nutrient])
    /// No model can run, so the headers weren't read.
    case unavailable(ScanUnavailableReason)
}

/// Asks a model about unrecognised menu headers, choosing the model as label
/// scanning does. A model error never fails the import.
public struct MenuHeaderSuggester: Sendable {
    private let models: [ScanModel]

    /// - Parameter models: the on-device model, plus Private Cloud Compute
    ///   when the app was built with it. Models without a menu header
    ///   reader are skipped.
    public init(models: [ScanModel]) {
        self.models = models.filter { $0.menuHeaderReader != nil }
    }

    public func suggest(for questions: [MenuHeaderQuestion]) async -> MenuHeaderSuggestions {
        guard !questions.isEmpty else { return .suggestions([:]) }
        let tiers: [ModelTier]
        switch ModelTierSelector.tiers(
            privateCloudCompute: models.first { $0.tier == .privateCloudCompute }?.availability,
            onDevice: models.first { $0.tier == .onDevice }?.availability ?? .unavailable(.other)
        ) {
        case .success(let selected): tiers = selected
        case .failure(let reason): return .unavailable(reason)
        }

        for tier in tiers {
            guard let reader = models.first(where: { $0.tier == tier })?.menuHeaderReader else { continue }
            if let suggestions = try? await reader.suggestions(for: questions) {
                return .suggestions(suggestions)
            }
        }
        return .suggestions([:])
    }
}
