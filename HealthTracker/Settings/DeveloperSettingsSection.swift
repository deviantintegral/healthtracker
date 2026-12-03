#if DEBUG
import HealthStore
import SwiftData
import SwiftUI

/// DEBUG-only tools for checking persistence, undo and (once enabled) iCloud
/// sync with the temporary probe model. Removed with `ProbeRecord` when the
/// real data model lands.
struct DeveloperSettingsSection: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var probes: [ProbeRecord]

    var body: some View {
        Section("Developer") {
            LabeledContent("Probe Records", value: probes.count.formatted())
            Button("Add Probe Record") {
                modelContext.insert(ProbeRecord(label: "Probe \(probes.count + 1)"))
            }
            Button("Delete All Probe Records", role: .destructive) {
                for probe in probes {
                    modelContext.delete(probe)
                }
            }
            .disabled(probes.isEmpty)
        }
    }
}
#endif
