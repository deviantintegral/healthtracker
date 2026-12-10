import Foundation
import Testing

import HealthCore

struct DecimalInputTests {
    private let twoPlaces = DecimalInput(maximumFractionDigits: 2)

    @Test func acceptsEmptyAndWholeNumbers() {
        #expect(twoPlaces.accepts(""))
        #expect(twoPlaces.accepts("1"))
        #expect(twoPlaces.accepts("250"))
        #expect(twoPlaces.accepts(" 12 "))
    }

    @Test func acceptsUpToTheFieldsDecimalPlaces() {
        #expect(twoPlaces.accepts("1."))
        #expect(twoPlaces.accepts(".5"))
        #expect(twoPlaces.accepts("1.5"))
        #expect(twoPlaces.accepts("1.25"))
        #expect(!twoPlaces.accepts("1.255"))
    }

    @Test func refusesASecondDecimalSeparator() {
        #expect(!twoPlaces.accepts("1.2.3"))
        #expect(!twoPlaces.accepts("1.."))
        #expect(!twoPlaces.accepts(".."))
    }

    @Test func aWholeNumberFieldRefusesAnyDecimalSeparator() {
        let whole = DecimalInput(maximumFractionDigits: 0)
        #expect(whole.accepts("2000"))
        #expect(!whole.accepts("2000."))
        #expect(!whole.accepts("5.5"))
    }

    @Test func refusesLettersAndSigns() {
        #expect(!twoPlaces.accepts("1a"))
        #expect(!twoPlaces.accepts("-1"))
        #expect(!twoPlaces.accepts("1e3"))
        #expect(!twoPlaces.accepts("1.5x"))
    }

    @Test func acceptsGroupingOnlyInTheWholePart() {
        #expect(twoPlaces.accepts("1,234.5"))
        #expect(!twoPlaces.accepts("1.2,3"))
    }

    @Test func followsTheLocalesSeparators() {
        let german = DecimalInput(locale: Locale(identifier: "de_DE"), maximumFractionDigits: 1)
        #expect(german.accepts("84,3"))
        #expect(german.accepts("1.234,5"))
        #expect(!german.accepts("84,35"))
        #expect(!german.accepts("84,3,"))
    }
}
