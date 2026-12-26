extension CloudKitSchemaFile {
    /// Core Data's CloudKit mirroring keeps a relationship as the other
    /// record's name in a plain string, which SwiftData can't mark for
    /// encryption. A new relationship is added here on purpose, after checking
    /// that its field holds nothing else.
    private static let relationshipFields: Set<String> = [
        "CD_RecipeIngredient.CD_recipe", "CD_RecipeIngredient.CD_food",
        "CD_FoodEntry.CD_food", "CD_FoodEntry.CD_meal",
        "CD_PendingScan.CD_food",
    ]

    /// Fields Core Data adds for its own bookkeeping.
    private static let coreDataFields: Set<String> = ["CD_entityName", "CD_moveReceipt"]

    /// Every field that stores user data unencrypted, as `RecordType.field TYPE`.
    /// A field's encryption can't change once it is in Production, so this must
    /// be empty before a deploy.
    public func unencryptedFields() -> [String] {
        // CloudKit creates Users itself.
        recordTypes.filter { $0.name != "Users" }.flatMap { record in
            record.fields.compactMap { field -> String? in
                let path = "\(record.name).\(field.name)"
                let isAllowed =
                    field.isEncrypted
                    || field.name.hasPrefix("___")
                    // CloudKit always encrypts assets.
                    || field.type == "ASSET"
                    || Self.coreDataFields.contains(field.name)
                    || (Self.relationshipFields.contains(path) && field.type == "STRING")
                return isAllowed ? nil : "\(path) \(field.type)"
            }
        }
    }
}
