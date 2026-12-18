import CoreGraphics
import Foundation

/// Where the model runs.
public enum ModelTier: String, Sendable {
    /// Apple's on-device model. Nothing leaves the device.
    case onDevice
    /// Apple's Private Cloud Compute model. Only in builds with
    /// `HEALTHTRACKER_PCC`; sends the photos to Apple's servers.
    case privateCloudCompute
}

/// Why no model can scan, in terms the review form can explain.
public enum ScanUnavailableReason: Error, Equatable, Sendable {
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case other

    public var message: String {
        switch self {
        case .deviceNotEligible: String(localized: "This device doesn’t support Apple Intelligence, so the label wasn’t read. Fill in the form from the photos.")
        case .appleIntelligenceNotEnabled: String(localized: "Apple Intelligence is turned off, so the label wasn’t read. Turn it on in Settings, or fill in the form from the photos.")
        case .modelNotReady: String(localized: "Apple Intelligence is still getting ready, so the label wasn’t read. Try again later, or fill in the form from the photos.")
        case .other: String(localized: "Apple Intelligence isn’t available right now, so the label wasn’t read. Fill in the form from the photos.")
        }
    }

    /// The same cause, said before anything is read (the photo step's
    /// notice): the photos wait in To Review. `message` says it after a
    /// read that couldn’t happen.
    public var messageBeforeReading: String {
        switch self {
        case .deviceNotEligible: String(localized: "This device doesn’t support Apple Intelligence, so labels can’t be read here. The photos will wait in To Review.")
        case .appleIntelligenceNotEnabled: String(localized: "Apple Intelligence is turned off, so labels can’t be read now. The photos will wait in To Review.")
        case .modelNotReady: String(localized: "Apple Intelligence is still getting ready, so labels can’t be read yet. The photos will wait in To Review.")
        case .other: String(localized: "Apple Intelligence isn’t available right now, so labels can’t be read. The photos will wait in To Review.")
        }
    }

    /// Whether the system settings can fix it.
    public var canOpenSettings: Bool { self == .appleIntelligenceNotEnabled }
}

public enum ModelAvailability: Equatable, Sendable {
    case available
    case unavailable(ScanUnavailableReason)
}

/// Picks which models to try, in order.
public enum ModelTierSelector {
    /// - Parameters:
    ///   - privateCloudCompute: nil unless the app was built with PCC.
    ///   - onDevice: the on-device model's availability.
    /// - Returns: PCC first when it's available (larger context, better
    ///   reasoning), then on-device as the fallback; or why neither can run.
    public static func tiers(privateCloudCompute: ModelAvailability?, onDevice: ModelAvailability) -> Result<[ModelTier], ScanUnavailableReason> {
        var tiers: [ModelTier] = []
        if privateCloudCompute == .available { tiers.append(.privateCloudCompute) }
        if onDevice == .available { tiers.append(.onDevice) }
        if !tiers.isEmpty { return .success(tiers) }
        if case .unavailable(let reason) = onDevice { return .failure(reason) }
        return .failure(.other)
    }
}

/// How much to put in the prompt.
public struct PromptPlan: Equatable, Sendable {
    public var includeFront: Bool
    public var includePanel: Bool
    /// Longest side images are scaled to; nil sends them as they are.
    public var maxImageSide: Int?

    public init(includeFront: Bool, includePanel: Bool, maxImageSide: Int?) {
        self.includeFront = includeFront
        self.includePanel = includePanel
        self.maxImageSide = maxImageSide
    }

    public static let textOnly = PromptPlan(includeFront: false, includePanel: false, maxImageSide: nil)

    public var hasImages: Bool { includeFront || includePanel }
}

/// Keeps a prompt within the model's context window: photos are scaled down
/// or dropped, largest first, until the prompt fits. OCR text always goes in.
public enum PromptBudget {
    /// Tokens kept free for the instructions, the output schema and the
    /// response. Recipe import also caps the text it sends at
    /// HealthCore's `RecipePageText.modelTextLimit` characters.
    public static let reservedTokens = 2_000

    /// Prompt shapes to try, best first.
    ///
    /// When OCR found the panel's table, full-size photos add little, so
    /// they start downscaled. The front photo is dropped before the panel:
    /// its text already comes from OCR.
    public static func candidates(hasFront: Bool, hasPanel: Bool, panelHasTable: Bool) -> [PromptPlan] {
        let sides: [Int?] = panelHasTable ? [1024, 768] : [nil, 1024, 768]
        var imageSets: [(front: Bool, panel: Bool)] = []
        if hasFront && hasPanel { imageSets.append((true, true)) }
        if hasPanel { imageSets.append((false, true)) } else if hasFront { imageSets.append((true, false)) }

        var plans: [PromptPlan] = []
        for set in imageSets {
            for side in sides {
                plans.append(PromptPlan(includeFront: set.front, includePanel: set.panel, maxImageSide: side))
            }
        }
        return plans + [.textOnly]
    }

    /// The first candidate that fits `contextSize`. When counting fails
    /// (some models can't count image tokens), the smallest plan that still
    /// has a photo is used.
    public static func choose(
        from candidates: [PromptPlan],
        contextSize: Int,
        tokenCount: (PromptPlan) async throws -> Int
    ) async -> PromptPlan {
        let limit = contextSize - reservedTokens
        for candidate in candidates {
            do {
                if try await tokenCount(candidate) <= limit { return candidate }
            } catch {
                return candidates.last(where: \.hasImages) ?? .textOnly
            }
        }
        return .textOnly
    }
}

/// A prompt plan with its photos scaled as it says, ready to send.
public struct PlannedPrompt: Sendable {
    public var plan: PromptPlan
    /// The front photo, scaled to the plan's size; nil when the plan
    /// leaves it out.
    public var front: LabelPhoto?
    /// The panel photo, scaled to the plan's size; nil when the plan
    /// leaves it out.
    public var panel: LabelPhoto?

    public init(plan: PromptPlan, front: LabelPhoto?, panel: LabelPhoto?) {
        self.plan = plan
        self.front = front
        self.panel = panel
    }
}

extension PromptBudget {
    /// The plan `choose` picks for `input`, with its photos. Each photo is
    /// scaled at most once per size, however many candidates are counted,
    /// and the chosen plan keeps the images it was counted with.
    ///
    /// - Parameters:
    ///   - scale: makes a photo's copy with the given longest side
    ///     (`LabelImage.downscaled`; tests count the calls).
    ///   - tokenCount: counts a candidate's prompt with its photos. Without
    ///     it, the best candidate is sent as is (for large-context models).
    public static func plan(
        for input: LabelReaderInput,
        contextSize: Int,
        scale: (CGImage, Int) -> CGImage = { LabelImage.downscaled($0, longestSide: $1) },
        tokenCount: ((PlannedPrompt) async throws -> Int)?
    ) async -> PlannedPrompt {
        let candidates = candidates(
            hasFront: input.front != nil,
            hasPanel: input.panel != nil,
            panelHasTable: input.panelText.tableRows.count >= 4
        )
        var scaledFront: [Int: LabelPhoto] = [:]
        var scaledPanel: [Int: LabelPhoto] = [:]
        func sized(_ photo: LabelPhoto, _ side: Int?, _ cache: inout [Int: LabelPhoto]) -> LabelPhoto {
            guard let side else { return photo }
            if let scaled = cache[side] { return scaled }
            let scaled = LabelPhoto(scale(photo.image, side))
            cache[side] = scaled
            return scaled
        }
        func prompt(for plan: PromptPlan) -> PlannedPrompt {
            PlannedPrompt(
                plan: plan,
                front: plan.includeFront ? input.front.map { sized($0, plan.maxImageSide, &scaledFront) } : nil,
                panel: plan.includePanel ? input.panel.map { sized($0, plan.maxImageSide, &scaledPanel) } : nil
            )
        }
        guard let tokenCount else { return prompt(for: candidates[0]) }
        let chosen = await choose(from: candidates, contextSize: contextSize) { plan in
            try await tokenCount(prompt(for: plan))
        }
        // Its photos come from the cache.
        return prompt(for: chosen)
    }
}
