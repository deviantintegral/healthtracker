import Foundation
import Testing
@testable import HealthCore

struct LabelGroundingTests {
    /// The words each flag on the name and on the brand says are missing.
    private func missing(
        name: String, brand: String? = nil, front: RecognizedPage?, panel: RecognizedPage? = nil
    ) -> (name: [[String]], brand: [[String]]) {
        let draft = LabelDraftBuilder.build(
            from: ScannedLabel(name: name, brand: brand), front: front, panel: panel
        )
        #expect(draft.label.name == name)
        #expect(draft.label.brand == brand)
        func words(_ field: LabelField) -> [[String]] {
            draft.flags(for: field).compactMap {
                if case .notOnPackage(let words) = $0.reason { words } else { nil }
            }
        }
        return (words(.name), words(.brand))
    }

    private func page(_ lines: String...) -> RecognizedPage {
        RecognizedPage(transcript: lines.joined(separator: "\n"))
    }

    @Test func namesTheWordsThatArentOnThePackage() {
        let front = page("OLDELPASO", "STAND in STUFF", "TACO")
        let flags = missing(name: "Doritos Stand in Stuff Taco", brand: "Acme Old El Paso", front: front)
        #expect(flags.name == [["Doritos"]])
        #expect(flags.brand == [["Acme"]])
    }

    @Test func ignoresOrderCaseAccentsAndPunctuation() {
        let front = RecognizedPage(
            prominentLines: ["CREME-BRULEE"], tableRows: [["Kellogg's", "Vanilla"]]
        )
        let flags = missing(name: "Vanilla Crème Brûlée", brand: "Kellogg’s", front: front)
        #expect(flags.name.isEmpty)
        #expect(flags.brand.isEmpty)
    }

    /// What OCR made of large type in the first evaluation run.
    @Test(arguments: [
        ("Doritos", "Dorites"),
        ("Nacho", "ПАСНО"),
        ("Wowbutter", "WOW SUTTER®"),
        ("Mango", "PINEAPPLE PASSION MANCO"),
        ("Old El Paso", "OLDELPASO"),
        ("Oldelpaso", "OLDELPASO"),
        // Greek capitals that look like Latin letters.
        ("Kit", "ΚΙΤ"),
        // Split and joined words, each also a letter off.
        ("Wowbutter", "WOW BUTTEN"),
        ("Old El Paso", "OLDELPASQ"),
    ])
    func toleratesMisreadings(field: String, printed: String) {
        let flags = missing(name: field, brand: field, front: page(printed))
        #expect(flags.name.isEmpty)
        #expect(flags.brand.isEmpty)
    }

    @Test(arguments: [
        // Short words are matched exactly.
        ("Kit", ["Kat"], ["Kit"]),
        // Two letters off.
        ("Mango", ["MENCO"], ["Mango"]),
        // Not a substring.
        ("Butter", ["BUTTERSCOTCH"], ["Butter"]),
        // Words split across lines don't join.
        ("Wowbutter", ["WOW", "BUTTER"], ["Wowbutter"]),
        // Each missing word once, in the field's order.
        ("Zesty Lime Zesty Kit", ["LIME"], ["Zesty", "Kit"]),
    ])
    func matchesNothingLooser(field: String, printed: [String], words: [String]) {
        let front = RecognizedPage(transcript: printed.joined(separator: "\n"))
        #expect(missing(name: field, front: front).name == [words])
    }

    @Test func looksInThePanelTooButNeedsFrontText() {
        let panel = page("Distributed by Dole")
        #expect(missing(name: "Dole", front: page("COCKTAIL"), panel: panel).name.isEmpty)
        #expect(missing(name: "Dole", front: nil, panel: page("Other")).name.isEmpty)
        #expect(missing(name: "Dole", front: RecognizedPage(), panel: page("Other")).name.isEmpty)
        #expect(missing(name: "Dole", front: nil).name.isEmpty)
    }

    @Test func messageNamesTheWordsAndTheFlagRoundTrips() {
        func message(_ words: [String]) -> String {
            LabelFlag(field: .name, reason: .notOnPackage(words)).message(energyUnit: .kilocalories)
        }
        #expect(message(["Doritos"]) == "“Doritos” wasn’t found in the photos’ text.")
        #expect(message(["Kit", "Kat"]) == "“Kit” and “Kat” weren’t found in the photos’ text.")
        #expect(message(["A", "B", "C"]) == "“A”, “B” and “C” weren’t found in the photos’ text.")

        let result = PendingScanResult.draft(LabelDraft(
            label: NormalizedLabel(name: "Kit Kat", basis: nil, nutrients: NutrientValues()),
            flags: [LabelFlag(field: .brand, reason: .notOnPackage(["Kit", "Kat"]))]
        ))
        #expect(PendingScanResult.decode(result.encoded()) == result)
    }
}
