import Foundation
import Testing
@testable import HealthCore

/// What's New: reading release-please's changelog, and which releases an
/// update shows.
struct ReleaseNotesTests {
    private static let link = "([#1](https://example.com/issues/1)) ([abc1234](https://example.com/commit/abc1234))"

    private let sample = """
        # Changelog

        ## [0.10.0](https://example.com/compare/v0.9.0...v0.10.0) (2027-01-02)


        ### ⚠ BREAKING CHANGES

        * **log:** repeated below

        ### Features

        * **reference-foods:** add "survey" foods \(link)
        * **ci:** upload builds \(link)
        * mL sizes don't round \(link), closes [#9](https://example.com/issues/9)

        ### Bug Fixes

        * **log:** follow-ups from [#52](https://example.com/issues/52) for `EntryForm` &lt;3 (again) \(link)

        ### Performance Improvements

        * **watch:** open faster \(link)

        ### Reverts

        * **log:** not shown \(link)

        ## [0.9.0](https://example.com/compare/v0.8.0...v0.9.0) (2027-01-01)

        ### Bug Fixes

        * **ui-tests:** nothing people see \(link)

        ## 0.8.0 (2026-12-31)

        ### Features

        * **app:** first release \(link)
        """

    @Test func readsAChangelog() {
        #expect(Changelog.releases(in: sample) == [
            ReleaseNotes(version: "0.10.0", groups: [
                .init(kind: .new, notes: [
                    .init(area: "Reference Foods", text: "Add “survey” foods"),
                    .init(text: "mL sizes don’t round"),
                ]),
                .init(kind: .improved, notes: [.init(area: "Apple Watch", text: "Open faster")]),
                .init(kind: .fixed, notes: [.init(area: "Log", text: "Follow-ups from #52 for EntryForm <3 (again)")]),
            ]),
            // 0.9.0 has nothing to show.
            ReleaseNotes(version: "0.8.0", groups: [.init(kind: .new, notes: [.init(text: "First release")])]),
        ])
        #expect(Changelog.releases(in: "").isEmpty)
    }

    /// The bundled file: release-please changing its format would otherwise
    /// only show as an empty screen.
    @Test func readsTheRepositoryChangelog() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../../..").standardized
        let markdown = try String(contentsOf: root.appending(path: "CHANGELOG.md"), encoding: .utf8)
        let releases = Changelog.releases(in: markdown)
        #expect(releases.last?.version == "0.1.0")
        #expect(releases.contains { $0.version == "0.2.0" })
        for note in releases.flatMap(\.groups).flatMap(\.notes) {
            #expect(!note.text.contains("]("), "A link is left in: \(note.text)")
            #expect(!note.text.contains("**"), "Markdown is left in: \(note.text)")
            #expect(!note.text.contains("github.com"), "A URL is left in: \(note.text)")
        }
    }

    @Test func versionsCompareByNumber() throws {
        let nine = try #require(ReleaseVersion("0.9.0")), ten = try #require(ReleaseVersion("0.10.0"))
        #expect(nine < ten)
        #expect(ReleaseVersion("1.0") == ReleaseVersion("1.0.0"))
        #expect(ReleaseVersion("—") == nil)
        #expect(ReleaseVersion("") == nil)
    }

    private func shown(_ settings: OnboardingSettings, version: String) -> [String] {
        OnboardingRules.whatsNew(settings, version: version, releases: Changelog.releases(in: sample)).map(\.version)
    }

    @Test func anUpdateShowsEveryReleaseSinceTheLastSeen() {
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.7.0"), version: "0.10.0") == ["0.10.0", "0.8.0"])
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.8.0"), version: "0.10.0") == ["0.10.0"])
        // Nothing past the running version, nothing seen, nothing going back.
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.7.0"), version: "0.8.0") == ["0.8.0"])
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.10.0"), version: "0.10.0").isEmpty)
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.10.0"), version: "0.8.0").isEmpty)
        // Only entries people don't see.
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.8.0"), version: "0.9.0").isEmpty)
        #expect(shown(.init(welcomeSeen: true, notesSeenThrough: "0.7.0"), version: "—").isEmpty)
    }

    @Test func aNewUserSeesNoneAndAnUnknownLastVersionOnlyTheNewest() {
        #expect(shown(.init(), version: "0.10.0").isEmpty)
        #expect(shown(.init(welcomeSeen: false, notesSeenThrough: "0.8.0"), version: "0.10.0").isEmpty)
        #expect(shown(.init(welcomeSeen: true), version: "0.10.0") == ["0.10.0"])
    }

    @Test func seenNotesAreKept() throws {
        let start = OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 2)
        let seen = OnboardingRules.notesSeen(start, version: "0.9.0")
        #expect(seen == OnboardingSettings(welcomeSeen: true, tipsOff: true, tipGeneration: 2, notesSeenThrough: "0.9.0"))
        #expect(OnboardingRules.notesSeen(seen, version: "0.10.0").notesSeenThrough == "0.10.0")
        #expect(OnboardingRules.notesSeen(seen, version: "0.8.0") == seen)
        #expect(OnboardingRules.notesSeen(seen, version: "—") == seen)
        #expect(OnboardingRules.shownAgain(seen).notesSeenThrough == "0.9.0")
        #expect(try JSONDecoder().decode(OnboardingSettings.self, from: JSONEncoder().encode(seen)) == seen)
    }

    @Test func uiTestsSeeNotesOnlyWhenAsked() {
        let plain = OnboardingRules.uiTestLaunch(showWelcome: false, showTips: false, version: "0.10.0")
        #expect(shown(plain, version: "0.10.0").isEmpty)
        let asked = OnboardingRules.uiTestLaunch(showWelcome: false, showTips: false, showWhatsNew: true, version: "0.10.0")
        #expect(shown(asked, version: "0.10.0") == ["0.10.0", "0.8.0"])
    }
}
