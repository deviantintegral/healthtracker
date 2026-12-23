import HealthCore
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Settings > Backup & Restore > iCloud Sync: whether this device syncs, when
/// it last uploaded and downloaded, and what is wrong if it can't. The status
/// and its words are HealthCore's (`ICloudSyncTracker`, `ICloudSyncText`).
struct ICloudSyncSection: View {
    /// Optional, so previews without one don't crash.
    @Environment(ICloudSyncMonitor.self) private var monitor: ICloudSyncMonitor?

    /// Whether Copy Details just copied, so it can say so for a moment.
    @State private var hasCopied = false

    private var status: ICloudSyncStatus { monitor?.status ?? .off }

    private var isProblem: Bool {
        if case .problem = status { true } else { false }
    }

    var body: some View {
        Section("iCloud Sync") {
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("Status") {
                    if isProblem {
                        Label(ICloudSyncText.title(status), systemImage: "exclamationmark.triangle.fill")
                            .labelStyle(StatusLabelStyle())
                    } else {
                        Text(ICloudSyncText.title(status))
                    }
                }
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // One stop in VoiceOver. All in the label: the Mac doesn't expose
            // a value on an element like this.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Status, \(ICloudSyncText.title(status)). \(detail)")
            .accessibilityIdentifier("icloud-status")

            if status != .off {
                LabeledContent("Last Upload", value: time(monitor?.lastUpload))
                    .accessibilityIdentifier("icloud-last-upload")
                LabeledContent("Last Download", value: time(monitor?.lastDownload))
                    .accessibilityIdentifier("icloud-last-download")
            }
            if isProblem {
                Button(hasCopied ? "Details Copied" : "Copy Details", action: copyDetails)
                    .accessibilityIdentifier("icloud-copy-details")
            }
        }
        .task { await monitor?.checkAccount() }
        .task(id: hasCopied) {
            guard hasCopied else { return }
            try? await Task.sleep(for: .seconds(3))
            hasCopied = false
        }
    }

    private var detail: String {
        #if os(macOS)
        ICloudSyncText.detail(status, on: .macOS)
        #else
        ICloudSyncText.detail(status, on: .iOS)
        #endif
    }

    private func time(_ date: Date?) -> String {
        date?.formatted(date: .abbreviated, time: .shortened) ?? String(localized: "Never")
    }

    private func copyDetails() {
        guard let details = monitor?.details else { return }
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(details, forType: .string)
        #else
        UIPasteboard.general.string = details
        #endif
        hasCopied = true
        AccessibilityNotification.Announcement(String(localized: "Details Copied")).post()
    }
}

/// The symbol beside the words, in orange: a problem doesn't rely on colour.
private struct StatusLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            configuration.icon.foregroundStyle(.orange)
            configuration.title
        }
    }
}

#Preview("Problem") {
    let monitor = ICloudSyncMonitor(tracker: nil, defaults: nil)
    monitor.run(.storageFull)
    return Form { ICloudSyncSection() }
        .environment(monitor)
}
