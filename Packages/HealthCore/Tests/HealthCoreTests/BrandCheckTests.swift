import Foundation
import Testing
import HealthCoreReferenceData
@testable import HealthCore

/// The brand checks that don't need the photos' text (`BrandChecks`).
struct BrandCheckTests {
    /// The reasons on the name and on the brand.
    private func reasons(name: String = "Soup", brand: String?) -> (name: [LabelFlag.Reason], brand: [LabelFlag.Reason]) {
        let draft = LabelDraftBuilder.build(from: ScannedLabel(name: name, brand: brand))
        // Only flagged, never changed.
        #expect(draft.label.name == name)
        #expect(draft.label.brand == brand)
        return (draft.flags(for: .name).map(\.reason), draft.flags(for: .brand).map(\.reason))
    }

    @Test(arguments: [
        ("Oldelpaso", "Old El Paso"), ("OLDELPASO", "Old El Paso"), ("Old Elpaso", "Old El Paso"),
        ("Presidentschoice", "President’s Choice"), ("MAISONORPHEE", "Maison Orphée"),
    ])
    func aKnownBrandWithoutItsSpacesIsFlagged(read: String, spaced: String) {
        let flags = reasons(brand: read)
        #expect(flags.brand == [.joinedBrand(spaced)])
        #expect(flags.name.isEmpty)
    }

    @Test(arguments: [
        // As it should be, whatever the case or punctuation.
        "Old El Paso", "OLD EL PASO", "Presidents Choice", "Old-El-Paso", "Ben Jerry's",
        // Brands that are one word, and one the list doesn't have.
        "Doritos", "Dole", "Wowbutter", "Philadelphia", "Compliments", "Acmefoodworks",
        // Near a listed brand isn't enough.
        "Oldelpasso", "Oldelpaso Foods",
    ])
    func otherBrandsAreNot(brand: String) {
        #expect(reasons(brand: brand).brand.isEmpty)
    }

    @Test func aBrandThatIsOnlyAClaimIsFlaggedWithTheNameThatHasIt() {
        let flags = reasons(name: "Family Recipe Broccoli & Cheese", brand: "Family Recipe")
        #expect(flags.name == [.claim("Family Recipe")])
        #expect(flags.brand == [.claim("Family Recipe")])

        let other = reasons(name: "Broccoli Soup", brand: "GLUTEN-FREE")
        #expect(other.name.isEmpty)
        #expect(other.brand == [.claim("GLUTEN-FREE")])
    }

    /// Names often hold a claim, and brands can hold a claim's words.
    @Test(arguments: [
        ("Gluten Free Bread", "Promise"), ("Original Recipe Pasta Sauce", "DelGrosso"),
        ("Family Recipe Italian Dressing", nil as String?), ("Marinade", "Grandma's Family Recipe"), ("Bread", "Recipe Family"),
    ])
    func aClaimElsewhereIsNot(name: String, brand: String?) {
        let flags = reasons(name: name, brand: brand)
        #expect(flags.name.isEmpty)
        #expect(flags.brand.isEmpty)
    }

    /// Every brand people sell under in the Canadian file is let through.
    @Test func noBundledCanadianProductsBrandIsFlagged() throws {
        let canada = try #require(BarcodeCatalogue.bundled.first { $0.region == "CA" })
        let brands = Set(try canada.allProducts().compactMap(\.brand))
        #expect(brands.count > 1000)
        let flagged = brands.filter { brand in
            !BrandChecks.check(NormalizedLabel(name: brand, brand: brand, basis: nil, nutrients: NutrientValues())).isEmpty
        }
        #expect(flagged.isEmpty)
    }

    @Test func messagesSayWhyAndTheFlagsRoundTrip() {
        let flags = [
            LabelFlag(field: .brand, reason: .joinedBrand("Old El Paso")),
            LabelFlag(field: .name, reason: .claim("Family Recipe")),
        ]
        #expect(flags.map { $0.message(energyUnit: .kilocalories) } == [
            "This may be “Old El Paso”, read without its spaces.",
            "“Family Recipe” is usually a claim on the package, not a brand or a product’s name.",
        ])
        #expect(flags.allSatisfy { !$0.reason.isCorrection })
        let result = PendingScanResult.draft(LabelDraft(
            label: NormalizedLabel(name: "Soup", basis: nil, nutrients: NutrientValues()), flags: flags
        ))
        #expect(PendingScanResult.decode(result.encoded()) == result)
    }
}
