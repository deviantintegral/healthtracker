import HealthCore
import Testing

/// The language a label scan prefers: the app's, with English and French
/// for OCR because Canadian labels are bilingual.
struct ScanLanguageTests {
    @Test func englishListsFrenchSecond() {
        let language = ScanLanguage(identifier: "en")
        #expect(language.code == "en")
        #expect(language.name == "English")
        #expect(language.recognitionLanguages == ["en", "fr"])
        #expect(ScanLanguage.english == language)
    }

    @Test func frenchAndRegionalFrenchListEnglishSecond() {
        for identifier in ["fr", "fr-CA", "fr_CA"] {
            let language = ScanLanguage(identifier: identifier)
            #expect(language.code == "fr", "\(identifier)")
            #expect(language.name == "French", "\(identifier)")
            #expect(language.recognitionLanguages == ["fr", "en"], "\(identifier)")
        }
    }

    @Test func anotherLanguageComesFirstThenEnglishAndFrench() {
        let language = ScanLanguage(identifier: "de-DE")
        #expect(language.name == "German")
        #expect(language.recognitionLanguages == ["de", "en", "fr"])
    }

    @Test func aMissingOrEmptyIdentifierIsEnglish() {
        #expect(ScanLanguage(identifier: nil) == .english)
        #expect(ScanLanguage(identifier: "") == .english)
    }
}
