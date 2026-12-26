---
id: 1
group: "schema-rules"
dependencies: []
status: "completed"
created: 2026-12-26
skills:
  - swift
complexity_score: 5
execution_profile: "standard-implementation"
---
# CloudKit schema rules and command-line tool

## Objective
Add the tested, Foundation-only code that reads and writes a CloudKit schema file, checks its encryption, compares it with an export, and renders it from a plain description of the synced model. Expose the check and the comparison as a command-line tool for CI.

## Skills Required
Swift (Foundation only) with Swift Testing.

## Acceptance Criteria
- [x] A new target and library product `CloudKitSchema` in `Packages/HealthCore` (no dependencies, no resources) and an executable target `CloudKitSchemaTool`. Neither is a dependency of the `HealthCore` target, so the app and the watch don't carry them.
- [x] Parsing, rendering, the encryption check, the comparison and rendering from a model description behave as the Implementation Notes say, each covered by tests in `Tests/CloudKitSchemaTests`.
- [x] `parse(render(file)) == file`, and an unrecognised line throws an error that gives the line number and quotes the line.
- [x] `swift run CloudKitSchemaTool check FILE` and `compare FILE EXPORT [--report PATH]` exit with the statuses in the notes. Verified by hand on small files in a temporary directory.
- [x] `cd Packages/HealthCore && swift test --filter CloudKitSchema -Xswiftc -warnings-as-errors` passes with no warnings.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Swift tools 6.0, Foundation only, Linux and macOS. No new dependency (no swift-argument-parser). Doc comments that say why a rule exists.

## Input Dependencies
None.

## Output Artifacts
The `CloudKitSchema` library for task 2 and `CloudKitSchemaTool` for task 3.

## Implementation Notes
<details>

Read `AGENTS.md` and the plan first. Model `Package.swift` entries on `ReferenceFoodSources` and `ReferenceFoodsGenerator`, with a comment saying the target is not linked into the app.

**File format** (what `cktool export-schema` writes; Apple's "Integrating a Text-Based Schema into Your Workflow"):

```
DEFINE SCHEMA

    RECORD TYPE CD_Meal (
        CD_entityName          STRING QUERYABLE SEARCHABLE SORTABLE,
        CD_mealTypeRaw         ENCRYPTED STRING,
        CD_mealTypeRaw_ckAsset ASSET,
        CD_moveReceipt         BYTES QUERYABLE SORTABLE,
        CD_moveReceipt_ckAsset ASSET,
        CD_timestamp           ENCRYPTED TIMESTAMP,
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
        ...the same six system fields...
        roles                  LIST<INT64>,
        GRANT WRITE TO "_creator",
        GRANT READ TO "_world"
    );
```

**Types.** `CloudKitSchemaFile` (Equatable, Sendable): ordered `recordTypes`, each with `name`, ordered `fields` and ordered `grants` (raw text). A `Field` has `name` (unquoted), `type` (the keyword text, e.g. `STRING`, `LIST<INT64>`, `NUMBER PREFERRED AS INT64`), `isEncrypted` and `options` (the index words). Reject duplicate record types and duplicate fields.

**Parsing.** Line based, tolerant of spacing and of the last item having no comma. Skip blank lines and whole-line `//` and `--` comments. Recognise `CREATE ROLE name;` (ignored, but accepted). Anything else throws. An unterminated record type, text after the end, or a missing `DEFINE SCHEMA` throws. An empty export (`DEFINE SCHEMA` alone) is valid: a Production that was never deployed must compare as "everything missing", not as unreadable.

**Rendering.** Exactly the layout above: four and eight spaces, field names padded to the longest in the record type, names starting with `_` quoted, `,` after each item but the last, `);`, a blank line between record types, one trailing newline. An optional header is written as `// ` lines above `DEFINE SCHEMA` (Apple's page allows comments, and CloudKit drops them).

**Encryption check.** Returns every field that is neither encrypted nor allowed, as `RecordType.field TYPE`. Allowed: system fields (`___` prefix); `ASSET` fields (CloudKit always encrypts assets); Core Data's own `CD_entityName` and `CD_moveReceipt`; the whole `Users` type, which CloudKit creates itself; and an explicit list of relationship fields: `CD_RecipeIngredient.CD_recipe`, `CD_RecipeIngredient.CD_food`, `CD_FoodEntry.CD_food`, `CD_FoodEntry.CD_meal`, `CD_PendingScan.CD_food`. A new relationship is added to that list on purpose; say so in the doc comment. A `CD_…` name on the list with an unexpected type (anything but plain STRING for a relationship) is still reported.

**Comparison.** `compare(expected:export:)` gives `missingRecordTypes`, `missingFields` (only for types the export has) and `differences` (type or encryption differs, with both shown). Index options and grants are not compared. What the export has beyond the file is ignored: Production is additive. Results are sorted.

**Model description.** `CloudKitModel` with `entities: [Entity]`; an `Entity` has `name`, `attributes: [Attribute]` (`name`, `type`, `isEncrypted`) and `toOneRelationships: [String]`. `Attribute.ValueType`: `string, data, integer, double, boolean, date, uuid`. `CloudKitSchemaFile(model:)` renders each entity as `CD_<name>`:
- string → `STRING` plus `CD_<name>_ckAsset ASSET`; data → `BYTES` plus the asset field; integer and boolean → `INT64`; double → `DOUBLE`; date → `TIMESTAMP`; uuid → `STRING` with no asset field.
- An encrypted attribute is `ENCRYPTED T` with no index options. A plain one has the options CloudKit gives by default: STRING `QUERYABLE SEARCHABLE SORTABLE`; BYTES, INT64, DOUBLE, TIMESTAMP `QUERYABLE SORTABLE`.
- Each to-one relationship → plain `STRING` with those options, no asset. To-many relationships have no field.
- Added to every type: `CD_entityName`, `CD_moveReceipt`, `CD_moveReceipt_ckAsset`, the six system fields and the three grants, as shown.
- Fields sorted by name (plain byte order) with system fields last; record types sorted by name; `Users` last.
Encryption and external storage don't change which fields exist, as real exports show.

**Tool.** No dependencies.
- `check FILE`: 0 when clean; 1 with one line per bad field; 2 for bad usage or an unreadable file.
- `compare FILE EXPORT [--report PATH]`: 0 when the export has everything; 3 when something is only missing (a deploy fixes it); 4 when anything differs (a deploy can't fix it, even if something is missing too); 2 for bad usage or an unreadable file. Nothing else may exit 3 or 4: CI treats every other status as "can't check". Prints a plain-text result. `--report` also writes the lists as Markdown (`### Missing`, `### Different`), for an issue body, and writes nothing when the status is 0 or 2.
- Put the text building in the library so it is tested; keep `main.swift` thin.

**Tests** (few, mostly integration): the sample above round-trips; the failure cases of parsing in one parameterized test; the encryption check finds a plain field and passes the listed ones; the comparison separates missing, different and extra; a model with every attribute type renders to exact expected text; the empty export. Use invented record names besides the relationship list.
</details>
