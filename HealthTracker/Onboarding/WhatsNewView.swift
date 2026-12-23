import HealthCore
import SwiftUI

extension ReleaseNotes {
    /// The app's own notes: the repository's CHANGELOG.md, which project.yml
    /// copies into the bundle. release-please updates it in the same commit
    /// as the version, so a release always carries its own notes.
    static func bundled() -> [ReleaseNotes] {
        guard let url = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md"),
              let markdown = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        return Changelog.releases(in: markdown)
    }
}

extension ReleaseNotes.Kind {
    var localizedTitle: String {
        switch self {
        case .new: String(localized: "New")
        case .improved: String(localized: "Improved")
        case .fixed: String(localized: "Fixed")
        }
    }
}

/// The sheet shown once after an update, with every release since the last
/// one this device saw.
struct WhatsNewSheet: View {
    let releases: [ReleaseNotes]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            WhatsNewList(releases: releases)
                .navigationTitle("What’s New")
                .safeAreaInset(edge: .bottom) {
                    WelcomeButtonBar(progress: nil) {
                        Button("Continue") { dismiss() }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                            .accessibilityIdentifier("whats-new-continue")
                    }
                }
        }
        #if os(macOS)
        // Escape closes it too, as nothing is lost.
        .onExitCommand { dismiss() }
        // The welcome's size, which fits the main window's default height.
        .frame(width: 520, height: 440)
        #endif
    }
}

/// Every release's notes: Settings > About > What's New on iPhone and iPad,
/// and its own window on the Mac.
struct WhatsNewView: View {
    @State private var releases: [ReleaseNotes]?

    var body: some View {
        Group {
            if let releases {
                if releases.isEmpty {
                    ContentUnavailableView(
                        "No Release Notes", systemImage: "sparkles",
                        description: Text("They’ll appear here after an update."))
                } else {
                    WhatsNewList(releases: releases)
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("What’s New")
        .task {
            releases = await Task.detached(priority: .userInitiated) { ReleaseNotes.bundled() }.value
        }
    }
}

/// Releases as a list, a section for each kind of change. A release's first
/// section names its version.
private struct WhatsNewList: View {
    /// A form flattens nested `ForEach`es, so every section and row has an ID
    /// of its own in the whole list. With only the kind as its ID, one
    /// release's New section was drawn in place of another's.
    private struct Entry: Identifiable {
        let id: String
        /// Set on a release's first section.
        let version: String?
        let kind: ReleaseNotes.Kind
        let rows: [Row]
    }

    private struct Row: Identifiable {
        let id: String
        let note: ReleaseNotes.Note
    }

    private let entries: [Entry]

    init(releases: [ReleaseNotes]) {
        entries = releases.flatMap { release in
            release.groups.enumerated().map { index, group in
                let id = "\(release.version)-\(group.kind.rawValue)"
                return Entry(
                    id: id, version: index == 0 ? release.version : nil, kind: group.kind,
                    rows: group.notes.enumerated().map { Row(id: "\(id)-\($0.offset)", note: $0.element) })
            }
        }
    }

    var body: some View {
        Form {
            ForEach(entries) { entry in
                Section {
                    ForEach(entry.rows) { row($0.note) }
                } header: {
                    VStack(alignment: .leading, spacing: 4) {
                        if let version = entry.version {
                            Text("Version \(version)")
                                .font(.title3.bold())
                                .foregroundStyle(.primary)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("whats-new-version-\(version)")
                        }
                        Text(entry.kind.localizedTitle)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .textCase(nil)
                }
            }
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("whats-new")
    }

    private func row(_ note: ReleaseNotes.Note) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let area = note.area {
                Text(verbatim: area)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: note.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("whats-new-note")
    }
}

#if os(macOS)
/// What's New in its own window on the Mac (Help > What's New in
/// HealthTracker).
struct WhatsNewWindow: View {
    var body: some View {
        NavigationStack {
            WhatsNewView()
        }
        .frame(minWidth: 460, idealWidth: 540, minHeight: 480, idealHeight: 640)
    }
}

/// Help > What's New in HealthTracker. It has no shortcut: Help items
/// conventionally have none (a recorded exception to the shortcut rule).
struct WhatsNewCommands: Commands {
    static let windowID = "whats-new"

    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .help) {
            Button("What’s New in HealthTracker") { openWindow(id: Self.windowID) }
        }
    }
}
#endif

#Preview {
    WhatsNewSheet(releases: [
        ReleaseNotes(version: "0.3.0", groups: [
            .init(kind: .new, notes: [.init(area: "Apple Watch", text: "Log quick calories from the Apple Watch")]),
            .init(kind: .fixed, notes: [.init(text: "Bring large titles back after scrolling on iPhone")]),
        ]),
    ])
}
