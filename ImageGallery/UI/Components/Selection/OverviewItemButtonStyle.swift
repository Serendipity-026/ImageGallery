import SwiftUI

/// Keep photo pixels, keeper borders and the keyboard focus ring independent.
struct OverviewItemButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = enabled && configuration.isPressed
        let active = enabled && (hovered || pressed)
        let strong = contrast == .increased || increaseContrastOverride
        configuration.label
            .foregroundStyle(Surface.textPrimary)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(active ? Surface.textSecondary : .clear,
                                  lineWidth: pressed || strong ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .onHover { hovered = $0 }
            .controlMotion(hovered: hovered, pressed: pressed)
            .opacity(enabled ? 1 : 0.5)
    }
}
