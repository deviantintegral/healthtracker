import Foundation

/// Re-cases product names and brands that a barcode database published in
/// capitals ("PEANUT BUTTER"), so a food made from one reads like the rest
/// of the user's foods. Only the text changes; nutrition values never do.
public enum ProductNameCasing {
    /// `text` in title case when it has letters and none is lower case,
    /// else `text` unchanged.
    ///
    /// Mixed-case text ("ONLY PEANUTS Kraft") is left alone because it
    /// already carries someone's casing. Words that start with a digit are
    /// lowered whole ("1.5KG" becomes "1.5kg", "2%" stays), since units
    /// shouldn't be capitalised. Acronyms lose their capitals ("BBQ"
    /// becomes "Bbq"); that's accepted because the name stays editable.
    /// Whitespace between words is preserved.
    public static func display(_ text: String) -> String {
        guard text.contains(where: \.isLetter), !text.contains(where: \.isLowercase) else { return text }
        var result = ""
        var word = ""
        for character in text {
            if character.isWhitespace {
                result += recased(word)
                word = ""
                result.append(character)
            } else {
                word.append(character)
            }
        }
        return result + recased(word)
    }

    /// One whitespace-free word: lowered whole when it starts with a digit
    /// (an amount and its unit; "OMEGA-3" is a name and isn't), else
    /// each run of letters is capitalised, so "WHOLE-WHEAT" keeps both
    /// capitals but "DON'T" doesn't become "Don'T".
    private static func recased(_ word: String) -> String {
        if word.first?.isNumber == true { return word.lowercased() }
        var result = ""
        var previousIsWordPart = false
        for character in word {
            if previousIsWordPart {
                result += character.lowercased()
            } else {
                result += character.uppercased()
            }
            previousIsWordPart = character.isLetter || character == "\u{27}" || character == "\u{2019}"
        }
        return result
    }
}
