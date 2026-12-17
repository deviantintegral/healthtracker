import HealthCore
import SwiftUI

/// Display units, synced through iCloud when iCloud sync is on
/// (`PreferenceMirror`), otherwise stored per device.
struct UnitsSettingsSection: View {
    @AppStorage(PreferenceKey.bodyWeightUnit) private var bodyWeightUnit: BodyWeightUnit = .localeDefault
    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault

    var body: some View {
        // No header: the pane's (and the welcome page's) title says Units.
        Section {
            Picker("Body Weight", selection: $bodyWeightUnit) {
                ForEach(BodyWeightUnit.allCases) { Text($0.title).tag($0) }
            }
            .accessibilityIdentifier("units-weight")
            Picker("Energy", selection: $energyUnit) {
                ForEach(EnergyUnit.allCases) { Text($0.title).tag($0) }
            }
            .accessibilityIdentifier("units-energy")
        }
    }
}
