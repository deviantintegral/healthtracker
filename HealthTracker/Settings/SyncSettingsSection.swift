import SwiftUI
#if HEALTHTRACKER_CLOUDKIT
import CloudKit
import HealthStore
#endif

/// Shows whether this build syncs through iCloud. Sync has no in-app switch;
/// it follows the build flag and the system iCloud account.
struct SyncSettingsSection: View {
    var body: some View {
        Section {
            #if HEALTHTRACKER_CLOUDKIT
            AccountStatusRow()
            #else
            LabeledContent("iCloud Sync", value: "Off")
            #endif
        } header: {
            Text("iCloud")
        } footer: {
            #if HEALTHTRACKER_CLOUDKIT
            Text("Data syncs through your private iCloud database. Sign in to iCloud in System Settings to sync.")
            #else
            Text("iCloud sync is off in this build.")
            #endif
        }
    }
}

#if HEALTHTRACKER_CLOUDKIT
private struct AccountStatusRow: View {
    @State private var status: String = String(localized: "Checking…")

    var body: some View {
        LabeledContent("iCloud Account", value: status)
            .task {
                let container = CKContainer(identifier: HealthStoreContainer.cloudKitContainerIdentifier)
                do {
                    status = Self.describe(try await container.accountStatus())
                } catch {
                    status = String(localized: "Unavailable")
                }
            }
    }

    private static func describe(_ status: CKAccountStatus) -> String {
        switch status {
        case .available: String(localized: "Signed in")
        case .noAccount: String(localized: "No iCloud account")
        case .restricted: String(localized: "Restricted")
        case .temporarilyUnavailable: String(localized: "Temporarily unavailable")
        case .couldNotDetermine: String(localized: "Could not determine")
        @unknown default: String(localized: "Unknown")
        }
    }
}
#endif
