import SwiftUI

/// Preserve the Button role and keyboard shortcut supplied by the dialog.
private struct CommitButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        let foreground: Color = scheme == .dark ? .black : .white
        let strong = contrast == .increased || increaseContrastOverride
        configuration.label
            .font(Typography.body.weight(.medium))
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: LayoutMetrics.controlHeight)
            .background(InkPalette.link, in: shape)
            .overlay {
                shape.strokeBorder(configuration.isPressed ? foreground : (strong || (enabled && hovered) ? Surface.textPrimary : .clear),
                                   lineWidth: configuration.isPressed ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .contentShape(shape)
            .onHover { hovered = $0 }
            .controlMotion(hovered: hovered, pressed: configuration.isPressed)
            .opacity(enabled ? 1 : 0.5)
    }
}

extension View {
    func sheetPrimaryActionStyle() -> some View {
        buttonStyle(CommitButtonStyle())
    }

    func sheetSecondaryActionStyle() -> some View {
        buttonStyle(FormActionButtonStyle(emphasis: .primary))
    }

    func sheetDestructiveActionStyle() -> some View {
        buttonStyle(FormActionButtonStyle(emphasis: .replacement))
    }
}
