import Foundation

/// Value-type attributes (nutrients, label basis, serving sizes, amounts)
/// are stored as JSON `Data`. That keeps the CloudKit schema stable when the
/// value types grow (a new nutrient needs no schema change) and avoids
/// SwiftData's composite-attribute handling of enums with associated values
/// and dictionaries.
enum StoredJSON {
    static func encode<Value: Encodable>(_ value: Value) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try? encoder.encode(value)
    }

    static func decode<Value: Decodable>(_ type: Value.Type, from data: Data?) -> Value? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
