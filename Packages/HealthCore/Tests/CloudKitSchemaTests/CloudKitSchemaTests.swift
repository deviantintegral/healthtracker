import Foundation
import Testing

@testable import CloudKitSchema

private let systemFields = """
            "___createTime"        TIMESTAMP,
            "___createdBy"         REFERENCE,
            "___etag"              STRING,
            "___modTime"           TIMESTAMP,
            "___modifiedBy"        REFERENCE,
            "___recordID"          REFERENCE,
    """

/// What `cktool export-schema` writes.
private let sample = """
    DEFINE SCHEMA

        RECORD TYPE CD_Meal (
            CD_entityName          STRING QUERYABLE SEARCHABLE SORTABLE,
            CD_mealTypeRaw         ENCRYPTED STRING,
            CD_mealTypeRaw_ckAsset ASSET,
            CD_moveReceipt         BYTES QUERYABLE SORTABLE,
            CD_moveReceipt_ckAsset ASSET,
            CD_timestamp           ENCRYPTED TIMESTAMP,
    \(systemFields)
            GRANT WRITE TO "_creator",
            GRANT CREATE TO "_icloud",
            GRANT READ TO "_world"
        );

        RECORD TYPE Users (
    \(systemFields)
            roles                  LIST<INT64>,
            GRANT WRITE TO "_creator",
            GRANT READ TO "_world"
        );

    """

private func schema(_ types: [String: [String]]) throws -> CloudKitSchemaFile {
    let records = types.sorted { $0.key < $1.key }.map { name, fields in
        "RECORD TYPE \(name) (\n\(fields.joined(separator: ",\n"))\n);"
    }
    return try CloudKitSchemaFile(parsing: (["DEFINE SCHEMA"] + records).joined(separator: "\n"))
}

@Suite struct CloudKitSchemaFileTests {
    @Test func anExportRoundTrips() throws {
        let file = try CloudKitSchemaFile(parsing: sample)

        #expect(file.recordTypes.map(\.name) == ["CD_Meal", "Users"])
        let meal = file.recordTypes[0]
        #expect(meal.fields.count == 12)
        #expect(
            meal.fields[0]
                == .init(name: "CD_entityName", type: "STRING", options: ["QUERYABLE", "SEARCHABLE", "SORTABLE"]))
        #expect(meal.fields[1] == .init(name: "CD_mealTypeRaw", type: "STRING", isEncrypted: true))
        #expect(meal.fields[6].name == "___createTime")
        #expect(meal.grants.last == #"GRANT READ TO "_world""#)
        #expect(try CloudKitSchemaFile(parsing: file.rendered()) == file)
        #expect(try CloudKitSchemaFile(parsing: file.rendered(header: ["Generated.", ""])) == file)
        #expect(file.rendered(header: ["Generated."]).hasPrefix("// Generated.\nDEFINE SCHEMA\n\n    RECORD TYPE"))
    }

    @Test func commentsRolesSpacingAndLongTypesAreAccepted() throws {
        let file = try CloudKitSchemaFile(
            parsing: """
                // A comment
                -- Another

                DEFINE   SCHEMA
                CREATE ROLE editor;
                RECORD TYPE A(
                  b   NUMBER PREFERRED AS INT64 SORTABLE ,
                  c ENCRYPTED   LIST<STRING>
                ) ;
                """)

        #expect(
            file.recordTypes[0].fields == [
                .init(name: "b", type: "NUMBER PREFERRED AS INT64", options: ["SORTABLE"]),
                .init(name: "c", type: "LIST<STRING>", isEncrypted: true),
            ])
    }

    /// `cktool export-schema` wrote this after Core Data created the SchemaV17
    /// schema in Development. Rendering must give back its exact text.
    @Test func aRealExportRoundTripsExactly() throws {
        let url = try #require(
            Bundle.module.url(forResource: "development-export", withExtension: "ckdb", subdirectory: "Fixtures"))
        let text = try String(contentsOf: url, encoding: .utf8)
        let file = try CloudKitSchemaFile(parsing: text)
        #expect(file.recordTypes.count == 13)
        #expect(file.unencryptedFields() == [])
        #expect(file.rendered() == text)
    }

    /// Containers that share records have this type, whose name must be quoted.
    @Test func quotedRecordTypeNamesRoundTrip() throws {
        let text = """
            DEFINE SCHEMA

                RECORD TYPE "cloudkit.share" (
                    "cloudkit.title" STRING,
                    GRANT READ TO "_world"
                );

            """
        let file = try CloudKitSchemaFile(parsing: text)
        #expect(file.recordTypes[0].name == "cloudkit.share")
        #expect(file.recordTypes[0].fields[0].name == "cloudkit.title")
        #expect(file.rendered() == text)
    }

    @Test func anEmptyExportIsValid() throws {
        let file = try CloudKitSchemaFile(parsing: "DEFINE SCHEMA\n")

        #expect(file.recordTypes.isEmpty)
        #expect(file.rendered() == "DEFINE SCHEMA\n")
    }

    @Test(arguments: [
        ("", 1, ""),
        ("RECORD TYPE A (\n);", 1, "RECORD TYPE A ("),
        ("DEFINE SCHEMA\nnonsense", 2, "nonsense"),
        ("DEFINE SCHEMA\nRECORD TYPE A (\n    b WIBBLE\n);", 3, "b WIBBLE"),
        ("DEFINE SCHEMA\nRECORD TYPE A (\n    b STRING INDEXED\n);", 3, "b STRING INDEXED"),
        ("DEFINE SCHEMA\nRECORD TYPE A (\n    b STRING", 2, "RECORD TYPE A ("),
        ("DEFINE SCHEMA\nRECORD TYPE A (\n); more", 3, "); more"),
        ("DEFINE SCHEMA\nRECORD TYPE A (\n);\nRECORD TYPE A (\n);", 4, "RECORD TYPE A ("),
        ("DEFINE SCHEMA\nRECORD TYPE A (\nb STRING,\nb INT64\n);", 4, "b INT64"),
        ("DEFINE SCHEMA\nRECORD TYPE A (\nGRANT READ TO x, b STRING,\nc INT64\n);", 3, "GRANT READ TO x, b STRING,"),
    ])
    func unreadableTextNamesTheLine(text: String, line: Int, quoted: String) {
        let error = #expect(throws: CloudKitSchemaParseError.self) {
            try CloudKitSchemaFile(parsing: text)
        }
        #expect(error?.line == line)
        #expect(error?.text == quoted)
        #expect(error?.description.contains("line \(line)") == true)
        #expect(error?.description.contains("\"\(quoted)\"") == true)
    }

    @Test func theEncryptionCheckReportsOnlyUnlistedPlainFields() throws {
        let file = try schema([
            "CD_Widget": [
                "CD_colour STRING", "CD_size ENCRYPTED INT64", "CD_photo_ckAsset ASSET",
                "CD_entityName STRING", "CD_moveReceipt BYTES", #""___etag" STRING"#,
            ],
            "CD_RecipeIngredient": ["CD_recipe STRING", "CD_food STRING"],
            "CD_FoodEntry": ["CD_food STRING", "CD_meal BYTES"],
            "CD_PendingScan": ["CD_food STRING"],
            "Users": ["roles LIST<INT64>"],
        ])

        #expect(file.unencryptedFields() == ["CD_FoodEntry.CD_meal BYTES", "CD_Widget.CD_colour STRING"])
    }

    @Test func theComparisonSeparatesMissingDifferentAndExtra() throws {
        let expected = try schema([
            "CD_Gadget": ["a STRING"],
            "CD_Widget": [
                "kept ENCRYPTED STRING SORTABLE", "gone ENCRYPTED INT64", "retyped DOUBLE", "exposed ENCRYPTED STRING",
            ],
        ])
        let export = try schema([
            "CD_Widget": ["kept ENCRYPTED STRING", "retyped INT64", "exposed STRING", "extra STRING"],
            "CD_Old": ["a STRING"],
        ])

        let comparison = CloudKitSchemaComparison(expected: expected, export: export)

        #expect(comparison.missingRecordTypes == ["CD_Gadget"])
        #expect(comparison.missingFields == ["CD_Widget.gone ENCRYPTED INT64"])
        #expect(
            comparison.differences == [
                "CD_Widget.exposed: expected ENCRYPTED STRING, found STRING",
                "CD_Widget.retyped: expected DOUBLE, found INT64",
            ])
    }

    @Test func aModelRendersAsCoreDataCreatesIt() {
        let model = CloudKitModel(entities: [
            .init(
                name: "Widget",
                attributes: [
                    .init(name: "title", type: .string, isEncrypted: true),
                    .init(name: "photo", type: .data, isEncrypted: true),
                    .init(name: "count", type: .integer, isEncrypted: false),
                    .init(name: "flag", type: .boolean, isEncrypted: true),
                    .init(name: "weight", type: .double, isEncrypted: false),
                    .init(name: "made", type: .date, isEncrypted: false),
                    .init(name: "uid", type: .uuid, isEncrypted: false),
                ],
                toOneRelationships: ["owner"]),
            .init(name: "Gadget", attributes: [], toOneRelationships: []),
        ])

        #expect(
            CloudKitSchemaFile(model: model).rendered() == """
                DEFINE SCHEMA

                    RECORD TYPE CD_Gadget (
                        CD_entityName          STRING QUERYABLE SEARCHABLE SORTABLE,
                        CD_moveReceipt         BYTES QUERYABLE SORTABLE,
                        CD_moveReceipt_ckAsset ASSET,
                        "___createTime"        TIMESTAMP,
                        "___createdBy"         REFERENCE,
                        "___etag"              STRING,
                        "___modTime"           TIMESTAMP,
                        "___modifiedBy"        REFERENCE,
                        "___recordID"          REFERENCE,
                        GRANT WRITE TO "_creator",
                        GRANT CREATE TO "_icloud",
                        GRANT READ TO "_world"
                    );

                    RECORD TYPE CD_Widget (
                        CD_count               INT64 QUERYABLE SORTABLE,
                        CD_entityName          STRING QUERYABLE SEARCHABLE SORTABLE,
                        CD_flag                ENCRYPTED INT64,
                        CD_made                TIMESTAMP QUERYABLE SORTABLE,
                        CD_moveReceipt         BYTES QUERYABLE SORTABLE,
                        CD_moveReceipt_ckAsset ASSET,
                        CD_owner               STRING QUERYABLE SEARCHABLE SORTABLE,
                        CD_photo               ENCRYPTED BYTES,
                        CD_photo_ckAsset       ASSET,
                        CD_title               ENCRYPTED STRING,
                        CD_title_ckAsset       ASSET,
                        CD_uid                 STRING QUERYABLE SEARCHABLE SORTABLE,
                        CD_weight              DOUBLE QUERYABLE SORTABLE,
                        "___createTime"        TIMESTAMP,
                        "___createdBy"         REFERENCE,
                        "___etag"              STRING,
                        "___modTime"           TIMESTAMP,
                        "___modifiedBy"        REFERENCE,
                        "___recordID"          REFERENCE,
                        GRANT WRITE TO "_creator",
                        GRANT CREATE TO "_icloud",
                        GRANT READ TO "_world"
                    );

                    RECORD TYPE Users (
                        "___createTime" TIMESTAMP,
                        "___createdBy"  REFERENCE,
                        "___etag"       STRING,
                        "___modTime"    TIMESTAMP,
                        "___modifiedBy" REFERENCE,
                        "___recordID"   REFERENCE,
                        roles           LIST<INT64>,
                        GRANT WRITE TO "_creator",
                        GRANT READ TO "_world"
                    );

                """)
    }
}

@Suite struct CloudKitSchemaCommandTests {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func file(_ name: String, _ text: String) throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let path = directory.appendingPathComponent(name).path
        try text.write(toFile: path, atomically: true, encoding: .utf8)
        return path
    }

    @Test func checkExitsByWhatItFinds() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let clean = try file("clean", sample)
        let plain = try file("plain", "DEFINE SCHEMA\nRECORD TYPE A (\nb STRING\n);")
        let broken = try file("broken", "nonsense")

        #expect(CloudKitSchemaCommand.run(["check", clean]).status == 0)
        let found = CloudKitSchemaCommand.run(["check", plain])
        #expect(found.status == 1)
        #expect(found.output == "A.b STRING\n")
        #expect(CloudKitSchemaCommand.run(["check", broken]).status == 2)
        #expect(CloudKitSchemaCommand.run(["check", clean + "-absent"]).status == 2)
        #expect(CloudKitSchemaCommand.run(["check"]).status == 2)
    }

    @Test func compareExitsByWhatADeployCanFix() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let expected = try file("expected", "DEFINE SCHEMA\nRECORD TYPE A (\nb INT64,\nc INT64\n);")
        let behind = try file("behind", "DEFINE SCHEMA\nRECORD TYPE A (\nb INT64\n);")
        let wrong = try file("wrong", "DEFINE SCHEMA\nRECORD TYPE A (\nb STRING\n);")
        let broken = try file("broken", "nonsense")
        let report = directory.appendingPathComponent("report.md").path

        for (export, status) in [(expected, Int32(0)), (broken, 2)] {
            #expect(CloudKitSchemaCommand.run(["compare", expected, export, "--report", report]).status == status)
            #expect(!FileManager.default.fileExists(atPath: report))
        }
        #expect(CloudKitSchemaCommand.run(["compare", expected, behind, "--report", report]).status == 3)
        #expect(try String(contentsOfFile: report, encoding: .utf8) == "### Missing\n\n- `A.c INT64`\n")
        let different = CloudKitSchemaCommand.run(["compare", expected, wrong, "--report", report])
        #expect(different.status == 4)
        #expect(different.output.contains("A.b: expected INT64, found STRING"))
        #expect(
            try String(contentsOfFile: report, encoding: .utf8)
                == "### Missing\n\n- `A.c INT64`\n\n### Different\n\n- `A.b: expected INT64, found STRING`\n")
        #expect(CloudKitSchemaCommand.run(["compare", expected]).status == 2)
        #expect(CloudKitSchemaCommand.run(["compare", expected, behind, "--report"]).status == 2)
        #expect(CloudKitSchemaCommand.run(["compare", expected, behind, "--report", directory.path]).status == 2)
    }
}
