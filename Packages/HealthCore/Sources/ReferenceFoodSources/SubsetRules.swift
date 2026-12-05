import Foundation
import HealthCore

/// Which source rows ship: generic staples (fruit, vegetables, grains and
/// flours, sugars, dairy and eggs, meat, fish, legumes, nuts, oils, spices
/// and non-alcoholic drinks). Baby foods, fast and restaurant foods, mixed
/// dishes, snacks, breakfast cereals, baked products, soups and sauces,
/// sausages and luncheon meats, alcoholic drinks and branded rows are left
/// out. Every rule is a pure function, so it's tested on fixture rows.
public enum SubsetRules {
    // MARK: Food groups

    /// USDA FoodData Central food categories that ship.
    public static let fdcCategories: Set<String> = [
        "Dairy and Egg Products",
        "Spices and Herbs",
        "Fats and Oils",
        "Poultry Products",
        "Fruits and Fruit Juices",
        "Pork Products",
        "Vegetables and Vegetable Products",
        "Nut and Seed Products",
        "Beef Products",
        "Beverages",
        "Finfish and Shellfish Products",
        "Legumes and Legume Products",
        "Lamb, Veal, and Game Products",
        "Sweets",
        "Cereal Grains and Pasta",
    ]

    /// CNF food group codes that ship: the same groups as USDA's.
    public static let cnfGroups: Set<String> = [
        "1", // Dairy and Egg Products
        "2", // Spices and Herbs
        "4", // Fats and Oils
        "5", // Poultry Products
        "9", // Fruits and fruit juices
        "10", // Pork Products
        "11", // Vegetables and Vegetable Products
        "12", // Nuts and Seeds
        "13", // Beef Products
        "14", // Beverages
        "15", // Finfish and Shellfish Products
        "16", // Legumes and Legume Products
        "17", // Lamb, Veal and Game
        "19", // Sweets
        "20", // Cereals, Grains and Pasta
    ]

    /// CoFID group codes that ship, mapped to the same groups. CoFID's
    /// codes are hierarchical ("MCA" is chicken within poultry), so a code
    /// ships when it is listed here exactly.
    public static let cofidGroups: Set<String> = [
        // Cereals: flours and grains, rice, pasta and noodles.
        "AA", "AC", "AD",
        // Milk, cream, cheese and yogurt.
        "BA", "BAB", "BAE", "BAH", "BAK", "BAR", "BC", "BJC", "BL", "BN", "BNE", "BNH", "BNS",
        // Eggs.
        "CA",
        // Vegetables, potatoes (not chips), beans, lentils and peas.
        "D", "DA", "DAE", "DAM", "DB", "DF", "DG", "DI",
        // Fruit and juices.
        "F", "FA", "FC",
        // Nuts and seeds.
        "G", "GA",
        // Herbs and spices.
        "H",
        // Fish and shellfish (not fish products and dishes).
        "JA", "JC", "JK", "JM",
        // Meat, poultry, game and offal (not burgers, meat products and dishes).
        "MAA", "MAC", "MAE", "MAG", "MAI", "MCA", "MCC", "MCE", "MCG", "MCI", "MCK", "MCM", "MCO", "MEA", "MEC", "MEE", "MG",
        // Fats and oils.
        "BTM", "OA", "OB", "OC", "OE", "OF",
        // Non-alcoholic drinks: tea, coffee, soft drinks and juices.
        "P", "PA", "PAC", "PCA", "PCC", "PE",
        // Sugars, syrups, honey and preserves.
        "SC",
        // Baking powder, gelatine, yeast and other staples.
        "WY",
    ]

    /// Groups whose rows must also pass the sweets name rule.
    public static let sweetsGroups: Set<String> = ["Sweets", "19", "SC"]

    // MARK: Name rules

    /// Sweets ship only for sugars, honey, syrups, molasses, preserves and
    /// cocoa: the baking staples, not candy or desserts.
    public static func isSweetStaple(_ name: String) -> Bool {
        var words = SearchText.words(in: name)
        // CNF names many of them "Sweets, sugar, granulated".
        if words.first == "sweets" { words.removeFirst() }
        guard let first = words.first else { return false }
        if ["sugar", "sugars", "honey", "syrup", "syrups", "molasses", "jams", "jam", "jellies", "marmalade", "cocoa", "maple", "glucose", "treacle", "agave"].contains(first) {
            return true
        }
        return words.starts(with: ["baking", "chocolate"])
    }

    public static func isAlcoholic(_ name: String) -> Bool {
        let lower = name.lowercased()
        if ["alcohol-free", "alcohol free", "non-alcoholic", "nonalcoholic", "vinegar"].contains(where: lower.contains) { return false }
        let words = Set(SearchText.words(in: name))
        return !words.isDisjoint(with: ["alcoholic", "beer", "wine", "liqueur", "liqueurs", "spirits", "whiskey", "whisky", "vodka", "rum", "gin", "brandy", "cider", "lager", "sake"])
    }

    /// Acronyms that USDA writes in capitals but that aren't brands.
    public static let fdcAcronyms: Set<String> = ["USDA", "NFS", "UHT", "DHA", "ARA", "NLEA", "RTE", "RTF", "RTD", "USA", "II", "III"]

    /// USDA writes brand names in capitals ("Beverages, COCA-COLA"): a word
    /// of three or more capital letters that isn't a known acronym.
    public static func hasFDCBrand(_ name: String) -> Bool {
        name.split { !($0.isLetter || $0 == "'" || $0 == "-" || $0 == "&" || $0 == ".") }
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'-&.")) }
            .contains { word in
                let letters = word.filter(\.isLetter)
                return letters.count >= 3 && letters == letters.uppercased() && letters != letters.lowercased()
                    && !fdcAcronyms.contains(word.replacingOccurrences(of: "'S", with: "").replacingOccurrences(of: "'", with: ""))
            }
    }

    /// CNF food sources whose values were supplied by manufacturers, so
    /// their rows are branded products.
    public static let cnfManufacturerSources: Set<String> = ["6", "26"]

    /// Brand names left after the source rules, matched as whole words
    /// ignoring case and accents.
    public static let brandDenyList: [String] = [
        "Cheerios", "Quaker", "Kellogg", "Kellogg's", "Kraft", "Nestle", "Campbell", "Campbell's", "Heinz", "Hershey", "Hershey's",
        "Ovaltine", "Nesquik", "Carnation", "Tang", "Kool-Aid", "Gatorade", "Powerade", "Pepsi", "Coca-Cola", "Lipton", "Nescafe", "Postum",
        "Tropicana", "Minute Maid", "Ocean Spray", "Silk", "Becel", "Crisco", "Fleischmann's", "Jell-O", "Clamato", "Ensure", "Boost",
        "Bounty", "Complan", "Build up", "Coffeemate", "Cool Whip", "Hellmann's", "Miracle Whip", "Splenda", "Equal", "Sweet'N Low",
        "Nasoya", "Vitasoy", "Reddi Wip", "Lucozade", "Arizona", "Propel", "Monster", "Boursin", "Poland Spring", "Poland Springs", "Natreon", "Creamsicle",
    ]

    public static func isDenyListed(_ name: String) -> Bool {
        let words = SearchText.words(in: name)
        return brandDenyList.contains { brand in
            let brandWords = SearchText.words(in: brand)
            guard !brandWords.isEmpty, words.count >= brandWords.count else { return false }
            return (0...(words.count - brandWords.count)).contains { Array(words[$0..<($0 + brandWords.count)]) == brandWords }
        }
    }

    /// CoFID rows "weighed with" skin, bones or shells (or "weighed as"
    /// whole fruit) aren't per 100 g edible portion. Homemade recipes and
    /// takeaway foods are mixed dishes and fast food.
    public static func isCoFIDExcludedName(_ name: String) -> Bool {
        let lower = name.lowercased()
        return ["weighed with", "weighed as", "homemade", "takeaway"].contains { lower.contains($0) }
    }

    // MARK: Per-source decisions

    /// Whether a USDA row ships.
    public static func includesFDC(name: String, category: String) -> Bool {
        fdcCategories.contains(category)
            && (!sweetsGroups.contains(category) || isSweetStaple(name))
            && !isAlcoholic(name)
            && !hasFDCBrand(name)
            && !isDenyListed(name)
    }

    /// Whether a CNF row ships.
    public static func includesCNF(name: String, group: String, foodSource: String) -> Bool {
        cnfGroups.contains(group)
            && (!sweetsGroups.contains(group) || isSweetStaple(name))
            && !isAlcoholic(name)
            && !cnfManufacturerSources.contains(foodSource)
            && !isDenyListed(name)
    }

    /// Whether a CoFID row ships.
    public static func includesCoFID(name: String, group: String) -> Bool {
        cofidGroups.contains(group)
            && (!sweetsGroups.contains(group) || isSweetStaple(name))
            && !isAlcoholic(name)
            && !isCoFIDExcludedName(name)
            && !isDenyListed(name)
    }

    // MARK: Portions

    /// Portions that add nothing over entering grams: reference amounts
    /// (RACC, NLEA serving) and 100 g.
    public static func isDroppedPortion(name: String) -> Bool {
        let words = SearchText.words(in: name)
        if words.contains("racc") || words.contains("nlea") { return true }
        return words == ["100", "g"] || words == ["100g"] || words == ["1", "100", "g"] || words == ["100", "grams"]
    }
}
