import CryptoKit
import Foundation

/// Sync identifiers for rows that existed before Health sync, derived from
/// the rows' own synced values so every device migrating the same rows
/// picks the same identifiers. With iCloud on, two devices that each drew a
/// random identifier would write the same food or weight to Health twice.
enum MigrationSyncID {
    /// A fixed namespace for HealthTracker's name-based UUIDs.
    static let namespace = UUID(uuidString: "6F3C2B1E-5A47-4D8E-9C61-2B7E4A90D3F5")!

    /// A food entry's canonical values: its creation time and name. They are
    /// set when the entry is logged and never change; the amount is left
    /// out, as an edit to it may still be syncing.
    static func foodEntryKey(createdAt: Date, name: String) -> String {
        "food|\(seconds(createdAt))|\(name)"
    }

    /// A weight's canonical values: its time and kilograms. The note is
    /// left out, as an edit to it may still be syncing.
    static func weightKey(timestamp: Date, kilograms: Double) -> String {
        "weight|\(seconds(timestamp))|\(kilograms)"
    }

    /// One identifier per key, in `keys` order. Equal keys (rows that can't
    /// be told apart) are numbered in turn before hashing, so each row gets
    /// its own identifier and every device produces the same set.
    static func identifiers(for keys: [String]) -> [UUID] {
        var seen: [String: Int] = [:]
        return keys.map { key in
            let index = seen[key, default: 0]
            seen[key] = index + 1
            return nameBased(key + "|" + String(index))
        }
    }

    /// A name-based UUID, version 5 (RFC 9562, section 5.5): SHA-1 of the
    /// namespace and the name's UTF-8 bytes, with the version and variant
    /// bits set.
    static func nameBased(_ name: String, namespace: UUID = namespace) -> UUID {
        var hash = Insecure.SHA1()
        withUnsafeBytes(of: namespace.uuid) { hash.update(bufferPointer: $0) }
        hash.update(data: Data(name.utf8))
        var bytes = Array(hash.finalize().prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    /// Whole seconds since 1970, rounded down. CloudKit keeps dates only to
    /// the millisecond (whether it rounds or truncates isn't documented), so
    /// the device that created a row and one that received it through iCloud
    /// can hold dates up to a millisecond apart. Whole seconds give both the
    /// same key unless that millisecond straddles a second boundary (about 1
    /// in 1,000 rows). Rows that share a second are told apart by name and
    /// value, then numbered.
    private static func seconds(_ date: Date) -> Int64 {
        Int64(date.timeIntervalSince1970.rounded(.down))
    }
}
