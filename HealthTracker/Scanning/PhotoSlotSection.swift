#if os(macOS)
import SwiftUI

/// Where a photo for one slot comes from on the Mac.
enum PhotoSource {
    case file
    case photos
    case camera
}

/// One photo slot of a Mac sheet that collects photos, such as Scan Label's
/// Front and Nutrition Panel: the photo or a placeholder, and buttons that
/// fill this slot only. Empty, it offers Choose File…, Choose from Photos…
/// and Take Photo…; with a photo, Replace (the same three) and Remove.
///
/// The sheet presents the file panel, Photos picker and camera once for
/// all its slots, remembering which slot asked.
struct PhotoSlotSection: View {
    let title: LocalizedStringKey
    /// The slot's name in VoiceOver labels, for example "front photo".
    let accessibilityName: String
    /// Prefix of the slot's accessibility identifiers, for example
    /// `capture-front`.
    let identifier: String
    let image: CGImage?
    /// Shown under the slot, for example when a file couldn't be read.
    var message: String?
    /// Whether Take Photo… is offered: a camera is connected, or stub mode.
    var canTakePhoto: Bool
    let choose: (PhotoSource) -> Void
    let remove: () -> Void
    /// Opens the photo full size; the photo is a button when set.
    var show: (() -> Void)?

    var body: some View {
        Section(title) {
            if let image {
                HStack(alignment: .top) {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 160)
                        .accessibilityElement()
                        .accessibilityLabel(Text(accessibilityName))
                        .accessibilityIdentifier("\(identifier)-photo")
                        .onTapGesture { show?() }
                        .accessibilityAddTraits(show == nil ? [] : .isButton)
                        .accessibilityHint(show == nil ? Text("") : Text("Shows the photo full size."))
                    Spacer()
                    VStack(alignment: .trailing) {
                        Menu("Replace") { sourceButtons(prefix: "replace") }
                            .fixedSize()
                            .accessibilityLabel("Replace the \(accessibilityName)")
                            .accessibilityIdentifier("\(identifier)-replace")
                        Button("Remove", role: .destructive, action: remove)
                            .accessibilityLabel("Remove the \(accessibilityName)")
                            .accessibilityIdentifier("\(identifier)-remove")
                    }
                }
            } else {
                Text("No photo").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                HStack {
                    sourceButtons(prefix: nil)
                }
            }
            if let message {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("\(identifier)-message")
            }
        }
    }

    /// The three sources, as buttons or as the Replace menu's items.
    @ViewBuilder
    private func sourceButtons(prefix: String?) -> some View {
        let id = prefix.map { "\(identifier)-\($0)" } ?? identifier
        Button("Choose File…") { choose(.file) }
            .accessibilityLabel("Choose a file for the \(accessibilityName)")
            .accessibilityIdentifier("\(id)-choose-file")
        Button("Choose from Photos…") { choose(.photos) }
            .accessibilityLabel("Choose the \(accessibilityName) from Photos")
            .accessibilityIdentifier("\(id)-choose-photos")
        if canTakePhoto {
            Button("Take Photo…") { choose(.camera) }
                .accessibilityLabel("Take the \(accessibilityName) with a camera")
                .accessibilityIdentifier("\(id)-take-photo")
        }
    }
}

#endif
