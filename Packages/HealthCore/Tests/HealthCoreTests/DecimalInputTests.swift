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

    @Test func anAcceptedEditIsKeptAsItIs() {
        #expect(twoPlaces.accepted(from: "3.5", to: "3.52") == "3.52")
        #expect(twoPlaces.accepted(from: "3.52", to: "") == "")
    }

    @Test func aRefusedKeyIsDropped() {
        #expect(twoPlaces.accepted(from: "3.5", to: "3.5.") == "3.5")
        #expect(twoPlaces.accepted(from: "3.52", to: "3.525") == "3.52")
        #expect(twoPlaces.accepted(from: "1.2", to: ".1.2") == "1.2")
        #expect(DecimalInput(maximumFractionDigits: 0).accepted(from: "800", to: "800.") == "800")
    }

    @Test func aKeyAfterARefusedOneIsKept() {
        // "." was refused and "2" arrived before the field showed "3.5"
        // again (QuickLoggingTests read "3.55" and "3.5" for "3.52").
        #expect(twoPlaces.accepted(from: "3.5", to: "3.5.2") == "3.52")
        #expect(twoPlaces.accepted(from: "3.5", to: "3.5.25") == "3.52")
    }

    @Test func aReplacedSelectionKeepsWhatFits() {
        // "5" selected in "3.5" and replaced with ".2".
        #expect(twoPlaces.accepted(from: "3.5", to: "3..2") == "3.2")
        #expect(twoPlaces.accepted(from: "12", to: "1a2") == "12")
    }

    @Test func refusedOldTextCountsAsEmpty() {
        #expect(twoPlaces.accepted(from: "3.5.", to: "3.5.2") == "3.52")
        #expect(twoPlaces.accepted(from: "-1", to: "-12") == "12")
    }

    @Test func followsTheLocalesSeparators() {
        let german = DecimalInput(locale: Locale(identifier: "de_DE"), maximumFractionDigits: 1)
        #expect(german.accepts("84,3"))
        #expect(german.accepts("1.234,5"))
        #expect(!german.accepts("84,35"))
        #expect(!german.accepts("84,3,"))
    }
}
