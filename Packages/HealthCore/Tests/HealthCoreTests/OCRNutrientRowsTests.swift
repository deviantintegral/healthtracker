import HealthCore
import Testing

/// The nutrient rows a panel's OCR text states clearly.
struct OCRNutrientRowsTests {
    typealias Row = ScannedLabel.NutrientRow

    /// The rows of recognised lines, as "name|amount|unit".
    func read(_ lines: String...) -> [String] {
        read(RecognizedPage(prominentLines: lines))
    }

    func read(_ page: RecognizedPage) -> [String] {
        OCRNutrientRows.rows(in: page).map { "\($0.name)|\($0.amount)|\($0.unit)" }
    }

    @Test func aBilingualPanelReadsFromTheTablesCells() {
        let page = RecognizedPage(
            transcript: "Sodium 999 mg",
            prominentLines: ["Sodium 999 mg"],
            tableRows: [
                ["Calories 140", "% Daily Value*\n% valeur quotidienne*"],
                ["Fat / Lipides 8 g", "11 %"],
                ["", "Carbohydrate / Glucides 35g\nSugars / Sucres 33 g\n33 %"],
                ["Dietary Fibre / Fibres alimentaires 2 g"],
                ["Vitamin C / Vitamine C 82 mg", "91%"],
            ]
        )
        #expect(read(page) == [
            "Calories|140|", "Fat / Lipides|8|g", "Carbohydrate / Glucides|35|g", "Sugars / Sucres|33|g",
            "Dietary Fibre / Fibres alimentaires|2|g", "Vitamin C / Vitamine C|82|mg",
        ])
    }

    @Test func caloriesAndEnergyUnits() {
        #expect(read("Calories 140") == ["Calories|140|"])
        // The "%" heads the next column, not the number before it.
        #expect(read("Calories 140 % Daily Value*") == ["Calories|140|"])
        #expect(read("Energy 1046 kJ / 250 kcal") == ["Energy|1046|kJ", "Energy|250|kcal"])
        #expect(read("Energy 1046kJ/250kcal") == ["Energy|1046|kJ", "Energy|250|kcal"])
        #expect(read("Energy 1046 kJ", "Energy 250 kcal") == ["Energy|1046|kJ", "Energy|250|kcal"])
        #expect(read("Calories from Fat 70") == [])
        #expect(read("Energy 5 g") == [])
        #expect(read("Calorie s 150") == [])
        #expect(read("Based on a 2,000 calorie diet") == [])
    }

    @Test func numbersAsLabelsPrintThem() {
        #expect(read("Lipides 0,5 g", "Fibre <1 g", "Protein < 1g", "Salt 1,2 g*") == [
            "Lipides|0,5|g", "Fibre|<1|g", "Protein|<1|g", "Salt|1,2|g",
        ])
        // Per 100 g panels: the header is no nutrient.
        #expect(read("per 100 g", "of which saturates 2.1 g", "Sodium 0.4 g") == ["of which saturates|2.1|g", "Sodium|0.4|g"])
    }

    @Test func anAmountMustDirectlyFollowTheNameInAFittingUnit() {
        #expect(read("Fat 8", "Fat 11 %", "Sodium 10 IU", "Fat", "8 g Fat", "Fat content of this 8 g") == [])
        #expect(read("Omega-3 / oméga-3 0.5 g", "Vitamin B12 2 mcg", "cheese, potassium chloride, onion") == [])
        #expect(read("and artificial flavour), Calcium", "cheddar che se, salt,", "Protein bar with calcium 50 mg") == [])
    }

    @Test func twoNutrientsOnALineNeedTheirOwnAmounts() {
        #expect(read("Saturated 1 g + Trans 0 g") == ["Saturated|1|g", "Trans|0|g"])
        #expect(read("Saturated Fat 1 g Trans Fat 0 g") == ["Saturated Fat|1|g", "Trans Fat|0|g"])
        #expect(read("Saturated + Trans 1 g") == [])
        #expect(read("Saturated and trans fat 1 g") == [])
    }

    @Test func twoColumnsGiveNoRow() {
        #expect(read("Fat 8 g 12 g", "Calories 140 200", "Sodium 10 mg 1 % 20 mg 2 %") == [])
        // A stray number after a mass is a percentage that lost its sign.
        #expect(read("Sodium 10 mg 1") == ["Sodium|10|mg"])
        let table = RecognizedPage(tableRows: [["Fat / Lipides 8 g", "12 g"], ["Calories 140", "200"], ["Protein 2 g", "4 %"]])
        #expect(read(table) == ["Protein|2|g"])
    }

    @Test func twoColumnsWithoutATableGiveNoRows() {
        #expect(read("Fat 8 g", "Sodium 10 mg", "12 g", "20 mg") == [])
        #expect(read("Energy 250 kcal", "1046 kJ", "<1 g 4 %") == [])
        // One amount alone, percentages and bare numbers aren't a column.
        #expect(read("Fat 8 g", "12 g", "11 %", "4 %", "200", "250 mL") == ["Fat|8|g"])
        let transcript = RecognizedPage(transcript: "Fat 8 g\n12 g\n20 mg")
        #expect(read(transcript) == [])
    }

    @Test func aSecondAmountInTheSameCellIsASecondColumn() {
        let table = RecognizedPage(tableRows: [["Fat 8 g\n12 g"], ["Sodium 10 mg\n20 mg", "1 %"], ["Protein 2 g\n4 %"]])
        #expect(read(table) == ["Protein|2|g"])
    }

    /// "1 046 kJ" reads as "1" and "046 kJ", and a bare number is Calories.
    @Test func aNumberSplitAtItsThousandsGivesNoEnergyRow() {
        #expect(read("Energy 1 046 kJ / 250 kcal") == [])
        #expect(read("Énergie 1 046 kJ") == [])
        #expect(read("Energy 8 400 kJ / 2 000 kcal") == [])
        #expect(read("Sodium 1 200 mg") == [])
    }

    /// A row under a nutrient ("Soluble Fiber") ends in its name, and isn't it.
    @Test func aRowUnderANutrientIsNotThatNutrient() {
        #expect(read("Soluble Fiber 2 g", "Other Carbohydrate 12 g", "Net Carbs 3 g") == [])
        #expect(read("Omega-3 Polyunsaturated Fat 0.5 g", "Insoluble Fibre / Fibres insolubles 1 g") == [])
        #expect(read("Other Carbohydrate / Autres glucides 12 g") == [])
        // The name's own words, in either language, still count.
        #expect(read("Dietary Fiber 4 g", "Total Carbohydrate 20 g", "Saturated Fat 1 g", "Lipides saturés 1 g")
            == ["Dietary Fiber|4|g", "Total Carbohydrate|20|g", "Saturated Fat|1|g"])
        #expect(read("of which sugars 5 g", "dont saturés 1 g") == ["of which sugars|5|g", "dont saturés|1|g"])
        #expect(read("Colesterol / Cholestérol 0 mg") == ["Colesterol / Cholestérol|0|mg"])
    }

    @Test func linesThatDisagreeGiveNoRow() {
        #expect(read("Sodium 170 mg", "Sodium 110 mg", "Fat 8 g") == ["Fat|8|g"])
        // The same amount twice, in one unit or another, is one row.
        #expect(read("Sodium 100 mg", "Sodium 0.1 g") == ["Sodium|100|mg"])
        #expect(read("Calories 140", "Calories 140 kcal") == ["Calories|140|"])
    }

    @Test func aDamagedFirstLetterIsRepaired() {
        #expect(read("odium 170 mg", "botassium 100 mg", "alcium 50 mg") == ["sodium|170|mg", "potassium|100|mg", "calcium|50|mg"])
        // "iron" is too short to guess, and nothing fits "wibble".
        #expect(read("con 0.3 mg", "wibble 3 g") == [])
        #expect(read("con / Fer 0.3 mg") == ["con / Fer|0.3|mg"])
        // Only the name's own damage: another word after it isn't a name.
        #expect(read("odium chloride 170 mg") == [])
    }

    @Test func aPageWithoutLinesUsesTheTranscript() {
        let page = RecognizedPage(transcript: "Nutrition Facts\nColesterol / Cholestérol 0 mg odium 170 mg")
        #expect(read(page) == ["Colesterol / Cholestérol|0|mg", "sodium|170|mg"])
    }
}
