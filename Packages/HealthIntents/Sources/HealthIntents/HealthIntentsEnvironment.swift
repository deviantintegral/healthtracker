import AppIntents
import Foundation
import HealthCore
import SwiftData

/// What the intents need from the running app. The app registers one at
/// launch with `HealthIntentsEnvironment.register(_:)`; intents and queries
/// read it with `@Dependency`. Intents run in the app process, so they share
/// its container (and with it iCloud sync and the Health sync coordinator's
/// save hook).
public final class HealthIntentsEnvironment: Sendable {
    public let container: ModelContainer
    /// The user's display units, read when an answer is worded (they can
    /// change while the app runs).
    public let units: @Sendable () -> SiriAnswers.Units
    /// Opens the New Food form with this name filled in, in the frontmost
    /// window.
    public let openNewFood: @MainActor @Sendable (String) -> Void

    public init(
        container: ModelContainer,
        units: @escaping @Sendable () -> SiriAnswers.Units,
        openNewFood: @escaping @MainActor @Sendable (String) -> Void
    ) {
        self.container = container
        self.units = units
        self.openNewFood = openNewFood
    }

    /// Makes `environment` available to every intent and query.
    @MainActor
    public static func register(_ environment: HealthIntentsEnvironment) {
        AppDependencyManager.shared.add(dependency: environment)
    }

    /// The actions on the app's main context, with the current units.
    @MainActor
    func actions(now: Date = .now, timeZone: TimeZone = .current) -> SiriActions {
        SiriActions(context: container.mainContext, now: now, timeZone: timeZone, units: units())
    }
}
