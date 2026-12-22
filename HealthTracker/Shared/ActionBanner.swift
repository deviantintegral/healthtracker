import Combine
import SwiftUI

/// A short confirmation at the bottom of a list, with one action: Log
/// Again's "Added to today's Breakfast" with Show Today, Add Food's
/// "Logged Oats" with Undo, and the Log's "Deleted Banana" with Undo.
///
/// It goes by itself after a few seconds, or on a swipe down (iOS). With
/// VoiceOver or Switch Control on it has no timer, because reaching the
/// button can take longer than any fixed time; a Dismiss action and escape
/// close it.
struct ActionBanner: View {
    /// Identifies what the banner reports, so the next one, even with the
    /// same message, gets its full time.
    let id: UUID
    let message: String
    var systemImage = "checkmark.circle.fill"
    let actionTitle: LocalizedStringKey
    /// Identifiers for the message and the action.
    let identifiers: (message: String, action: String)
    let action: () -> Void
    /// Hides this banner, and only this one: its timer can still end while
    /// it animates away, when the next banner already shows.
    let dismiss: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControlEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #if os(iOS)
    /// How far a swipe has pulled the banner down. Springs back to 0 when
    /// the swipe ends or the system cancels it.
    @GestureState(resetTransaction: Transaction(animation: .default)) private var dragOffset: CGFloat = 0
    #endif

    var body: some View {
        content
            .accessibilityElement(children: .contain)
            #if os(iOS)
            .offset(y: dragOffset)
            .gesture(swipeDown)
            #endif
            .task(id: Countdown(banner: id, duration: duration)) {
                guard let duration else { return }
                try? await Task.sleep(for: duration)
                // Cancelled when the banner goes or another replaces it.
                if !Task.isCancelled { dismiss() }
            }
    }

    /// One slim line; at accessibility text sizes the message wraps, with
    /// the action below, so nothing truncates.
    @ViewBuilder
    private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                label
                actionButton
            }
            .padding(16)
            .background { surface(.rect(cornerRadius: 20)) }
        } else {
            HStack(spacing: 12) {
                label
                    .lineLimit(1)
                    // "Added to today's Breakfast" just misses fitting
                    // beside Show Today; long food names still truncate.
                    .minimumScaleFactor(0.8)
                    .truncationMode(.middle)
                actionButton
                    .fixedSize()
            }
            .padding(.horizontal, 16)
            #if os(macOS)
            .padding(.vertical, 8)
            #endif
            .background { surface(.capsule) }
        }
    }

    /// The shadow is the shape's own: on the whole banner, the text would
    /// cast one through the material too.
    private func surface(_ shape: some Shape) -> some View {
        shape
            .fill(.regularMaterial)
            .shadow(radius: 4, y: 2)
    }

    /// One element that reads the message, without the symbol's name.
    private var label: some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Dismiss", dismiss)
        .accessibilityAction(.escape, dismiss)
        .accessibilityIdentifier(identifiers.message)
    }

    private var actionButton: some View {
        Button(action: action) {
            Text(actionTitle)
                .fontWeight(.semibold)
                .minimumHitTarget()
        }
        .buttonStyle(.borderless)
        .accessibilityAction(named: "Dismiss", dismiss)
        .accessibilityAction(.escape, dismiss)
        .accessibilityIdentifier(identifiers.action)
    }

    #if os(iOS)
    /// Follows the finger down and dismisses past a short distance, or on a
    /// flick.
    private var swipeDown: some Gesture {
        DragGesture(minimumDistance: 10)
            .updating($dragOffset) { value, offset, _ in offset = max(0, value.translation.height) }
            .onEnded { value in
                if value.translation.height > 20 || value.predictedEndTranslation.height > 60 {
                    dismiss()
                }
            }
    }
    #endif

    // MARK: Time on screen

    /// `nil` for no timer.
    private var duration: Duration? {
        voiceOverEnabled || switchControlEnabled ? nil : Self.standardDuration
    }

    private struct Countdown: Hashable {
        let banner: UUID
        let duration: Duration?
    }

    /// Launch argument that, with `AppStore.uiTestingArgument`, gives
    /// banners a timer of this many seconds. UI tests have none otherwise,
    /// so a slow machine doesn't race it.
    static let secondsArgument = "-banner-seconds"

    private static let standardDuration: Duration? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains(AppStore.uiTestingArgument) else { return .seconds(5) }
        guard let index = arguments.firstIndex(of: secondsArgument) else { return nil }
        return arguments.dropFirst(index + 1).first.flatMap { Int($0) }.map { .seconds($0) }
    }()
}

extension View {
    /// Calls `expire` as soon as `undoManager` opens another undo group,
    /// undoes or redoes, so an Undo banner can only ever undo its own
    /// change. Apply it to a banner shown after its change was made: the
    /// change's own group is already open by then.
    func expiresOnUndoChange(of undoManager: UndoManager?, perform expire: @escaping () -> Void) -> some View {
        onReceive(UndoChanges.publisher(for: undoManager)) { _ in expire() }
    }
}

private enum UndoChanges {
    static func publisher(for undoManager: UndoManager?) -> AnyPublisher<Notification, Never> {
        guard let undoManager else { return Empty().eraseToAnyPublisher() }
        let center = NotificationCenter.default
        return Publishers.Merge3(
            center.publisher(for: .NSUndoManagerDidOpenUndoGroup, object: undoManager),
            center.publisher(for: .NSUndoManagerDidUndoChange, object: undoManager),
            center.publisher(for: .NSUndoManagerDidRedoChange, object: undoManager)
        )
        .eraseToAnyPublisher()
    }
}
