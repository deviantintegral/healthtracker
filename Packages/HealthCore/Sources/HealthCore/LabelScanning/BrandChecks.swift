/// Checks the model's brand against two short lists of words. OCR's text
/// can't settle either case, because the words are printed on the package.
/// Like every check of a name or brand, these only flag.
enum BrandChecks {
    static func check(_ label: NormalizedLabel) -> [LabelFlag] {
        guard let brand = label.brand else { return [] }
        var flags: [LabelFlag] = []
        if let spaced = spacedForm(of: brand) {
            flags.append(LabelFlag(field: .brand, reason: .joinedBrand(spaced)))
        }
        let words = foldedWords(brand)
        if claims.contains(words) {
            // The name alone isn't judged by a claim: products are called
            // "Gluten Free Bread". It is when the brand is that claim.
            if contains(foldedWords(label.name), phrase: words) {
                flags.append(LabelFlag(field: .name, reason: .claim(brand)))
            }
            flags.append(LabelFlag(field: .brand, reason: .claim(brand)))
        }
        return flags
    }

    /// The brand with its spaces, when `brand` is one of `spacedBrands` with
    /// fewer: "Old El Paso" for "Oldelpaso". A logo set tightly reads as one
    /// word. Only a list can tell that from a brand that is one word, such as
    /// "Philadelphia".
    private static func spacedForm(of brand: String) -> String? {
        guard let spaced = spacedByLetters[letters(brand)], wordCount(brand) < wordCount(spaced) else { return nil }
        return spaced
    }

    private static let spacedByLetters = Dictionary(uniqueKeysWithValues: spacedBrands.map { (letters($0), $0) })

    private static func letters(_ text: String) -> String { foldedWords(text).joined() }

    /// Words as spaces and hyphens separate them: "Bob's" is one, and "&"
    /// is none.
    private static func wordCount(_ text: String) -> Int {
        text.split { $0.isWhitespace || $0 == "-" }.count { !foldedWords(String($0)).isEmpty }
    }

    /// Well-known grocery brands of two words or more. Leave out a brand that
    /// is also sold written as one word ("Made Good" is "MadeGood"):
    /// `BrandCheckTests` checks the list against the bundled Canadian
    /// products.
    static let spacedBrands = [
        "Archer Farms", "Aunt Jemima", "Ben & Jerry’s", "Ben’s Original", "Betty Crocker", "Birds Eye",
        "Black Diamond", "Blue Bunny", "Blue Diamond", "Blue Dragon", "Blue Menu", "Bob’s Red Mill",
        "Bolthouse Farms", "Bonne Maman", "Bush’s Best", "Cascadian Farm", "Cavendish Farms", "Clif Bar",
        "Clover Leaf", "Club House", "Cracker Barrel", "Duncan Hines", "Earth’s Own", "Food Club",
        "Food Lion", "General Mills", "Giant Eagle", "Good & Gather", "Great Value", "Green Giant",
        "Healthy Choice", "Hillshire Farm", "International Delight", "Jack Link’s", "Jelly Belly",
        "Jimmy Dean", "Jolly Rancher", "Kirkland Signature", "Lady Sarah", "Land O’Lakes", "Laura Secord",
        "Lean Cuisine", "Little Debbie", "Lundberg Family Farms", "Maison Orphée", "Maple Leaf",
        "Marie Callender’s", "Minute Maid", "Minute Rice", "Miss Vickie’s", "Nature Valley", "Nature’s Path",
        "Nature’s Promise", "Newman’s Own", "Ocean Spray", "Old Dutch", "Old El Paso", "Organic Valley",
        "Orville Redenbacher", "Oscar Mayer", "Our Finest", "Pepperidge Farm", "Premier Protein",
        "President’s Choice", "Pure Protein", "Russell Stover", "Sara Lee", "Signature Select", "Simple Truth",
        "Slim Jim", "So Delicious", "Sour Patch Kids", "Swiss Miss", "Taylor Farms", "Three Farmers",
        "Tim Hortons", "Turkey Hill", "Western Family",
    ]

    /// What packages say about a product, never a brand on its own. None is
    /// a product's brand in the bundled barcode files. "Sans Sucre" is, so
    /// it isn't here.
    static let claimPhrases = [
        "Family Recipe", "Recette Familiale", "Original Recipe", "Recette Originale",
        "Traditional Recipe", "Recette Traditionnelle", "New Recipe", "Nouvelle Recette",
        "Family Size", "Format Familial", "Value Size", "Format Économique",
        "Gluten Free", "Sans Gluten", "Lactose Free", "Sans Lactose", "Dairy Free", "Sans Produits Laitiers",
        "Peanut Free", "Sans Arachides", "Nut Free", "Fat Free", "Sans Gras", "Low Fat", "Faible en Gras",
        "Sugar Free", "No Sugar Added", "No Added Sugar", "Sans Sucre Ajouté",
        "Plant Based", "À Base de Plantes", "Non GMO", "Sans OGM",
        "Source of Fibre", "Source de Fibres", "Source of Protein", "Source de Protéines",
        "No Artificial Flavours", "Sans Arômes Artificiels",
        "Ready to Serve", "Prêt à Servir", "Made in Canada", "Fabriqué au Canada",
    ]

    private static let claims = Set(claimPhrases.map(foldedWords))
}
