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

/// The recipe editor's first sections: the dish's photo and the recipe's
/// rating. The editor presents the camera, photo picker and file panel
/// itself, outside the form (issue #56), and holds the values until Save.
///
/// On the Mac the photo is plan 20's `PhotoSlotSection` (Choose File…,
/// Choose from Photos…, Take Photo…, Replace and Remove), as in Scan Label;
/// the editor's form takes drops and pastes.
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
    /// Opens the stored photo full size.
    let show: () -> Void

    #if os(macOS)
    /// The stored JPEG, decoded for the slot.
    @State private var image: CGImage?

    var body: some View {
        PhotoSlotSection(
            title: "Photo",
            accessibilityName: String(localized: "recipe photo"),
            identifier: "recipe-photo",
            image: photo == nil ? nil : image,
            message: message,
            canTakePhoto: canTakePhoto,
            choose: { source in
                switch source {
                case .file: choose(.file)
                case .photos: choose(.library)
                case .camera: choose(.camera)
                }
            },
            remove: remove,
            show: show
        )
        .task(id: photo) {
            image = photo.flatMap { LabelImage.load(data: $0, maxPixelSize: LabelImage.thumbnailLongestSide) }
        }
        Section("Rating") {
            // Not LabeledContent, which would merge the stars into the row's
            // label for VoiceOver; the stars are their own element.
            HStack {
                Text("How much you like this recipe")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                RatingControl(rating: $rating)
            }
        }
    }
    #else
    var body: some View {
        Section {
            if let photo {
                RecipePhoto(data: photo)
                    .onTapGesture(perform: show)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Shows the photo full size.")
                    .contextMenu {
                        Button("Remove Photo", systemImage: "trash", role: .destructive, action: remove)
                    }
            } else {
                Label("No photo", systemImage: "photo")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .accessibilityIdentifier("recipe-photo-empty")
            }
            if canTakePhoto {
                Button(photo == nil ? "Take Photo" : "Retake Photo", systemImage: "camera") { choose(.camera) }
                    .accessibilityIdentifier("recipe-photo-camera")
            }
            Button(photo == nil ? "Choose from Photos…" : "Replace from Photos…", systemImage: "photo.on.rectangle") { choose(.library) }
                .accessibilityIdentifier("recipe-photo-library")
            if photo != nil {
                Button("Remove Photo", systemImage: "trash", role: .destructive, action: remove)
                    .accessibilityIdentifier("recipe-photo-remove")
            }
            if let message {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("recipe-photo-message")
            }
            // Five large targets across the row, like rating an app. The
            // section header names it.
            RatingControl(rating: $rating, fillsWidth: true)
        } header: {
            Text("Photo and Rating")
        }
    }
    #endif
}

#if os(iOS)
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

#endif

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
