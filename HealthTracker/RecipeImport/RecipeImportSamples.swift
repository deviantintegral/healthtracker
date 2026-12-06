import CoreGraphics
import Foundation
import HealthCore
import LabelScanning

/// The recipe stub mode (`-stub-label-scanner`) uses in place of the
/// network, OCR and the model, so UI tests and screenshots run on CI and
/// the Simulator. Written for HealthTracker, not copied from any site.
enum RecipeImportSamples {
    static let name = "Weeknight Lentil Soup"

    static let ingredients = [
        "1 tbsp olive oil",
        "1 onion, finely chopped",
        "2 cloves garlic, minced",
        "1 cup lentils, rinsed",
        "2 cups crushed tomatoes",
        "4 cups vegetable broth",
        "1 tsp ground cumin",
        "Salt and pepper, to taste",
    ]

    static let steps = [
        "Heat the oil in a large pot and cook the onion and garlic until soft, about 5 minutes.",
        "Add the lentils, tomatoes, broth and cumin. Simmer for 25 minutes, until the lentils are tender.",
        "Season with salt and pepper, and serve.",
    ]

    /// The page the loader returns in stub mode, with a schema.org recipe
    /// block as most recipe sites have.
    static var pageHTML: String {
        let block: [String: Any] = [
            "@context": "https://schema.org",
            "@type": "Recipe",
            "name": name,
            "recipeYield": ["4", "4 servings"],
            "recipeIngredient": ingredients,
            "recipeInstructions": steps.map { ["@type": "HowToStep", "text": $0] },
        ]
        let json = (try? JSONSerialization.data(withJSONObject: block)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return """
            <!doctype html>
            <html><head><title>\(name) | Example Recipes</title>
            <script type="application/ld+json">\(json)</script></head>
            <body><h1>\(name)</h1></body></html>
            """
    }

    /// The page the loader returns in stub mode for a link with
    /// `no-recipe` in it: a page without a recipe, for the error state.
    static let pageWithoutRecipeHTML = "<html><head><title>About Us</title></head><body><p>We love to cook.</p></body></html>"

    /// The OCR text of the sample photos: the ingredients page, then the
    /// method page.
    static var photoText: String {
        (["\(name)", "Serves 4", "Ingredients"] + ingredients).joined(separator: "\n")
            + "\n\n"
            + (["Method"] + steps).joined(separator: "\n")
    }

    /// Two drawn cookbook pages: the ingredients, then the method.
    @MainActor
    static func samplePhotos() -> [CGImage] {
        let ingredientsPage = page(title: name, height: ingredientsPageHeight, lines: ["Serves 4", "", "Ingredients"] + ingredients)
        let methodPage = page(title: "Method", height: methodPageHeight, lines: steps.enumerated().flatMap { index, step in wrapped("\(index + 1). \(step)") + [""] })
        return [ingredientsPage, methodPage].compactMap { $0 }
    }

    static let ingredientsPageHeight = 480
    static let methodPageHeight = 470

    @MainActor
    private static func page(title: String, height: Int, lines: [String]) -> CGImage? {
        LabelScanService.drawSample(width: 360, height: height) { context in
            context.setFillColor(CGColor(red: 0.99, green: 0.97, blue: 0.92, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 360, height: height))
            let ink = CGColor(red: 0.2, green: 0.15, blue: 0.1, alpha: 1)
            LabelScanService.drawText(title, size: 22, bold: true, color: ink, leftAt: 24, baseline: CGFloat(height - 44), in: context)
            var baseline = CGFloat(height - 80)
            for line in lines {
                LabelScanService.drawText(line, size: 14, bold: line == "Ingredients", color: ink, leftAt: 24, baseline: baseline, in: context)
                baseline -= 22
            }
        }
    }

    /// Splits a step into lines that fit a page.
    private static func wrapped(_ text: String, width: Int = 42) -> [String] {
        var lines: [String] = []
        var current = ""
        for word in text.split(separator: " ") {
            if current.count + word.count + 1 > width, !current.isEmpty {
                lines.append(current)
                current = ""
            }
            current += current.isEmpty ? String(word) : " \(word)"
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }

    /// Reads the sample photos' text, so the method splitter has something
    /// to find.
    struct StubPageReader: PageReading {
        func read(_ image: CGImage) async throws -> RecognizedPage {
            // The pages are told apart by their heights.
            let parts = RecipeImportSamples.photoText.components(separatedBy: "\n\n")
            switch image.height {
            case ingredientsPageHeight: return RecognizedPage(transcript: parts[0])
            case methodPageHeight: return RecognizedPage(transcript: parts[1])
            default: return RecognizedPage()
            }
        }
    }

    /// A canned reading of the sample recipe, for text with an ingredient
    /// list; otherwise nothing, as for a page with no recipe. The garlic
    /// line is reported as unsure, so the editor shows it unmatched.
    /// Photos take a moment, so UI tests can see the progress.
    struct StubRecipeReader: RecipeReader {
        func read(_ input: RecipeReaderInput) async throws -> RecipeReading {
            if !input.photos.isEmpty {
                try await Task.sleep(for: .seconds(2))
            }
            guard input.text.contains("Ingredients") else {
                return RecipeReading(recipe: ImportedRecipe(), strategy: .textOnly)
            }
            return RecipeReading(
                recipe: ImportedRecipe(
                    name: RecipeImportSamples.name,
                    yield: "Serves 4",
                    ingredients: RecipeImportSamples.ingredients.map { ImportedRecipe.Line($0, isUncertain: $0.contains("garlic")) }
                ),
                strategy: .guidedWithImages
            )
        }
    }
}
