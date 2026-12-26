/// What an environment's exported schema lacks or holds differently. Index
/// options and grants aren't compared, and whatever else the export has is
/// ignored: Production is additive and keeps what older versions used.
public struct CloudKitSchemaComparison: Equatable, Sendable {
    /// Record type names. A deploy adds them.
    public var missingRecordTypes: [String]
    /// `RecordType.field TYPE`, for record types the export has. A deploy adds
    /// them.
    public var missingFields: [String]
    /// Fields whose type or encryption differs. CloudKit can't change either
    /// once deployed, so a deploy can't fix these.
    public var differences: [String]

    public init(expected: CloudKitSchemaFile, export: CloudKitSchemaFile) {
        var missingRecordTypes: [String] = []
        var missingFields: [String] = []
        var differences: [String] = []
        for record in expected.recordTypes {
            guard let found = export.recordTypes.first(where: { $0.name == record.name }) else {
                missingRecordTypes.append(record.name)
                continue
            }
            for field in record.fields {
                let path = "\(record.name).\(field.name)"
                guard let other = found.fields.first(where: { $0.name == field.name }) else {
                    missingFields.append("\(path) \(field.declaredType)")
                    continue
                }
                if field.declaredType != other.declaredType {
                    differences.append("\(path): expected \(field.declaredType), found \(other.declaredType)")
                }
            }
        }
        self.missingRecordTypes = missingRecordTypes.sorted()
        self.missingFields = missingFields.sorted()
        self.differences = differences.sorted()
    }

    /// The tool's exit status. CI reads 3 as "deploy the schema" and 4 as "a
    /// deploy can't fix this", so a difference wins over anything missing.
    public var exitStatus: Int32 {
        if !differences.isEmpty { return 4 }
        return missing.isEmpty ? 0 : 3
    }

    private var missing: [String] {
        missingRecordTypes.map { "Record type \($0)" } + missingFields
    }

    public var text: String {
        if exitStatus == 0 { return "The export has everything in the schema file.\n" }
        return sections.map { title, lines in
            "\(title):\n" + lines.map { "  \($0)\n" }.joined()
        }.joined()
    }

    /// The lists for an issue's body.
    public var markdown: String {
        sections.map { title, lines in
            "### \(title)\n\n" + lines.map { "- \(Self.code($0))\n" }.joined()
        }.joined(separator: "\n")
    }

    private var sections: [(String, [String])] {
        [("Missing", missing), ("Different", differences)].filter { !$0.1.isEmpty }
    }

    /// Names are shown as code, so Markdown leaves their underscores alone.
    private static func code(_ line: String) -> String {
        let prefix = "Record type "
        return line.hasPrefix(prefix) ? "\(prefix)`\(line.dropFirst(prefix.count))`" : "`\(line)`"
    }
}
