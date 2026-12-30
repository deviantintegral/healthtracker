import Foundation
import HealthCore
#if os(macOS)
import Security
#endif

/// The Calories widget's figures, kept as one small file in the App Group the
/// app shares with its widget extension (a separate process). Compiled into
/// both. Only the app writes it (`WidgetUpdater`).
enum WidgetSnapshotFile {
    /// The widget's kind. Stable: placed widgets refer to it.
    static let widgetKind = "Calories"

    static let fileName = "WidgetSnapshot.json"

    /// The file's URL, or `nil` when this build has no App Group. The group is
    /// the Info.plist's `HealthTrackerAppGroup`, which the
    /// `HEALTHTRACKER_APP_GROUP` build setting fills in.
    static var url: URL? {
        #if os(macOS)
        guard isSignedByATeam else { return nil }
        #endif
        guard let group = Bundle.main.object(forInfoDictionaryKey: "HealthTrackerAppGroup") as? String,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { return nil }
        return container.appending(path: fileName)
    }

    /// The saved snapshot, or `nil` when there is none, it can't be read (as
    /// after a restart, before the first unlock), or it has another format
    /// version.
    static func load(from url: URL? = WidgetSnapshotFile.url) -> WidgetSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? WidgetSnapshot.decode(data)
    }

    /// Replaces the file. It is readable and writable while the device is
    /// locked (after the first unlock), so what Siri, the watch or Apple
    /// Health adds then still arrives. The extension's Data Protection
    /// entitlement keeps the figures off a locked screen.
    static func save(_ snapshot: WidgetSnapshot, to url: URL) throws {
        try snapshot.encoded().write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    #if os(macOS)
    /// Whether the running code's signature names a team. An unsigned build
    /// (the default one, CI's and the Mac VMs') has none, so macOS doesn't
    /// count it as a member of the group and would ask the user, at every
    /// launch, whether it may read another app's data.
    private static let isSignedByATeam: Bool = {
        var code: SecCode?
        var staticCode: SecStaticCode?
        var information: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information) == errSecSuccess,
              let values = information as? [String: Any]
        else { return false }
        return values[kSecCodeInfoTeamIdentifier as String] is String
    }()
    #endif
}
