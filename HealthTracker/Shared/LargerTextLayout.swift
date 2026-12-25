import SwiftUI

// Layouts that change at accessibility text sizes, where parts that sit side
// by side squeeze each other until words break. Below those sizes, and always
// on the Mac, each is the plain layout.

/// A row's parts side by side, or, at accessibility sizes, one under the
/// other from the leading edge. Leave a `Spacer` out of the stacked form: it
/// would push the parts apart vertically.
struct AdaptiveRow<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat?
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        layout {
            content
        }
    }

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
    }
}

/// A row's title and value: side by side with the value at the trailing
/// edge, or, at accessibility text sizes, the value under the title. Put it
/// in an `HStack`; either way it fills the row up to what follows it.
struct TitleAndValue<Title: View, Value: View>: View {
    @ViewBuilder let title: Title
    @ViewBuilder let value: Value

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2) {
                title
                value
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            title
            Spacer()
            value
        }
    }
}

extension View {
    /// Puts a `Label`'s icon above its title at accessibility text sizes. The
    /// system wraps the title under the icon there, so its first line is
    /// short and words break.
    func stacksIconAtAccessibilitySizes() -> some View {
        modifier(StackedIcon())
    }
}

private struct StackedIcon: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder
    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            content.labelStyle(StackedIconLabelStyle())
        } else {
            content
        }
    }
}

private struct StackedIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}
