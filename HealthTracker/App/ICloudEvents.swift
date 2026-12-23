import CloudKit
import CoreData
import Foundation
import HealthCore
import HealthStore

/// What the system reports about iCloud sync, as plain values: the events of
/// the Core Data mirroring underneath SwiftData, and the account status.
/// It keeps nothing and decides nothing, so anything that follows iCloud can
/// use it.
enum ICloudEvents {
    /// Reports every event of this process, when it starts and when it ends.
    /// Start before the model container is created, or early ones are missed.
    ///
    /// Core Data posts on its own threads, sometimes while the main thread
    /// waits for the store, so `handler` runs there and must not wait for the
    /// main actor. Hopping to it can put events out of order.
    static func observe(_ handler: @escaping @Sendable (ICloudSyncEvent) -> Void) -> any NSObjectProtocol {
        NotificationCenter.default.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: nil
        ) { notification in
            guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event,
                  let kind = kind(event.type)
            else { return }
            handler(ICloudSyncEvent(
                id: event.identifier, kind: kind, start: event.startDate, end: event.endDate,
                succeeded: event.succeeded, error: event.error.map { ICloudErrorFacts($0) }
            ))
        }
    }

    /// `nil` when iCloud can't say. Needs the iCloud entitlement.
    static func accountStatus() async -> CKAccountStatus? {
        try? await CKContainer(identifier: HealthStoreContainer.cloudKitContainerIdentifier).accountStatus()
    }

    private static func kind(_ type: NSPersistentCloudKitContainer.EventType) -> ICloudSyncEvent.Kind? {
        switch type {
        case .setup: .setup
        case .import: .download
        case .export: .upload
        @unknown default: nil
        }
    }
}

extension ICloudErrorFacts {
    /// More than any real error nests.
    private static let depthLimit = 6
    /// Enough to find a cause in a printout that lists every record.
    private static let printoutLimit = 20_000

    /// Copies an error and the ones inside it. A partial failure's errors lose
    /// the IDs of their records here. The keys CloudKit doesn't publish are
    /// only read as text and are `nil` when missing.
    init(_ error: any Error, depth: Int = 0) {
        let error = error as NSError
        let userInfo = error.userInfo
        let partial = userInfo[CKPartialErrorsByItemIDKey] as? [AnyHashable: any Error] ?? [:]
        let goesDeeper = depth < Self.depthLimit
        self.init(
            domain: error.domain,
            code: error.code,
            message: ["ServerErrorDescription", "CKErrorServerDescription", "CKErrorDescription"].lazy
                .compactMap { userInfo[$0] as? String }.first ?? error.localizedDescription,
            requestID: (userInfo["RequestUUID"] as? String) ?? (userInfo["RequestUUID"] as? UUID)?.uuidString,
            container: userInfo["ContainerID"] as? String,
            partialErrors: goesDeeper ? partial.values.map { ICloudErrorFacts($0, depth: depth + 1) } : [],
            underlying: goesDeeper ? error.underlyingErrors.map { ICloudErrorFacts($0, depth: depth + 1) } : [],
            // Core Data can hold the CloudKit error as text in its reason.
            printout: depth == 0 ? String(String(describing: error).prefix(Self.printoutLimit)) : nil
        )
    }
}
