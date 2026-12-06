import Foundation

/// The language a label scan prefers: the app's own language, read from
/// its bundle's preferred localization (English while the app isn't
/// localized). The model is asked for the product name, a brand printed in
/// two languages and the basis in it, and OCR tries it first.
public struct ScanLanguage: Equatable, Sendable {
    /// The language code, such as "en" or "fr".
    public let code: String

    public static let english = ScanLanguage(identifier: "en")

    /// - Parameter identifier: a language or locale identifier, such as
    ///   "en", "fr-CA" or "fr_CA". Missing or empty means English.
    public init(identifier: String?) {
        let code = (identifier ?? "")
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first
            .map { $0.lowercased() } ?? ""
        self.code = code.isEmpty ? "en" : code
    }

    /// The language's name in English, for the model's instructions, which
    /// are written in English.
    public var name: String {
        Locale(identifier: "en").localizedString(forLanguageCode: code) ?? code
    }

    /// OCR languages in order: this language first, then whichever of
    /// English and French it isn't. Canadian labels are bilingual English
    /// and French, so both are always listed.
    public var recognitionLanguages: [String] {
        [code] + ["en", "fr"].filter { $0 != code }
    }
}
