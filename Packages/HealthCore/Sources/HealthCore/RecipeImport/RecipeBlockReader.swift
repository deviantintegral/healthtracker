import Foundation

/// Reads the schema.org `Recipe` block (JSON-LD) that most recipe sites
/// embed for search engines. No AI is involved: when a page has a block,
/// its name, yield, ingredient lines and method come straight from it.
public enum RecipeBlockReader {
    /// The first recipe in the page's `application/ld+json` scripts, found
    /// in a plain object, a list or an `@graph`, or `nil` when there is
    /// none. Malformed blocks are skipped.
    public static func recipe(inHTML html: String) -> ImportedRecipe? {
        for json in scripts(in: html) {
            guard let data = json.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
                  let recipe = findRecipe(in: object)
            else { continue }
            return read(recipe)
        }
        return nil
    }

    /// The contents of every JSON-LD script, in page order.
    static func scripts(in html: String) -> [String] {
        let pattern = #"<script\b[^>]*type\s*=\s*["']?application/ld\+json["']?[^>]*>(.*?)</script\s*>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        return regex.matches(in: html, range: NSRange(html.startIndex..., in: html)).compactMap { match in
            Range(match.range(at: 1), in: html).map { String(html[$0]) }
        }
    }

    private static func findRecipe(in object: Any) -> [String: Any]? {
        if let list = object as? [Any] {
            for element in list {
                if let recipe = findRecipe(in: element) { return recipe }
            }
            return nil
        }
        guard let dictionary = object as? [String: Any] else { return nil }
        if isRecipe(dictionary["@type"]) { return dictionary }
        for key in ["@graph", "mainEntity", "mainEntityOfPage"] {
            if let nested = dictionary[key], let recipe = findRecipe(in: nested) { return recipe }
        }
        return nil
    }

    private static func isRecipe(_ type: Any?) -> Bool {
        if let list = type as? [Any] { return list.contains { isRecipe($0) } }
        guard let type = type as? String else { return false }
        return type == "Recipe" || type.hasSuffix("/Recipe")
    }

    private static func read(_ recipe: [String: Any]) -> ImportedRecipe {
        let ingredients = strings(recipe["recipeIngredient"] ?? recipe["ingredients"])
            .map(RecipePageText.line(fromMarkup:))
            .filter { !$0.isEmpty }
            .map { ImportedRecipe.Line($0) }
        let method = instructions(recipe["recipeInstructions"]).joined(separator: "\n\n")
        return ImportedRecipe(
            name: (recipe["name"] as? String).map(RecipePageText.line(fromMarkup:)) ?? "",
            yield: yield(recipe["recipeYield"]),
            ingredients: ingredients,
            method: method.isEmpty ? nil : method
        )
    }

    /// A yield given as a number, a string or a list (often a number and a
    /// phrase, such as `["4", "4 servings"]`): the first entry that gives
    /// servings, else the first one.
    private static func yield(_ value: Any?) -> String {
        let entries: [String]
        if let list = value as? [Any] {
            entries = list.compactMap(yieldText)
        } else {
            entries = yieldText(value).map { [$0] } ?? []
        }
        return entries.first { RecipeYield.parse($0) != nil } ?? entries.first ?? ""
    }

    private static func yieldText(_ value: Any?) -> String? {
        if let string = value as? String {
            let text = RecipePageText.line(fromMarkup: string)
            return text.isEmpty ? nil : text
        }
        if let number = value as? NSNumber {
            let double = number.doubleValue
            return double == double.rounded() ? String(Int(double)) : String(double)
        }
        return nil
    }

    private static func strings(_ value: Any?) -> [String] {
        if let string = value as? String { return [string] }
        if let list = value as? [Any] { return list.compactMap { $0 as? String } }
        return []
    }

    /// `recipeInstructions` flattened to paragraphs: a string (its own
    /// lines become steps), strings, `HowToStep`s (their `text`) and
    /// `HowToSection`s (the name, then the section's steps).
    private static func instructions(_ value: Any?) -> [String] {
        if let string = value as? String {
            return RecipePageText.plainText(fromMarkup: string).components(separatedBy: "\n")
        }
        if let list = value as? [Any] {
            return list.flatMap(instructions)
        }
        guard let step = value as? [String: Any] else { return [] }
        if let items = step["itemListElement"] {
            let name = (step["name"] as? String).map(RecipePageText.line(fromMarkup:)) ?? ""
            return (name.isEmpty ? [] : [name]) + instructions(items)
        }
        let text = (step["text"] as? String) ?? (step["name"] as? String) ?? ""
        let line = RecipePageText.plainText(fromMarkup: text).replacingOccurrences(of: "\n", with: " ")
        return line.isEmpty ? [] : [line]
    }
}

/// Finds a recipe's method in plain text (a page without a recipe block,
/// or the OCR text of photos): the text under a method heading ("Method",
/// "Instructions", "Directions", "Preparation", "Steps") up to the next
/// known heading ("Notes", "Nutrition", "Comments", "Reviews", or
/// "Ingredients" on a page that lists them after the method) or
/// `characterLimit`. The model never reads the method, so it stays
/// verbatim and needn't fit the model's context.
public enum RecipeMethodSplitter {
    /// The longest method kept, in characters. Longer text is cut at the
    /// last whole line that fits.
    public static let characterLimit = 5_000

    public static func method(in text: String) -> String? {
        let lines = text.components(separatedBy: .newlines)
        guard let heading = lines.firstIndex(where: RecipeHeadings.isMethodHeading) else { return nil }
        var kept: [String] = []
        var length = 0
        for line in lines[(heading + 1)...] {
            if RecipeHeadings.isAfterMethodHeading(line) || RecipeHeadings.isIngredientsHeading(line) { break }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let added = trimmed.count + (kept.isEmpty ? 0 : 1)
            guard length + added <= characterLimit else { break }
            kept.append(trimmed)
            length += added
        }
        return kept.isEmpty ? nil : kept.joined(separator: "\n")
    }
}
