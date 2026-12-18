import Testing
import HealthCore

struct AmountRulesTests {
    private let cup = ServingSize(name: "1 cup (30 g)", grams: 30, kind: .serving)
    private let box = ServingSize(name: "1 box (500 g)", grams: 500, kind: .package)

    @Test func aPerServingLabelOffersGramsAndEveryNamedSize() {
        let rules = AmountRules(basis: .serving(cup), servings: [ServingSize(name: "1 bowl (60 g)", grams: 60), box])
        // The serving, then the package, then the others in stored order.
        #expect(rules.units == [.grams, .serving(cup.name), .serving(box.name), .serving("1 bowl (60 g)")])
        #expect(rules.namedUnit(for: .serving(cup.name)) == AmountRules.NamedUnit(kind: .serving, name: cup.name, measure: .grams(30)))
        #expect(rules.namedUnit(for: .serving(box.name))?.kind == .package)
        #expect(rules.namedUnit(for: .serving("1 bowl (60 g)"))?.kind == .other)
        #expect(rules.namedUnit(for: .grams) == nil)
        // The label's serving is the default unit, one of it.
        #expect(rules.defaultAmount(lastAmount: nil) == .servings(1, servingName: cup.name))
        // The last amount comes back in the unit it was logged in.
        #expect(rules.defaultAmount(lastAmount: .servings(1.5, servingName: cup.name)) == .servings(1.5, servingName: cup.name))
        #expect(rules.defaultAmount(lastAmount: .grams(45)) == .grams(45))
        // A last amount of a removed serving falls back to the label serving.
        #expect(rules.defaultAmount(lastAmount: .servings(1, servingName: "gone")) == .servings(1, servingName: cup.name))
    }

    @Test func perHundredLabelsDefaultToHundredInTheirUnit() {
        #expect(AmountRules(basis: .per100Grams, servings: []).defaultAmount(lastAmount: nil) == .grams(100))
        let milk = AmountRules(basis: .per100Milliliters, servings: [])
        #expect(milk.defaultAmount(lastAmount: nil) == .milliliters(100))
        #expect(milk.units == [.milliliters])
        // A size of kind serving is the label's serving.
        let rice = AmountRules(basis: .per100Grams, servings: [
            ServingSize(name: "1 bowl (200 g)", grams: 200),
            ServingSize(name: "1 scoop (50 g)", grams: 50, kind: .serving),
        ])
        #expect(rice.units == [.grams, .serving("1 scoop (50 g)"), .serving("1 bowl (200 g)")])
        #expect(rice.defaultAmount(lastAmount: nil) == .servings(1, servingName: "1 scoop (50 g)"))
    }

    @Test func sizesNamedOnlyByAMetricAmountAreLeftToTheMetricUnit() {
        // CNF milk: "100 ml" and "250 ml" only restate millilitres.
        let rules = AmountRules(basis: .per100Grams, servings: [
            ServingSize(name: "100 ml", grams: 103.128, milliliters: 100),
            ServingSize(name: "250 ml", grams: 257.819, milliliters: 250),
            ServingSize(name: "30 g", grams: 30),
            ServingSize(name: "250 ml chopped", grams: 140),
        ])
        #expect(rules.units == [.grams, .milliliters, .serving("250 ml chopped")])
        // A kinded size is always listed, even when its name is "30 g".
        let barcode = AmountRules(basis: .per100Grams, servings: [ServingSize(name: "30 g", grams: 30, kind: .serving)])
        #expect(barcode.units == [.grams, .serving("30 g")])
        #expect(barcode.defaultAmount(lastAmount: nil) == .servings(1, servingName: "30 g"))
    }

    @Test func liquidsDefaultToMillilitres() {
        let measures = [ServingSize(name: "250 ml", grams: 257.819, milliliters: 250)]
        let milk = AmountRules(basis: .per100Grams, servings: measures, foodName: "Milk, fluid, partly skimmed, 2% M.F.")
        #expect(milk.isLiquid)
        #expect(milk.defaultAmount(lastAmount: nil) == .milliliters(100))
        // Powdered milk measured by volume is still weighed.
        let powder = AmountRules(basis: .per100Grams, servings: measures, foodName: "Milk, dry, skim, powder")
        #expect(!powder.isLiquid)
        #expect(powder.defaultAmount(lastAmount: nil) == .grams(100))
        // Without a measured volume, a drink can't be logged in millilitres.
        let unmeasured = AmountRules(basis: .per100Grams, servings: [], foodName: "Orange juice")
        #expect(!unmeasured.isLiquid)
        #expect(unmeasured.defaultAmount(lastAmount: nil) == .grams(100))
        // Words match whole: "Steak" isn't tea.
        #expect(!AmountRules(basis: .per100Grams, servings: measures, foodName: "Steak, grilled").isLiquid)
        #expect(AmountRules(basis: .per100Grams, servings: measures, foodName: "Juice, orange").isLiquid)
        // Only the name's first part says what the food is.
        #expect(!AmountRules(basis: .per100Grams, servings: measures, foodName: "Cheese, ricotta, whole milk").isLiquid)
        #expect(!AmountRules(basis: .per100Grams, servings: measures, foodName: "Fish, tuna, light, canned in water, drained").isLiquid)
    }

    @Test func aServingWithoutWeightStaysInServings() {
        let slice = ServingSize(name: "1 slice")
        let rules = AmountRules(basis: .serving(slice), servings: [])
        #expect(rules.units == [.serving("1 slice")])
        #expect(rules.namedUnit(for: .serving("1 slice"))?.measure == nil)
        #expect(rules.defaultAmount(lastAmount: nil) == .servings(1, servingName: "1 slice"))
    }

    @Test func aServingWithGramsAndMillilitersOffersBoth() {
        let drink = ServingSize(name: "1 cup (240 ml / 250 g)", grams: 250, milliliters: 240, kind: .serving)
        let rules = AmountRules(basis: .serving(drink), servings: [])
        #expect(rules.units == [.grams, .milliliters, .serving(drink.name)])
        #expect(rules.defaultAmount(lastAmount: nil) == .servings(1, servingName: drink.name))
    }

    @Test func switchingUnits() {
        let rules = AmountRules(basis: .serving(cup), servings: [box])
        // A named size starts at one of it.
        #expect(rules.quantity(switching: .grams(45), to: .serving(box.name)) == 1)
        // Grams show the current amount, rounded to a whole number.
        #expect(rules.quantity(switching: .servings(1.5, servingName: cup.name), to: .grams) == 45)
        #expect(rules.quantity(switching: .servings(1, servingName: "1 cup (30 g)"), to: .grams) == 30)
        // Small amounts keep two decimals rather than rounding away.
        let spice = AmountRules(basis: .serving(ServingSize(name: "1 tsp (2.7 g)", grams: 2.7)), servings: [])
        #expect(spice.quantity(switching: .servings(1, servingName: "1 tsp (2.7 g)"), to: .grams) == 2.7)
        #expect(spice.quantity(switching: .servings(0.1, servingName: "1 tsp (2.7 g)"), to: .grams) == 0.27)
        // Nothing to convert, or a unit that doesn't scale: keep the number.
        #expect(rules.quantity(switching: nil, to: .grams) == nil)
        #expect(rules.quantity(switching: .grams(45), to: .milliliters) == nil)
        // Millilitres through a measured volume.
        let milk = AmountRules(basis: .per100Grams, servings: [ServingSize(name: "250 ml", grams: 257.819, milliliters: 250)])
        #expect(milk.quantity(switching: .grams(257.819), to: .milliliters) == 250)
    }

    @Test func halfSteps() {
        #expect(AmountRules.halfStep(from: 1, up: true) == 1.5)
        #expect(AmountRules.halfStep(from: 1.5, up: true) == 2)
        #expect(AmountRules.halfStep(from: 1.3, up: true) == 1.5)
        #expect(AmountRules.halfStep(from: 1.3, up: false) == 1)
        #expect(AmountRules.halfStep(from: 2, up: false) == 1.5)
        #expect(AmountRules.halfStep(from: 0.5, up: false) == 0.5)
        // Below ½, down leaves it alone rather than going up.
        #expect(AmountRules.halfStep(from: 0.25, up: false) == 0.25)
        #expect(AmountRules.halfStep(from: 0.25, up: true) == 0.5)
        #expect(AmountRules.halfStep(from: nil, up: true) == 1)
        #expect(AmountRules.halfStep(from: nil, up: false) == 0.5)
    }

    @Test func unitsRoundTripAmounts() {
        for amount in [EntryAmount.grams(5), .milliliters(7), .servings(2, servingName: "1 slice")] {
            let (unit, quantity) = AmountUnit.values(for: amount)
            #expect(unit.amount(quantity) == amount)
        }
    }
}

/// Grams and millilitres convert through a size that measures both.
struct MeasuredRatioTests {
    private let measure = ServingSize(name: "250 ml", grams: 257.819, milliliters: 250)

    @Test func millilitresScaleAgainstPerHundredGramsThroughAMeasure() throws {
        let factor = try ServingScaler.factor(for: .milliliters(250), basis: .per100Grams, servings: [measure])
        #expect(abs(factor - 2.57819) < 1e-9)
        // Without a measure there is no density.
        #expect(throws: ScalingError.notConvertible) {
            try ServingScaler.factor(for: .milliliters(250), basis: .per100Grams, servings: [ServingSize(name: "1 cup", grams: 240)])
        }
    }

    @Test func gramsScaleAgainstPerHundredMillilitresThroughAMeasure() throws {
        let factor = try ServingScaler.factor(for: .grams(257.819), basis: .per100Milliliters, servings: [measure])
        #expect(abs(factor - 2.5) < 1e-9)
    }

    @Test func servingsOfAVolumeOnlySizeScaleThroughAMeasure() throws {
        let glass = ServingSize(name: "1 glass", milliliters: 200)
        let factor = try ServingScaler.factor(for: .servings(1, servingName: "1 glass"), basis: .per100Grams, servings: [measure, glass])
        #expect(abs(factor - 2.062552) < 1e-9)
        #expect(throws: ScalingError.unknownServing("gone")) {
            try ServingScaler.factor(for: .servings(1, servingName: "gone"), basis: .per100Grams, servings: [measure])
        }
    }

    @Test func aPerServingLabelUsesItsMeasureForTheMissingUnit() throws {
        let serving = ServingSize(name: "1 cup", grams: 244, kind: .serving)
        let fluid = ServingSize(name: "1 fl oz", grams: 30.5, milliliters: 29.574)
        let factor = try ServingScaler.factor(for: .milliliters(29.574 * 8), basis: .serving(serving), servings: [fluid])
        #expect(abs(factor - 1) < 1e-9)
    }

    @Test func relogsAndIngredientMatchesUseTheMeasure() {
        let label = FoodLabelScale(basis: .per100Grams, servingSizes: [measure])
        #expect(RelogRule.source(amount: .milliliters(250), currentLabel: label) == .currentLabel)
        let line = ParsedIngredientLine(text: "250 ml milk", quantity: 250, unit: "ml", food: "milk")
        #expect(IngredientMatcher.amount(for: line, basis: .per100Grams, servingSizes: [measure]) == .milliliters(250))
    }

    @Test func addInAmountsArentOfferedButStillScale() throws {
        // FNDDS's whole milk.
        let guideline = ServingSize(name: "Guideline amount per fl oz of beverage", grams: 2.5)
        let cup = ServingSize(name: "1 cup", grams: 244, milliliters: 236.588)
        let rules = AmountRules(basis: .per100Grams, servings: [cup, ServingSize(name: "1 individual school container", grams: 244), guideline])
        #expect(rules.units == [.grams, .milliliters, .serving("1 cup"), .serving("1 individual school container")])
        // An amount logged in one before still scales, and comes back.
        let logged = EntryAmount.servings(2, servingName: guideline.name)
        #expect(try ServingScaler.factor(for: logged, basis: .per100Grams, servings: [cup, guideline]) == 0.05)
        #expect(rules.defaultAmount(lastAmount: logged) == logged)
        // As the label's own serving it's offered: someone chose it.
        let own = AmountRules(basis: .serving(guideline), servings: [])
        #expect(own.units == [.grams, .serving(guideline.name)])
    }
}
