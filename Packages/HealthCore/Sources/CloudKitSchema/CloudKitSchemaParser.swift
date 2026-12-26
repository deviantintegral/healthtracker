/// Why a schema file couldn't be read. An unknown construct is an error rather
/// than skipped: a field the parser missed would pass every check unseen.
public struct CloudKitSchemaParseError: Error, Equatable, CustomStringConvertible {
    public var line: Int
    /// The line, without its surrounding spaces.
    public var text: String
    public var reason: String

    public var description: String { "line \(line): \(reason): \"\(text)\"" }
}

extension CloudKitSchemaFile {
    private static let indexOptions: Set<String> = ["QUERYABLE", "SEARCHABLE", "SORTABLE"]
    private static let primitiveTypes: Set<String> = [
        "ASSET", "BYTES", "DOUBLE", "INT64", "LOCATION", "NUMBER", "NUMBER PREFERRED AS DOUBLE",
        "NUMBER PREFERRED AS INT64", "REFERENCE", "STRING", "TIMESTAMP",
    ]

    public init(parsing source: String) throws {
        var records: [RecordType] = []
        var names: Set<String> = []
        var isDefined = false
        var open: (record: RecordType, line: Int, text: String)?

        let lines = source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        for (index, rawLine) in lines.enumerated() {
            var text = String(rawLine.drop(while: \.isWhitespace))
            while text.last?.isWhitespace == true { text.removeLast() }
            if text.isEmpty || text.hasPrefix("//") || text.hasPrefix("--") { continue }
            let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
            func failure(_ reason: String) -> CloudKitSchemaParseError {
                CloudKitSchemaParseError(line: index + 1, text: text, reason: reason)
            }

            if !isDefined {
                guard words == ["DEFINE", "SCHEMA"] else { throw failure("expected DEFINE SCHEMA") }
                isDefined = true
            } else if open != nil {
                if words.joined() == ");" {
                    records.append(open!.record)
                    open = nil
                    continue
                }
                var item = text
                if item.hasSuffix(",") { item.removeLast() }
                while item.last?.isWhitespace == true { item.removeLast() }
                if words.first == "GRANT" {
                    // One role ends the grant, so a field after it on the
                    // same line isn't taken for part of it.
                    guard item.split(whereSeparator: \.isWhitespace).dropLast().last == "TO" else {
                        throw failure("unrecognised grant")
                    }
                    open!.record.grants.append(item)
                } else {
                    guard let field = Self.field(item) else { throw failure("unrecognised line") }
                    guard !open!.record.fields.contains(where: { $0.name == field.name }) else {
                        throw failure("duplicate field")
                    }
                    open!.record.fields.append(field)
                }
            } else if words.starts(with: ["RECORD", "TYPE"]) {
                var name = words.dropFirst(2).joined(separator: " ")
                guard name.hasSuffix("(") else { throw failure("unrecognised line") }
                name.removeLast()
                while name.last == " " { name.removeLast() }
                guard let name = Self.unquoted(name) else { throw failure("unrecognised record type name") }
                guard names.insert(name).inserted else { throw failure("duplicate record type") }
                open = (RecordType(name: name, fields: []), index + 1, text)
            } else if !(words.count == 3 && words.starts(with: ["CREATE", "ROLE"]) && words[2].hasSuffix(";")) {
                // Roles are accepted so an export that has them can be read,
                // but nothing here depends on them.
                throw failure("unrecognised line")
            }
        }
        if let open {
            throw CloudKitSchemaParseError(line: open.line, text: open.text, reason: "unterminated record type")
        }
        guard isDefined else {
            throw CloudKitSchemaParseError(line: 1, text: "", reason: "expected DEFINE SCHEMA")
        }
        self.init(recordTypes: records)
    }

    /// `name [ENCRYPTED] type [options]`, or nil when it is anything else.
    private static func field(_ item: String) -> Field? {
        var words = item.split(whereSeparator: \.isWhitespace).map(String.init)
        guard words.count > 1 else { return nil }
        guard let name = unquoted(words.removeFirst()) else { return nil }
        let isEncrypted = words.first == "ENCRYPTED"
        if isEncrypted { words.removeFirst() }
        var options: [String] = []
        while let last = words.last, indexOptions.contains(last) {
            options.insert(words.removeLast(), at: 0)
        }
        let type = words.joined(separator: " ")
        guard isType(type) else { return nil }
        return Field(name: name, type: type, isEncrypted: isEncrypted, options: options)
    }

    private static func isType(_ type: String) -> Bool {
        if type.hasPrefix("LIST<"), type.hasSuffix(">") {
            return primitiveTypes.contains(String(type.dropFirst(5).dropLast()))
        }
        return primitiveTypes.contains(type)
    }

    /// A name without its quotes, or nil when it isn't one. Exports quote
    /// names that aren't plain identifiers, such as `"cloudkit.share"`.
    private static func unquoted(_ name: String) -> String? {
        if name.count > 2, name.hasPrefix("\""), name.hasSuffix("\"") {
            let inner = String(name.dropFirst().dropLast())
            return inner.contains("\"") ? nil : inner
        }
        return isIdentifier(name) ? name : nil
    }

    static func isIdentifier(_ name: String) -> Bool {
        !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
    }
}
