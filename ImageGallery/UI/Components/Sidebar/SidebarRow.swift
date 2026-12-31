import SwiftUI

/// A custom sidebar row used by both the main window sidebar and the
/// settings sidebar. Selection is painted by the button style instead of
/// the platform list so the warm brand treatment stays consistent.
struct SidebarSelectableRow: View {
    let systemImage: String
    let title: String
    var subtitle: String?
    var count: Int?
    let isSelected: Bool
    var minHeight: CGFloat = LayoutMetrics.sidebarRowMinHeight
    var iconWidth: CGFloat = SidebarStyle.iconWidth
    var horizontalInset: CGFloat = SidebarStyle.horizontalInset
    var cornerRadius: CGFloat = SidebarStyle.cornerRadius
    var titleFont: Font = Typography.body
    var selectionBackground: Color? = nil
    let action: () -> Void

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.sidebarKeyboardFocused) private var keyboardFocused
    @State private var isHovered = false
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isInactive: Bool { controlActiveState == .inactive }

    private var detailInk: Color {
        SidebarStyle.detailColor(isSelected: isSelected, isInactive: isInactive, isHovered: isEnabled && isHovered)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.monochrome)
                    .imageScale(.medium)
                    .foregroundStyle(SidebarStyle.iconColor(isSelected: isSelected, isInactive: isInactive))
                    .frame(width: iconWidth)
                    // The stack’s lower layers extend 1 pt below the row center.
                    .offset(y: systemImage == "square.stack.3d.up" ? -1 : 0)

                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(title)
                        .font(titleFont)
                        .foregroundStyle(SidebarStyle.titleColor(isSelected: isSelected, isInactive: isInactive))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .help(title)

                    if let subtitle {
                        Text(subtitle)
                            .font(Typography.caption2)
                            .foregroundStyle(detailInk)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if isSelected && (differentiateWithoutColor || colorSchemeContrast == .increased) {
                    Image(systemName: "checkmark")
                        .font(Typography.caption.weight(.semibold))
                        .foregroundStyle(SidebarStyle.titleColor(isSelected: true, isInactive: isInactive))
                        .accessibilityHidden(true)
                }

                if let count, count > 0 {
                    Text(count, format: .number)
                        .font(Typography.sidebarCount)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .monospacedDigit()
                        .foregroundStyle(detailInk)
                        .lineLimit(1)
                        .layoutPriority(1)
                }
            }
            .padding(.horizontal, horizontalInset)
            .frame(minHeight: minHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SidebarRowButtonStyle(
            isSelected: isSelected,
            selectionBackground: selectionBackground,
            isHovered: isHovered,
            isInactive: isInactive,
            colorSchemeContrast: colorSchemeContrast,
            cornerRadius: cornerRadius,
            reduceMotion: reduceMotion
        ))
        .overlay(alignment: .leading) {
            if keyboardFocused && isSelected && !isInactive {
                Capsule()
                    .fill(InkPalette.primary)
                    .frame(width: 2)
                    .padding(.vertical, Spacing.xsPlus)
                    .offset(x: -Spacing.xs)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onHover { isHovered = $0 }
        .focusable(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var accessibilityValue: String {
        if let subtitle { return subtitle }
        if let count { return String(count) }
        return ""
    }
}

private struct SidebarRowButtonStyle: ButtonStyle {
    let isSelected: Bool
    let selectionBackground: Color?
    let isHovered: Bool
    let isInactive: Bool
    let colorSchemeContrast: ColorSchemeContrast
    let cornerRadius: CGFloat
    let reduceMotion: Bool
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let preferred = isSelected && !isInactive && colorSchemeContrast == .standard ? selectionBackground : nil
        let fill = preferred ?? SidebarStyle.rowFill(
            isSelected: isSelected,
            isHovered: enabled && isHovered,
            isPressed: enabled && configuration.isPressed,
            isInactive: isInactive
        )
        let border = SidebarStyle.rowBorder(
            isSelected: isSelected,
            isInactive: isInactive,
            colorSchemeContrast: colorSchemeContrast
        )

        configuration.label
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(fill ?? .clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(border ?? .clear, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .controlMotion(hovered: isHovered, pressed: configuration.isPressed)
            .animation(
                isSelected ? Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion) : nil,
                value: isSelected
            )
    }
}
