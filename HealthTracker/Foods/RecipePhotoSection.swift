import HealthCore
import LabelScanning
import SwiftUI

/// Where a recipe's photo comes from.
enum RecipePhotoSource {
    /// The camera (iPhone and iPad, or the stub camera in UI tests).
    case camera
    /// The photo library (Photos on the Mac).
    case library
    /// A file, through the open panel (Mac).
    case file
}

/// The recipe editor's first section: the dish's photo and the recipe's
/// rating. The editor presents the camera, photo picker and file panel
/// itself, outside the form (issue #56), and holds the values until Save.
struct RecipePhotoSection: View {
    /// The photo as stored: a JPEG thumbnail.
    let photo: Data?
    /// Shown under the photo, for example when a file couldn't be read.
    let message: String?
    /// Whether Take Photo is offered: a camera is available, or stub mode.
    let canTakePhoto: Bool
    @Binding var rating: Int?
    let choose: (RecipePhotoSource) -> Void
    let remove: () -> Void
    #if os(macOS)
    /// Dropped or pasted images.
    let add: ([CGImage]) -> Void
    #endif

    var body: some View {
        Section {
            if let photo {
                RecipePhoto(data: photo)
                    .contextMenu {
                        Button("Remove Photo", systemImage: "trash", role: .destructive, action: remove)
                    }
                    #if os(macOS)
                    // Delete or Backspace removes the focused photo, as it
                    // removes a focused ingredient.
                    .focusable()
                    .onDeleteCommand(perform: remove)
                    .importsImages(add)
                    #endif
            } else {
                emptyPhoto
            }
            sourceButtons
            if let message {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("recipe-photo-message")
            }
            #if os(iOS)
            // Five large targets across the row, like rating an app. The
            // section header names it.
            RatingControl(rating: $rating, fillsWidth: true)
            #else
            // Not LabeledContent, which would merge the stars into the row's
            // label for VoiceOver; the stars are their own element.
            HStack {
                Text("Rating")
                    .accessibilityHidden(true)
                Spacer()
                RatingControl(rating: $rating, fillsWidth: false)
            }
            #endif
        } header: {
            Text("Photo and Rating")
        }
    }

    private var emptyPhoto: some View {
        Label {
            #if os(macOS)
            Text("No photo. Drop or paste one here, or choose one below.")
            #else
            Text("No photo")
            #endif
        } icon: {
            Image(systemName: "photo")
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityIdentifier("recipe-photo-empty")
        #if os(macOS)
        // Focusable, so ⌘V can paste into it.
        .focusable()
        .importsImages(add)
        #endif
    }

    /// Take Photo and Choose from Library on iPhone and iPad; Choose File…
    /// and Choose from Photos… on the Mac. With a photo they replace it, and
    /// Remove Photo follows.
    @ViewBuilder
    private var sourceButtons: some View {
        let replacing = photo != nil
        #if os(iOS)
        if canTakePhoto {
            Button(replacing ? "Retake Photo" : "Take Photo", systemImage: "camera") { choose(.camera) }
                .accessibilityIdentifier("recipe-photo-camera")
        }
        Button(replacing ? "Replace from Library" : "Choose from Library", systemImage: "photo.on.rectangle") { choose(.library) }
            .accessibilityIdentifier("recipe-photo-library")
        if replacing {
            Button("Remove Photo", systemImage: "trash", role: .destructive, action: remove)
                .accessibilityIdentifier("recipe-photo-remove")
        }
        #else
        HStack {
            Button(replacing ? "Replace with File…" : "Choose File…") { choose(.file) }
                .accessibilityIdentifier("recipe-photo-file")
            Button(replacing ? "Replace from Photos…" : "Choose from Photos…") { choose(.library) }
                .accessibilityIdentifier("recipe-photo-library")
            if canTakePhoto {
                Button(replacing ? "Retake Photo…" : "Take Photo…") { choose(.camera) }
                    .accessibilityIdentifier("recipe-photo-camera")
            }
            if replacing {
                Spacer()
                Button("Remove Photo", role: .destructive, action: remove)
                    .accessibilityIdentifier("recipe-photo-remove")
            }
        }
        #endif
    }
}

/// The recipe's photo in the editor, decoded off the body. The stored
/// thumbnail is 512 px on its longest side, so it is shown no larger.
private struct RecipePhoto: View {
    let data: Data
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
            } else {
                Rectangle().fill(.quaternary)
                    .aspectRatio(4 / 3, contentMode: .fit)
            }
        }
        .frame(maxWidth: 512, maxHeight: 240)
        .clipShape(.rect(cornerRadius: 8))
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Recipe photo")
        .accessibilityIdentifier("recipe-photo")
        .task(id: data) {
            image = LabelImage.load(data: data, maxPixelSize: LabelImage.thumbnailLongestSide)
        }
    }
}

/// Five stars. Tapping a star sets that rating, and tapping the current one
/// clears it. VoiceOver reads it as one adjustable element ("Rating, 4 of 5
/// stars"); on the Mac, when focused, 1 to 5 set it, 0 clears it and the
/// arrow keys adjust it.
struct RatingControl: View {
    @Binding var rating: Int?
    /// Spreads the stars across the available width, each an equal share.
    var fillsWidth = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(RecipeRating.range), id: \.self) { stars in
                Button {
                    rating = RecipeRating.tapping(stars, current: rating)
                } label: {
                    Image(systemName: stars <= (rating ?? 0) ? "star.fill" : "star")
                        .foregroundStyle(stars <= (rating ?? 0) ? Color.yellow : Color.secondary)
                        .imageScale(.large)
                        .frame(minWidth: 28, maxWidth: fillsWidth ? .infinity : 28, minHeight: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rating")
        .accessibilityValue(Self.description(of: rating))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: rating = RecipeRating.incremented(rating)
            case .decrement: rating = RecipeRating.decremented(rating)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("recipe-rating")
        #if os(macOS)
        .focusable()
        .onKeyPress(characters: .decimalDigits) { press in
            guard let digit = Int(press.characters) else { return .ignored }
            if digit == 0 {
                rating = nil
            } else if RecipeRating.range.contains(digit) {
                rating = digit
            } else {
                return .ignored
            }
            return .handled
        }
        .onMoveCommand { direction in
            switch direction {
            case .right, .up: rating = RecipeRating.incremented(rating)
            case .left, .down: rating = RecipeRating.decremented(rating)
            @unknown default: break
            }
        }
        #endif
    }

    /// "4 of 5 stars", or "Not rated".
    static func description(of rating: Int?) -> String {
        guard let rating = RecipeRating.normalized(rating) else { return String(localized: "Not rated") }
        return String(localized: "\(rating) of \(RecipeRating.range.upperBound) stars")
    }
}
