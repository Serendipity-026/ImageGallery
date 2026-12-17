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

    @State private var isHovered = false
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isInactive: Bool { controlActiveState == .inactive }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.monochrome)
                    .imageScale(.medium)
                    .foregroundStyle(SidebarStyle.iconColor(isSelected: isSelected, isInactive: isInactive))
                    .frame(width: iconWidth)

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
                            .foregroundStyle(SidebarStyle.subtitleColor(isSelected: isSelected, isInactive: isInactive))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let count {
                    Text(count, format: .number)
                        .font(Typography.sidebarCount)
                        .foregroundStyle(SidebarStyle.countColor(isSelected: isSelected, isInactive: isInactive))
                        .monospacedDigit()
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
                if let fill {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(fill)
                }
            }
            .overlay {
                if let border {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(border, lineWidth: 1)
                }
            }
            .controlMotion(hovered: isHovered, pressed: configuration.isPressed)
            .animation(
                Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
                value: isSelected
            )
    }
}
