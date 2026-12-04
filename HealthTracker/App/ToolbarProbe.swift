import SwiftUI

/// Throwaway instrumentation for issue #34: records when toolbar + actions
/// run and when their sheets appear. Deliberately not observable, so noting
/// an event doesn't re-render any view; `ToolbarProbeLabel` polls it.
@MainActor
final class ToolbarProbe {
    static let shared = ToolbarProbe()
    var log: [String] = ["start"]
    func note(_ event: String) { log.append(event) }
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
