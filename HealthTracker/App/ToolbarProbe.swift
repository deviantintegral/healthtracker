import Observation

/// Throwaway instrumentation for issue #34: records when toolbar + actions
/// run and when their sheets appear, on screen for the UI test to read.
@MainActor @Observable
final class ToolbarProbe {
    static let shared = ToolbarProbe()
    var log: [String] = ["start"]
    func note(_ event: String) { log.append(event) }
}
