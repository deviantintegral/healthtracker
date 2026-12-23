import Foundation
import HealthCore
import Testing

/// Portion names here are real ones: from the Canadian Nutrient File
/// (CNF), USDA's FoodData Central (FDC) and FNDDS, and the kind people type.
struct PortionTextTests {
    private let canada = Locale(identifier: "en_CA")

    private func logged(_ count: Double, _ name: String, grams: Double? = nil, milliliters: Double? = nil) -> String {
        let size = grams == nil && milliliters == nil ? nil : ServingSize(name: name, grams: grams, milliliters: milliliters)
        return PortionText.servings(count, of: name, size: size, locale: canada)
    }

    // MARK: Tidying

    @Test func amountsToMakeReadAsWhatTheyMake() {
        // CNF, dehydrated gravy and cooked cereals.
        #expect(PortionText.tidied("amount to make 250ml") == "Makes 250 ml")
        #expect(PortionText.tidied("amount to make 175ml cooked") == "Makes 175 ml cooked")
        #expect(PortionText.tidied("amount to make 30g") == "Makes 30 g")
        #expect(PortionText.tidied("amount to make 1/12 cake") == "Makes 1/12 cake")
        #expect(PortionText.tidied("amount to make 2 cookies") == "Makes 2 cookies")
    }

    @Test func numbersRunIntoTheirUnitAreSpaced() {
        #expect(PortionText.tidied("1 fish (350g)") == "1 fish (350 g)")
        #expect(PortionText.tidied("1 food guide serving = 75g") == "1 food guide serving = 75 g")
        #expect(PortionText.tidied("20 ml to 30ml") == "20 ml to 30 ml")
        // Not a unit: the letters go on.
        #expect(PortionText.tidied("1 medium fruit (7cm dia)") == "1 medium fruit (7cm dia)")
        #expect(PortionText.tidied("2 graham crackers") == "2 graham crackers")
    }

    @Test func otherNamesAreOnlyTrimmed() {
        for name in ["1 medium", "1 cup, sliced", "250 ml", "½ cup (40 g)", "1 fl oz (no ice)", "Guideline amount per fl oz of beverage"] {
            #expect(PortionText.tidied(" \(name) ") == name)
        }
    }

    @Test func guidelineAmountsAreRecognised() {
        // FNDDS.
        #expect(PortionText.isGuidelineAmount("Guideline amount per fl oz of beverage"))
        #expect(PortionText.isGuidelineAmount("Guideline amount per cup of hot cereal"))
        #expect(PortionText.isGuidelineAmount("Guideline amount on regular sandwich"))
        #expect(PortionText.isGuidelineAmount("1 guideline amount per item"))
        #expect(!PortionText.isGuidelineAmount("amount to make 250ml"))
        #expect(!PortionText.isGuidelineAmount("1 cup"))
    }

    // MARK: Logged amounts

    @Test func oneOfASizeReadsAsItsNameAndWeight() {
        #expect(logged(1, "¾ cup (175 g)", grams: 175) == "¾ cup · 175 g")
        #expect(logged(1, "1 slice", grams: 35) == "1 slice · 35 g")
        #expect(logged(1, "1 slice") == "1 slice")
        // A name with no number gets one.
        #expect(logged(1, "serving", grams: 325) == "1 serving · 325 g")
        #expect(logged(1, "1 mug (300 ml)", milliliters: 300) == "1 mug · 300 ml")
        // The weight a name states is used when the size isn't to hand.
        #expect(logged(1, "1 medium (118 g)") == "1 medium · 118 g")
    }

    @Test func severalAreMultipliedOutAndPlural() {
        #expect(logged(2, "1 slice (35 g)", grams: 35) == "2 slices · 70 g")
        #expect(logged(2, "1 slice") == "2 slices")
        #expect(logged(1.5, "1 serving (30 g)", grams: 30) == "1.5 servings · 45 g")
        #expect(logged(2, "serving", grams: 325) == "2 servings · 650 g")
        #expect(logged(0.5, "1 slice", grams: 35) == "0.5 slice · 18 g")
        #expect(logged(3, "2 tbsp (32 g)", grams: 32) == "6 tbsp · 96 g")
        #expect(logged(2, "1 medium (118 g)") == "2 medium · 236 g")
        #expect(logged(2, "1 plate (400 g)", grams: 400) == "2 plates · 800 g")
        // A small weight keeps a decimal.
        #expect(logged(2, "1 cracker", grams: 2.13) == "2 crackers · 4.3 g")
        #expect(logged(2, "1 order", grams: 547) == "2 orders · 1,094 g")
    }

    @Test func fractionsStayFractionsWhenTheyAreCommonOnes() {
        #expect(logged(2, "¾ cup (175 g)", grams: 175) == "1½ cups · 350 g")
        #expect(logged(2, "½ cup (40 g)", grams: 40) == "1 cup · 80 g")
        #expect(logged(3, "½ cup") == "1½ cups")
        // One of a size reads as written.
        #expect(logged(1, "1/2 cup") == "1/2 cup")
        #expect(logged(1, "⅛ tsp") == "⅛ tsp")
        #expect(logged(1, "1/16 pizza", grams: 50) == "1/16 pizza · 50 g")
        #expect(logged(2, "1/2 cup") == "1 cup")
        #expect(logged(3, "1/8 tsp") == "⅜ tsp")
        #expect(logged(2, "1 1/2 cups") == "3 cups")
        #expect(logged(1.5, "⅓ cup") == "½ cup")
        // Not a common fraction: the name stays whole, never a rounded decimal.
        #expect(logged(1.2, "½ cup") == "1.2 × ½ cup")
        #expect(logged(3, "1/16 pizza", grams: 50) == "3 × 1/16 pizza · 150 g")
        #expect(logged(2, "0.5 cup dry", grams: 28) == "1 cup dry · 56 g")
    }

    @Test func sourceNamesArePluralisedByTheirCountedWord() {
        // CNF.
        #expect(logged(2, "1 medium fruit (7cm dia)", grams: 182) == "2 medium fruits · 364 g")
        #expect(logged(2, "1 large egg", grams: 52.61) == "2 large eggs · 105 g")
        #expect(logged(2, "2 large eggs", grams: 105.22) == "4 large eggs · 210 g")
        #expect(logged(2, "1 extra large (23cm or longer)", grams: 152) == "2 extra large · 304 g")
        #expect(logged(2, "1 food guide serving = 75g", grams: 75) == "2 food guide servings · 150 g")
        #expect(logged(2, "1 fish (350g)", grams: 350) == "2 fish · 700 g")
        #expect(logged(2, "1 outer leaf", grams: 17) == "2 outer leaves · 34 g")
        #expect(logged(2, "10 halves", grams: 35) == "20 halves · 70 g")
        // FDC and FNDDS.
        #expect(logged(2, "1 cup, sliced", grams: 109) == "2 cups, sliced · 218 g")
        #expect(logged(2, "1 large or thick slice", grams: 40) == "2 large or thick slices · 80 g")
        #expect(logged(2, "1 slice or ring (3\" dia) with liquid", grams: 47) == "2 slices or rings · 94 g")
        #expect(logged(2, "1 fruit without peel", grams: 42) == "2 fruits without peel · 84 g")
        #expect(logged(2, "1 wedge or slice of medium fruit", grams: 7) == "2 wedges or slices of medium fruit · 14 g")
        #expect(logged(2, "1 miniature/bite size", grams: 10) == "2 miniature/bite size · 20 g")
        #expect(logged(2, "1 piece/slice", grams: 28) == "2 pieces/slices · 56 g")
        #expect(logged(2, "1 regular/large", grams: 130) == "2 regular/large · 260 g")
        #expect(logged(2, "1 sandwich", grams: 116) == "2 sandwiches · 232 g")
        #expect(logged(2, "1 patty", grams: 117) == "2 patties · 234 g")
        #expect(logged(2, "1 crayfish", grams: 15) == "2 crayfish · 30 g")
        #expect(logged(2, "1 slice, NFS", grams: 28) == "2 slices, NFS · 56 g")
        #expect(logged(2, "1 cup mini chips", grams: 173) == "2 cups mini chips · 346 g")
        #expect(logged(2, "1 envelope Swiss Miss (.53 oz)", grams: 15) == "2 envelope Swiss Miss · 30 g")
        #expect(logged(2, "1 fl oz (no ice)", grams: 30) == "2 fl oz · 60 g")
        #expect(logged(2, "1 oz, cooked", grams: 28.35) == "2 oz, cooked · 57 g")
        // Detail in brackets or after "=" describes one, so it goes.
        #expect(logged(1, "1 cup (8 fl oz)", grams: 240) == "1 cup (8 fl oz) · 240 g")
        #expect(logged(2, "1 cup (8 fl oz)", grams: 240) == "2 cups · 480 g")
        #expect(logged(2, "1 oz (22 whole kernels)", grams: 28.35) == "2 oz · 57 g")
        #expect(logged(2, "1 slice = food guide portion", grams: 35) == "2 slices · 70 g")
        #expect(logged(2, "1/2 bagel = 1 food guide serving", grams: 52.5) == "1 bagel · 105 g")
        // A qualifier with its own number can't be multiplied.
        #expect(logged(2, "1 sub, 6 inch (15cm)", grams: 200) == "2 × 1 sub, 6 inch (15cm) · 400 g")
        // The plural follows the number shown.
        #expect(logged(1.004, "1 slice") == "1 slice")
        #expect(logged(2, "1 片") == "2 片")
    }

    @Test func measuresMultiplyAndDontRepeatThemselves() {
        // CNF's "250 ml" weighs 257.819 g.
        #expect(logged(2, "250 ml", grams: 257.819, milliliters: 250) == "500 ml · 516 g")
        #expect(logged(1, "140 g", grams: 140) == "140 g")
        #expect(logged(2, "140 g", grams: 140) == "280 g")
        #expect(logged(1, "100 g raw as purchased", grams: 100) == "100 g raw as purchased")
    }

    @Test func namesThatCantBeCountedKeepTheMultiplicationSign() {
        #expect(logged(1, "amount to make 250ml", grams: 30) == "Makes 250 ml · 30 g")
        #expect(logged(2, "amount to make 250ml", grams: 30) == "2 × Makes 250 ml · 60 g")
        #expect(logged(2, "100 ml slices", grams: 46.072) == "2 × 100 ml slices · 92 g")
        #expect(logged(2, "12 fl oz cup", grams: 337) == "2 × 12 fl oz cup · 674 g")
        #expect(logged(2, "1 serving 1/2 cup", grams: 76) == "2 × 1 serving 1/2 cup · 152 g")
        #expect(logged(1, "Guideline amount per fl oz of beverage", grams: 2.5) == "Guideline amount per fl oz of beverage · 2.5 g")
        #expect(logged(2, "Guideline amount per fl oz of beverage", grams: 2.5) == "2 × Guideline amount per fl oz of beverage · 5 g")
        #expect(logged(2, "8x8 pan") == "2 × 8x8 pan")
    }

    @Test func theSeparatorAndLocaleCanChange() {
        let name = "1 slice (35 g)"
        #expect(PortionText.servings(2.5, of: name, separator: ", ", locale: Locale(identifier: "fr_CA")) == "2,5 slices, 88 g")
    }

    @Test func aListedSizeShowsItsWeightOrVolumeOnce() {
        func listed(_ name: String, grams: Double? = nil, milliliters: Double? = nil) -> String {
            PortionText.withMeasure(ServingSize(name: name, grams: grams, milliliters: milliliters), locale: canada)
        }
        #expect(listed("1 package", grams: 64) == "1 package (64 g)")
        #expect(listed("1 can", milliliters: 340) == "1 can (340 ml)")
        // The weight is preferred.
        #expect(listed("1 cup", grams: 258, milliliters: 250) == "1 cup (258 g)")
        #expect(listed("1 slice") == "1 slice")
        // The name states it already.
        #expect(listed("2 tbsp (32g)", grams: 32) == "2 tbsp (32 g)")
        #expect(listed("250 ml", milliliters: 250) == "250 ml")
    }

    // MARK: Unit picker

    @Test func aSizeWithNoWeightIsNamedForTheQuantity() {
        #expect(PortionText.unit("1 slice", quantity: 1) == "slice")
        #expect(PortionText.unit("1 slice", quantity: 2) == "slices")
        #expect(PortionText.unit("1 slice", quantity: 0.5) == "slice")
        #expect(PortionText.unit("1 slice", quantity: nil) == "slice")
        #expect(PortionText.unit("serving", quantity: 1.5) == "servings")
        #expect(PortionText.unit("1 medium fruit (7cm dia)", quantity: 2) == "medium fruits")
        // Its own number stays: 2 of "2 cookies" isn't "2 cookies".
        #expect(PortionText.unit("2 cookies", quantity: 2) == "2 cookies")
        #expect(PortionText.unit("½ cup", quantity: 2) == "½ cup")
        #expect(PortionText.unit("amount to make 250ml", quantity: 2) == "Makes 250 ml")
    }

    // MARK: Natural portions

    private func reference(_ name: String, kcal: Double? = 52, _ portions: [(String, Double)]) -> ReferenceFood {
        ReferenceFood(
            id: "cnf:1", dataset: .cnf, name: name, group: "", nutrients: NutrientValues(kcal.map { [.energy: $0] } ?? [:]),
            portions: portions.map { ServingSize(name: $0.0, grams: $0.1) }
        )
    }

    @Test func anAppleIsCountedInMediumFruits() throws {
        // CNF 1696, "Apple, raw, with skin".
        let apple = reference("Apple, raw, with skin", [
            ("100 ml slices", 46.072), ("100 ml chopped", 52.832), ("1 medium fruit (7cm dia)", 182),
            ("1 large fruit (8.3cm dia)", 223), ("1 small fruit (6.9cm dia)", 149), ("140 g", 140),
        ])
        let portion = try #require(apple.naturalPortion)
        #expect(portion.name == "1 medium fruit (7cm dia)")
        #expect(PortionText.natural(portion, locale: canada) == "1 medium fruit (182 g)")
        // 52 kcal per 100 g, re-expressed for 182 g.
        #expect(abs(try #require(apple.kilocalories(in: portion)) - 94.64) < 1e-9)
    }

    @Test func theFirstCountedPortionIsUsedWithoutAMediumOne() throws {
        // CNF 129, "Egg, chicken, whole, cooked, fried".
        let egg = reference("Egg, chicken, whole, cooked, fried", [("1 small egg", 35), ("1 large egg", 46), ("50 g", 50), ("2 large eggs", 92)])
        #expect(egg.naturalPortion?.name == "1 small egg")
        // FDC 167793, "Apples, raw, fuji, with skin".
        let fuji = reference("Apples, raw, fuji, with skin", [("1 large", 236), ("1 medium", 192), ("1 small", 158), ("1 cup, sliced", 109)])
        #expect(fuji.naturalPortion?.name == "1 medium")
        #expect(PortionText.natural(try #require(fuji.naturalPortion), locale: canada) == "1 medium (192 g)")
    }

    @Test func measuresContainersAndAddInAmountsArentNaturalPortions() {
        // FNDDS 11111000, "Milk, whole".
        let milk = reference("Milk, whole", [
            ("1 cup", 244), ("1 fl oz", 30.5), ("Guideline amount per fl oz of beverage", 2.5), ("Guideline amount per cup of hot cereal", 61),
        ])
        #expect(milk.naturalPortion == nil)
        // CNF 1000, "Gravy, au jus, dehydrated".
        #expect(reference("Gravy, au jus, dehydrated", [("amount to make 100ml", 4.015), ("100 ml", 60.86), ("5 ml", 3)]).naturalPortion == nil)
        for name in [
            "1 oz", "1 tbsp", "1 cubic inch", "250 ml chopped", "100 g raw as purchased", "1 food guide serving = 75g", "2 large eggs",
            "1 package (10 oz)", "1 can (284 ml)", "1 jar", "1 pie (23cm dia)", "1 bird", "1 whole fish, any size", "1 large pizza (14\")",
            "1 liter", "1 dash", "1 chicken", "1 lobster (900 g)", "1 crust",
            "1 piece, cooked, excluding refuse (yield from 1 lb raw meat with refuse)", "1 unit (yield from 1 lb ready-to-cook chicken)",
        ] {
            #expect(reference("Food", [(name, 100)]).naturalPortion == nil, "\(name)")
        }
        for name in ["1 slice", "1 cookie", "1 medium", "1 fillet", "1 sandwich", "1 serving", "1 large single serving bag", "1 drumstick, with skin"] {
            #expect(reference("Food", [(name, 100)]).naturalPortion?.name == name, "\(name)")
        }
        #expect(PortionText.natural(ServingSize(name: "1 drumstick, with skin", grams: 71), locale: canada) == "1 drumstick, with skin (71 g)")
    }

    @Test func aPortionNeedsAWeightAndTheFoodItsEnergy() {
        #expect(ReferenceFood(id: "cnf:1", dataset: .cnf, name: "Food", group: "", nutrients: NutrientValues([:]), portions: [ServingSize(name: "1 slice")]).naturalPortion == nil)
        let unknown = reference("Food", kcal: nil, [("1 slice", 30)])
        #expect(unknown.naturalPortion?.name == "1 slice")
        #expect(unknown.kilocalories(in: ServingSize(name: "1 slice", grams: 30)) == nil)
    }
}
