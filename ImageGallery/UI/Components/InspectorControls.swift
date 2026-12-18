import SwiftUI

/// Shared heading hierarchy. Each host retains its own dismissal shortcut.
struct InspectorHeading<Context: View>: View {
    let title: String
    @ViewBuilder let context: Context

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(Typography.panelTitle)
                .foregroundStyle(Surface.textPrimary)
                .accessibilityAddTraits(.isHeader)
            context
                .font(Typography.panelSupporting)
                .foregroundStyle(Surface.textSecondary)
        }
    }
}

struct InspectorCloseButton: View {
    let label: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: IconNames.xmark)
                .font(Typography.panelFieldLabel)
                .frame(width: PhotosChromeRhythm.panelActionHeight, height: PhotosChromeRhythm.panelActionHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(InspectorButtonStyle(
            shape: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
        ))
        .help(label)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

struct InspectorButtonStyle<S: Shape>: ButtonStyle {
    let shape: S
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let active = enabled && (hovered || configuration.isPressed)
        configuration.label
            .foregroundStyle(active ? Surface.textPrimary : Surface.textSecondary)
            .background(active ? (configuration.isPressed ? Surface.pressed : Surface.hover) : Color.clear, in: shape)
            .opacity(enabled ? 1 : 0.5)
            .onHover { hovered = $0 }
            .controlMotion(hovered: hovered, pressed: configuration.isPressed)
    }
}

struct InspectorSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: PhotosChromeRhythm.inspectorRowSpacing) {
            Text(title)
                .font(Typography.panelGroupTitle)
                .foregroundStyle(Surface.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content
        }
    }
}

/// Align the label with the first row of swatches or chips even when choices wrap.
/// Text-only values share the same minimum height as a compact control.
struct InspectorChoiceRow<Content: View>: View {
    let label: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.panelFieldLabel)
                .foregroundStyle(Surface.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: PhotosChromeRhythm.inspectorLabelWidth, alignment: .leading)
                .frame(minHeight: PhotosChromeRhythm.panelActionHeight, alignment: .leading)
            content()
                .frame(maxWidth: .infinity, minHeight: PhotosChromeRhythm.panelActionHeight, alignment: .leading)
        }
    }
}

struct InspectorReadout: View {
    let value: String
    var maximumLines: Int = 1

    var body: some View {
        Text(value)
            .font(Typography.panelFieldValue.monospacedDigit())
            .foregroundStyle(Surface.textPrimary)
            .lineLimit(maximumLines)
            .truncationMode(.middle)
            .fixedSize(horizontal: false, vertical: maximumLines > 1)
            .frame(maxWidth: .infinity, alignment: maximumLines > 1 ? .leading : .trailing)
            .textSelection(.enabled)
            .help(value)
    }
}
