import Observation
import SwiftUI

/// Throwaway instrumentation for issue #34: records when toolbar + actions
/// run and when their sheets appear. Deliberately not observable, so noting
/// an event doesn't re-render any view; `ToolbarProbeLabel` polls it.
@MainActor
final class ToolbarProbe {
    static let shared = ToolbarProbe()
    var log: [String] = ["start"]
    func note(_ event: String) {
        log.append(event)
        // Probe A: invalidate RootView in the same update as the action.
        if event.hasSuffix("-action"), UserDefaults.standard.bool(forKey: "probe-rerender") {
            ProbeRerender.shared.count += 1
        }
    }
}

/// Read by RootView's body, so changing it re-renders RootView.
@MainActor @Observable
final class ProbeRerender {
    static let shared = ProbeRerender()
    var count = 0
}

struct ToolbarProbeLabel: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            Text(ToolbarProbe.shared.log.joined(separator: ","))
                .font(.system(size: 6))
                .accessibilityIdentifier("toolbar-probe")
        }
    }
}
