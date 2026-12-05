import Testing
import HealthCore

struct PreferenceSyncRuleTests {
    private let units: Set<String> = ["kg", "lb"]

    private func action(_ event: PreferenceSyncRule.Event, local: String?, cloud: String?) -> PreferenceSyncRule.Action {
        PreferenceSyncRule.action(for: event, local: local, cloud: cloud, validValues: units)
    }

    @Test func startupTakesTheCloudValue() {
        #expect(action(.startup, local: nil, cloud: "lb") == .setLocal("lb"))
        // iCloud wins over this device's explicit choice.
        #expect(action(.startup, local: "kg", cloud: "lb") == .setLocal("lb"))
    }

    @Test func startupUploadsAnExplicitLocalChoiceWhenTheCloudHasNone() {
        #expect(action(.startup, local: "lb", cloud: nil) == .setCloud("lb"))
    }

    @Test func startupWithNeitherValueDoesNothing() {
        // The locale default is never uploaded.
        #expect(action(.startup, local: nil, cloud: nil) == .none)
    }

    @Test func startupIgnoresAnUnknownCloudValue() {
        #expect(action(.startup, local: "kg", cloud: "stone") == .setCloud("kg"))
        #expect(action(.startup, local: nil, cloud: "stone") == .none)
    }

    @Test func aLocalChangeIsUploaded() {
        #expect(action(.localChange, local: "lb", cloud: "kg") == .setCloud("lb"))
        #expect(action(.localChange, local: "lb", cloud: nil) == .setCloud("lb"))
    }

    @Test func aLocalRemovalIsNotUploaded() {
        #expect(action(.localChange, local: nil, cloud: "kg") == .none)
    }

    @Test func aCloudChangeIsDownloaded() {
        #expect(action(.cloudChange, local: "kg", cloud: "lb") == .setLocal("lb"))
        #expect(action(.cloudChange, local: nil, cloud: "lb") == .setLocal("lb"))
    }

    @Test func aCloudChangeToAnUnknownOrMissingValueIsIgnored() {
        // A newer app version's unit, on an older one.
        #expect(action(.cloudChange, local: "kg", cloud: "stone") == .none)
        // Removed in iCloud (for example, an account change): keep the local value.
        #expect(action(.cloudChange, local: "kg", cloud: nil) == .none)
    }

    @Test func anUnknownLocalValueIsNotUploaded() {
        #expect(action(.localChange, local: "stone", cloud: "kg") == .none)
        #expect(action(.startup, local: "stone", cloud: nil) == .none)
    }

    @Test(arguments: [PreferenceSyncRule.Event.startup, .localChange, .cloudChange])
    func equalValuesWriteNothing(event: PreferenceSyncRule.Event) {
        // No echo: a download that lands in UserDefaults isn't uploaded again.
        #expect(action(event, local: "lb", cloud: "lb") == .none)
    }
}
