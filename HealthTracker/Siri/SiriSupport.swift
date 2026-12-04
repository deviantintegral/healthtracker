import AppIntents
import Foundation
import HealthCore
import HealthIntents
import Observation
import SwiftData

/// Lists the intents package so its intents, entities and enums are part of
/// the app's App Intents metadata.
struct HealthTrackerIntentsPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [HealthIntentsPackage.self]
    }
}

/// Requests from Siri that the UI carries out. One for the app: the
/// frontmost window claims each request.
@Observable
@MainActor
final class SiriRequests {
    static let shared = SiriRequests()

    /// Environment variable UI tests set to simulate Siri's "add it"
    /// answer after a food wasn't found. An environment value, not a
    /// launch argument, because the simulator splits launch arguments like
    /// a shell, so a name with an apostrophe ("Grandma's …") would
    /// swallow the arguments after it.
    static let newFoodEnvironmentKey = "SIRI_NEW_FOOD"

    /// A name to open New Food with, until a window claims it.
    private(set) var pendingNewFoodName: String?

    func requestNewFood(named name: String) {
        pendingNewFoodName = name
    }

    /// Takes the pending name, so only one window shows the form.
    func claimNewFood() -> String? {
        defer { pendingNewFoodName = nil }
        return pendingNewFoodName
    }

    /// Under `-ui-testing`, `SIRI_NEW_FOOD=<name>` requests New Food as
    /// Siri would.
    func requestFromUITestEnvironment(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        guard arguments.contains(AppStore.uiTestingArgument),
              let name = environment[Self.newFoodEnvironmentKey], !name.isEmpty
        else { return }
        requestNewFood(named: name)
    }
}

/// Connects the intents to the running app: the shared container, the
/// user's units and the New Food route, and keeps the Spotlight index up
/// to date.
enum SiriSetup {
    @MainActor
    static func start(container: ModelContainer) -> SpotlightIndexer {
        HealthIntentsEnvironment.register(HealthIntentsEnvironment(
            container: container,
            units: { spokenUnits },
            openNewFood: { SiriRequests.shared.requestNewFood(named: $0) }
        ))
        let indexer = SpotlightIndexer(container: container, units: { spokenUnits })
        indexer.start()
        SiriRequests.shared.requestFromUITestEnvironment()
        return indexer
    }

    /// The display units Siri answers in: the same per-device preferences
    /// as the app's screens.
    static var spokenUnits: SiriAnswers.Units {
        SiriAnswers.Units(
            energy: EnergyUnit.current,
            weight: BodyWeightUnit.current == .pounds ? .pounds : .kilograms,
            locale: .current
        )
    }
}
