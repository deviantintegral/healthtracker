import Foundation

// The What’s New notes. The app bundles the repository's CHANGELOG.md, which
// release-please writes from the commit subjects on main, and this file turns
// it into what people read: no links, no hashes, and no entries about CI or
// tests. Notes are in English only, like the commits.

/// A release number such as "0.2.0", ordered by its parts rather than as text.
public struct ReleaseVersion: Comparable, Sendable {
    private let parts: [Int]

    /// `nil` when the text isn't dotted numbers.
    public init?(_ text: String) {
        var parts: [Int] = []
        for part in text.split(separator: ".", omittingEmptySubsequences: false) {
            guard let number = Int(part), number >= 0 else { return nil }
            parts.append(number)
        }
        // "1.0" and "1.0.0" are the same release.
        while parts.last == 0 { parts.removeLast() }
        self.parts = parts
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.parts.lexicographicallyPrecedes(rhs.parts)
    }
}

/// One release's notes.
public struct ReleaseNotes: Equatable, Identifiable, Sendable {
    /// What a group of notes is about, in the order they are shown.
    public enum Kind: String, CaseIterable, Sendable {
        case new, improved, fixed
    }

    public struct Note: Equatable, Sendable {
        /// The part of the app, such as "Apple Watch"; `nil` for the app as a
        /// whole.
        public var area: String?
        public var text: String

        public init(area: String? = nil, text: String) {
            self.area = area
            self.text = text
        }
    }

    public struct Group: Equatable, Identifiable, Sendable {
        public var kind: Kind
        public var notes: [Note]
        public var id: Kind { kind }

        public init(kind: Kind, notes: [Note]) {
            self.kind = kind
            self.notes = notes
        }
    }

    /// The version as the changelog writes it, such as "0.2.0".
    public var version: String
    /// Never empty, and no group is empty.
    public var groups: [Group]
    public var id: String { version }

    public init(version: String, groups: [Group]) {
        self.version = version
        self.groups = groups
    }
}

/// Reads release-please's changelog.
public enum Changelog {
    /// Commit scopes that change nothing a person using the app would see.
    static let hiddenScopes: Set<String> = [
        "build", "ci", "config", "deps", "dev", "docs", "mac-vm", "release", "test", "tests", "ui-tests",
    ]

    /// Names for scopes that don't read well as they are. An empty name shows
    /// no area. Any other scope is shown in title case ("reference-foods" is
    /// "Reference Foods").
    static let areaNames: [String: String] = [
        "app": "", "icon": "", "store": "", "ui": "",
        "goals": "My Goals",
        "health": "Apple Health",
        "mac": "Mac", "macos": "Mac",
        "onboarding": "Welcome",
        "scan": "Scan Food", "scanning": "Scan Food",
        "watch": "Apple Watch",
    ]

    /// The releases with something to show, in the file's order (newest
    /// first). Anything it doesn't recognise is left out, never an error.
    public static func releases(in markdown: String) -> [ReleaseNotes] {
        var releases: [ReleaseNotes] = []
        var version: String?
        var kind: ReleaseNotes.Kind?
        var notes: [ReleaseNotes.Kind: [ReleaseNotes.Note]] = [:]

        func finishRelease() {
            let groups = ReleaseNotes.Kind.allCases.compactMap { kind in
                notes[kind].map { ReleaseNotes.Group(kind: kind, notes: $0) }
            }
            if let version, !groups.isEmpty {
                releases.append(ReleaseNotes(version: version, groups: groups))
            }
            notes = [:]
            kind = nil
        }

        for line in markdown.split(whereSeparator: \.isNewline) {
            // "## [0.2.0](…) (2026-12-22)", or "## 0.1.0 (2026-12-22)" for the
            // first release.
            if let heading = line.prefixMatch(of: /##\s+\[?(\d+(?:\.\d+)+)/) {
                finishRelease()
                version = String(heading.1)
            } else if let heading = line.prefixMatch(of: /###\s+/) {
                kind = Self.kind(forHeading: line[heading.range.upperBound...])
            } else if let bullet = line.prefixMatch(of: /[*-]\s+/), let kind,
                      let note = note(from: line[bullet.range.upperBound...]) {
                notes[kind, default: []].append(note)
            }
        }
        finishRelease()
        return releases
    }

    /// Breaking changes repeat a feature or fix, so they aren't a kind.
    private static func kind(forHeading heading: Substring) -> ReleaseNotes.Kind? {
        switch heading.trimmingCharacters(in: .whitespaces) {
        case "Features": .new
        case "Performance Improvements": .improved
        case "Bug Fixes": .fixed
        default: nil
        }
    }

    /// One entry, such as "**log:** add an All range ([#1](…)) ([abc](…))".
    private static func note(from entry: Substring) -> ReleaseNotes.Note? {
        var text = entry
        var area: String?
        if let scope = text.prefixMatch(of: /\*\*([^*]+):\*\*\s*/) {
            let name = scope.1.lowercased()
            guard !hiddenScopes.contains(name) else { return nil }
            area = areaName(forScope: name)
            text = text[scope.range.upperBound...]
        }
        let shown = readable(text)
        return shown.isEmpty ? nil : ReleaseNotes.Note(area: area, text: shown)
    }

    private static func areaName(forScope scope: String) -> String? {
        if let name = areaNames[scope] { return name.isEmpty ? nil : name }
        return scope.split(separator: "-").map(capitalized).joined(separator: " ")
    }

    private static func readable(_ entry: Substring) -> String {
        // The pull request and commit links end the entry, with any issues
        // it closes after them.
        var text = String(entry.replacing(/(?:\s+\(\[[^\]]*\]\([^)]*\)\))+(?:,\s+closes\s.*)?\s*$/, with: ""))
        // Other links keep their words.
        text = text.replacing(/\[([^\]]*)\]\([^)]*\)/) { String($0.1) }
        text.replace("`", with: "")
        // release-please escapes these.
        text.replace("&lt;", with: "<")
        text.replace("&gt;", with: ">")
        text.replace("&amp;", with: "&")
        // Straight quotes, as typed in commits, to curly (docs/ui-text.md).
        text.replace("\u{27}", with: "\u{2019}")
        text = text.replacing(/"([^"]*)"/) { "\u{201C}\($0.1)\u{201D}" }
        return capitalized(text.trimmingCharacters(in: .whitespaces)[...])
    }

    /// The text with its first letter in upper case, unless its first word
    /// has its own capitals ("iPhone", "mL").
    private static func capitalized(_ text: Substring) -> String {
        let word = text.prefix { !$0.isWhitespace }
        guard let first = text.first, !word.contains(where: \.isUppercase) else { return String(text) }
        return first.uppercased() + text.dropFirst()
    }
}
