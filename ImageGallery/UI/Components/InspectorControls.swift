import SwiftUI

/// Shared heading hierarchy. Each host retains its own dismissal shortcut.
struct InspectorHeading<Context: View>: View {
    let title: String
    @ViewBuilder let context: Context

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                heading
                detail
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                heading
                detail
            }
        }
    }

    private var heading: some View {
        Text(title)
            .font(Typography.panelTitle)
            .foregroundStyle(Surface.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private var detail: some View {
        context
            .font(Typography.panelFieldValue)
            .foregroundStyle(Surface.textSecondary)
    }
}

struct InspectorCloseButton: View {
    let label: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: IconNames.xmark)
                .font(Typography.panelFieldLabel.weight(.medium))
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

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.focusEffect, shape)
            .modifier(InspectorControlFeedback(shape: shape, pressed: configuration.isPressed, dimsIdleLabel: true))
            .opacity(enabled ? 1 : 0.5)
    }
}

extension View {
    func inspectorMenuControl() -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
        return menuStyle(.borderlessButton)
            .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
            .contentShape(.focusEffect, shape)
            .modifier(InspectorControlFeedback(shape: shape, pressed: false, dimsIdleLabel: false))
    }
}

/// Native menus own their open/pressed treatment. Only the resting surface is shared.
private struct InspectorControlFeedback<S: Shape>: ViewModifier {
    let shape: S
    let pressed: Bool
    let dimsIdleLabel: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.controlActiveState) private var windowState
    @State private var hovered = false

    func body(content: Content) -> some View {
        let interactive = enabled && windowState != .inactive
        let active = interactive && (hovered || pressed)
        content
            .foregroundStyle(dimsIdleLabel && !active ? Surface.textSecondary : Surface.textPrimary)
            .background(active ? (pressed ? Surface.pressed : Surface.hover) : Color.clear, in: shape)
            .onHover { hovered = interactive && $0 }
            .onDisappear { hovered = false }
            .onChange(of: interactive) { _, available in
                if !available { hovered = false }
            }
            .controlMotion(hovered: interactive && hovered, pressed: interactive && pressed)
    }
}

struct InspectorSection<Content: View>: View {
    let title: String
    var divided = false
    var rowSpacing = PhotosChromeRhythm.inspectorRowSpacing
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(title)
                .font(Typography.panelGroupTitle)
                .foregroundStyle(Surface.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: rowSpacing) {
                content
            }
        }
        .sectionDivider(
            visible: divided,
            stackSpacing: PhotosChromeRhythm.inspectorSectionSpacing,
            gap: PhotosChromeRhythm.inspectorDividedSpacing
        )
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

    var body: some View {
        Text(value)
            .font(Typography.panelReadout)
            .foregroundStyle(Surface.textPrimary)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .textSelection(.enabled)
            .help(value)
    }
}
