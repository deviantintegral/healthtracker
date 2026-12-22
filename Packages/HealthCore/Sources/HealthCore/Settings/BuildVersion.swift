/// Formats the version shown in Settings and the Mac About panel.
///
/// A valid commit hash (Debug builds) wins over the build number, which
/// names a TestFlight or release build.
///
/// Debug builds stamp the short git commit into the app's Info.plist as
/// `HTGitCommit` with a build script (suffixed `-dirty` for uncommitted
/// changes). Anything that isn't exactly seven lowercase hex digits with an
/// optional `-dirty` (missing, empty, or an unexpanded build setting) is
/// ignored, so the version never shows as "0.1.0 ()".
public enum BuildVersion {
    public static func display(marketingVersion: String, build: String?, commit: String?) -> String {
        if let commit, isCommit(commit) { return "\(marketingVersion) (\(commit))" }
        guard let build, !build.isEmpty else { return marketingVersion }
        return "\(marketingVersion) (\(build))"
    }

    private static func isCommit(_ value: String) -> Bool {
        var hash = Substring(value)
        if hash.hasSuffix("-dirty") { hash = hash.dropLast("-dirty".count) }
        return hash.utf8.count == 7
            && hash.utf8.allSatisfy { ($0 >= 0x30 && $0 <= 0x39) || ($0 >= 0x61 && $0 <= 0x66) }
    }
}
