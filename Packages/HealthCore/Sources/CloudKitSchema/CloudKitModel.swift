/// The synced store's model as plain values, so the schema Core Data's CloudKit
/// mirroring would create can be worked out without Core Data or iCloud.
public struct CloudKitModel: Equatable, Sendable {
    public struct Attribute: Equatable, Sendable {
        public enum ValueType: CaseIterable, Sendable {
            case string, data, integer, double, boolean, date, uuid
        }

        public var name: String
        public var type: ValueType
        public var isEncrypted: Bool

        public init(name: String, type: ValueType, isEncrypted: Bool) {
            self.name = name
            self.type = type
            self.isEncrypted = isEncrypted
        }
    }

    public struct Entity: Equatable, Sendable {
        public var name: String
        public var attributes: [Attribute]
        /// To-many relationships have no field, so only these are listed.
        public var toOneRelationships: [String]

        public init(name: String, attributes: [Attribute], toOneRelationships: [String]) {
            self.name = name
            self.attributes = attributes
            self.toOneRelationships = toOneRelationships
        }
    }

    public var entities: [Entity]

    public init(entities: [Entity]) {
        self.entities = entities
    }
}

extension CloudKitSchemaFile {
    /// The fields CloudKit gives every record type.
    private static let systemFields = [
        Field(name: "___createTime", type: "TIMESTAMP"),
        Field(name: "___createdBy", type: "REFERENCE"),
        Field(name: "___etag", type: "STRING"),
        Field(name: "___modTime", type: "TIMESTAMP"),
        Field(name: "___modifiedBy", type: "REFERENCE"),
        Field(name: "___recordID", type: "REFERENCE"),
    ]

    /// The user record type every container has.
    private static let users = RecordType(
        name: "Users",
        fields: systemFields + [Field(name: "roles", type: "LIST<INT64>")],
        grants: [#"GRANT WRITE TO "_creator""#, #"GRANT READ TO "_world""#])

    /// The schema Core Data creates for `model`, named and typed as its
    /// CloudKit mirroring does it. External storage changes no field.
    public init(model: CloudKitModel) {
        let records = model.entities.map { entity in
            var fields = [
                Self.plain("CD_entityName", "STRING"),
                Self.plain("CD_moveReceipt", "BYTES"),
                Field(name: "CD_moveReceipt_ckAsset", type: "ASSET"),
            ]
            for attribute in entity.attributes {
                fields += Self.fields(for: attribute)
            }
            fields += entity.toOneRelationships.map { Self.plain("CD_\($0)", "STRING") }
            fields.sort { Self.byteOrder($0.name, $1.name) }
            return RecordType(
                name: "CD_\(entity.name)",
                fields: fields + Self.systemFields,
                grants: [
                    #"GRANT WRITE TO "_creator""#, #"GRANT CREATE TO "_icloud""#, #"GRANT READ TO "_world""#,
                ])
        }
        self.init(recordTypes: records.sorted { Self.byteOrder($0.name, $1.name) } + [Self.users])
    }

    /// A string or data value too large for a record goes into an asset field
    /// beside it, which Core Data creates up front.
    private static func fields(for attribute: CloudKitModel.Attribute) -> [Field] {
        let type =
            switch attribute.type {
            case .string, .uuid: "STRING"
            case .data: "BYTES"
            case .integer, .boolean: "INT64"
            case .double: "DOUBLE"
            case .date: "TIMESTAMP"
            }
        let name = "CD_\(attribute.name)"
        // CloudKit can't index an encrypted field.
        var fields = [attribute.isEncrypted ? Field(name: name, type: type, isEncrypted: true) : plain(name, type)]
        if attribute.type == .string || attribute.type == .data {
            fields.append(Field(name: "\(name)_ckAsset", type: "ASSET"))
        }
        return fields
    }

    /// An unencrypted field with the indexes CloudKit adds by default.
    private static func plain(_ name: String, _ type: String) -> Field {
        let search = type == "STRING" ? ["SEARCHABLE"] : []
        return Field(name: name, type: type, options: ["QUERYABLE"] + search + ["SORTABLE"])
    }

    private static func byteOrder(_ first: String, _ second: String) -> Bool {
        first.utf8.lexicographicallyPrecedes(second.utf8)
    }
}
