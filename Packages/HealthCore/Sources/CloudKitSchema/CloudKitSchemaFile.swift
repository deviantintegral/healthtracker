/// A CloudKit schema in the text format `cktool export-schema` writes and
/// `import-schema` reads.
public struct CloudKitSchemaFile: Equatable, Sendable {
    public struct Field: Equatable, Sendable {
        /// Without the quotes that system fields have in the file.
        public var name: String
        /// The type's keywords, such as `STRING` or `LIST<INT64>`.
        public var type: String
        public var isEncrypted: Bool
        /// The index words, such as `QUERYABLE`.
        public var options: [String]

        public init(name: String, type: String, isEncrypted: Bool = false, options: [String] = []) {
            self.name = name
            self.type = type
            self.isEncrypted = isEncrypted
            self.options = options
        }

        /// The type as the file writes it, with `ENCRYPTED` when it is.
        var declaredType: String { isEncrypted ? "ENCRYPTED \(type)" : type }

        var writtenName: String { CloudKitSchemaFile.written(name) }
    }

    public struct RecordType: Equatable, Sendable {
        public var name: String
        public var fields: [Field]
        /// Each `GRANT` line as written, without its comma.
        public var grants: [String]

        public init(name: String, fields: [Field], grants: [String] = []) {
            self.name = name
            self.fields = fields
            self.grants = grants
        }
    }

    public var recordTypes: [RecordType]

    public init(recordTypes: [RecordType]) {
        self.recordTypes = recordTypes
    }

    /// A name as the file writes it. The format only allows a leading
    /// underscore, or anything but letters, digits and underscores, in quotes.
    private static func written(_ name: String) -> String {
        name.hasPrefix("_") || !isIdentifier(name) ? "\"\(name)\"" : name
    }

    /// The file's text. CloudKit drops comments, so `header` only tells a
    /// reader of the committed file where it came from.
    public func rendered(header: [String] = []) -> String {
        var lines = header.map { $0.isEmpty ? "//" : "// \($0)" }
        lines.append("DEFINE SCHEMA")
        for record in recordTypes {
            lines.append("")
            lines.append("    RECORD TYPE \(Self.written(record.name)) (")
            let width = record.fields.map(\.writtenName.count).max() ?? 0
            var items = record.fields.map { field in
                let padding = String(repeating: " ", count: width - field.writtenName.count + 1)
                return field.writtenName + padding + ([field.declaredType] + field.options).joined(separator: " ")
            }
            items += record.grants
            for (index, item) in items.enumerated() {
                lines.append("        \(item)\(index == items.count - 1 ? "" : ",")")
            }
            lines.append("    );")
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
