import CoreTransferable
import SwiftData
import UniformTypeIdentifiers

extension UTType {
    /// A logged food dragged inside the app. Declared in `Info.plist`.
    static let logEntry = UTType(exportedAs: "ca.furrypaws.healthtracker.log-entry", conformingTo: .data)
}

/// What a drag of one logged food carries: its identifier only. A drop
/// resolves it with `FoodEntry.withID`, so a food deleted meanwhile is
/// skipped. Other apps don't accept it.
struct LogEntryDrag: Codable, Transferable {
    let entryID: PersistentIdentifier

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .logEntry)
    }
}
