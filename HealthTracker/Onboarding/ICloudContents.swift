import CloudKit
import Foundation
import HealthCore
import HealthStore

/// Asks iCloud which of the user's records it holds, so a first launch knows
/// when all of them are here. Read-only: it lists the changes in the zone Core
/// Data mirrors to, with no fields (`desiredKeys: []`), so it gets each
/// record's name and type and never a value. It keeps its own place in the
/// list, which doesn't affect the mirroring's.
///
/// A list of changes needs no index, unlike a query, which the deployed
/// schema has none for.
@MainActor
final class ICloudContents {
    enum Answer {
        /// How many records iCloud holds of each type; none when it is empty.
        case holds([String: Int])
        /// Offline or busy. Ask again after this many seconds, or as usual.
        case tryLater(TimeInterval?)
        /// iCloud won't say, and asking again soon won't help.
        case refused
    }

    /// The zone and record names `NSPersistentCloudKitContainer` uses are in
    /// Apple's "Reading CloudKit Records for Core Data".
    private static let zone = CKRecordZone.ID(
        zoneName: "com.apple.coredata.cloudkit.zone", ownerName: CKCurrentUserDefaultName)

    private let container = CKContainer(identifier: HealthStoreContainer.cloudKitContainerIdentifier)
    private var inventory = ICloudInventory()
    private var token: CKServerChangeToken?

    func account() async -> ICloudAccount {
        guard let status = try? await container.accountStatus() else { return .unknown }
        switch status {
        case .available: return .available
        case .noAccount, .restricted: return .unavailable
        case .couldNotDetermine, .temporarilyUnavailable: return .unknown
        @unknown default: return .unknown
        }
    }

    /// Everything iCloud holds the first time, then what changed since.
    func refresh() async -> Answer {
        do {
            var moreComing = true
            while moreComing {
                try Task.checkCancellation()
                let page = try await nextPage()
                inventory.apply(changed: page.changed, deleted: page.deleted)
                token = page.token
                moreComing = page.moreComing
            }
            return .holds(inventory.counts)
        } catch let error as CKError {
            return answer(to: error)
        } catch {
            return .tryLater(nil)
        }
    }

    private struct Page: Sendable {
        let changed: [(name: String, type: String)]
        let deleted: [String]
        let token: CKServerChangeToken
        let moreComing: Bool
    }

    private func nextPage() async throws -> Page {
        // Someone is waiting, and without limits a request can wait for a
        // network for days.
        let configuration = CKOperation.Configuration()
        configuration.qualityOfService = .userInitiated
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        let (zone, token) = (Self.zone, token)
        return try await container.privateCloudDatabase.configuredWith(configuration: configuration) { database in
            let changes = try await database.recordZoneChanges(inZoneWith: zone, since: token, desiredKeys: [])
            return Page(
                changed: changes.modificationResultsByID.compactMap { id, result in
                    (try? result.get()).map { (id.recordName, $0.record.recordType) }
                },
                deleted: changes.deletions.map(\.recordID.recordName),
                token: changes.changeToken,
                moreComing: changes.moreComing)
        }
    }

    private func answer(to error: CKError) -> Answer {
        let code = (error.partialErrorsByItemID?[Self.zone] as? CKError)?.code ?? error.code
        switch code {
        case .zoneNotFound, .userDeletedZone:
            // No device has uploaded anything, or the user deleted it all.
            startOver()
            return .holds([:])
        case .changeTokenExpired:
            startOver()
            return .tryLater(nil)
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy,
             .serverResponseLost, .operationCancelled, .accountTemporarilyUnavailable, .notAuthenticated:
            // Not signed in is the account status's to report.
            return .tryLater(error.retryAfterSeconds)
        default:
            return .refused
        }
    }

    private func startOver() {
        inventory = ICloudInventory()
        token = nil
    }
}
