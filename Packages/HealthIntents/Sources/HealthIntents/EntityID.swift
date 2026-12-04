import Foundation
import SwiftData

/// Entity identifiers are the model's `PersistentIdentifier`, encoded as a
/// string. They are stable on a device once the model is saved, and they
/// can be computed for a deleted model from a save notification, which the
/// Spotlight indexer needs to remove it.
public enum EntityID {
    public static func string(for id: PersistentIdentifier) -> String {
        // Encoding a PersistentIdentifier can't fail: it's plain Codable data.
        let data = (try? JSONEncoder().encode(id)) ?? Data()
        return data.base64EncodedString()
    }

    public static func identifier(from string: String) -> PersistentIdentifier? {
        guard let data = Data(base64Encoded: string) else { return nil }
        return try? JSONDecoder().decode(PersistentIdentifier.self, from: data)
    }
}
