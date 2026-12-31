import SwiftUI

struct PhotosSidebarSectionHeader: View {
    @State private var isHovered = false
    @FocusState private var isCreateFocused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let title: String
    private let roleHint: String?
    private let help: String?
    private let createAccessibilityIdentifier: String?
    private let alwaysShowCreate: Bool
    private let action: (() -> Void)?
    private let isExpanded: Bool?
    private let onToggle: (() -> Void)?

    init(
        _ title: String,
        roleHint: String? = nil,
        help: String? = nil,
        createAccessibilityIdentifier: String? = nil,
        alwaysShowCreate: Bool = false,
        action: (() -> Void)? = nil,
        isExpanded: Bool? = nil,
        onToggle: (() -> Void)? = nil
    ) {
        self.title = title
        self.roleHint = roleHint
        self.help = help
        self.createAccessibilityIdentifier = createAccessibilityIdentifier
        self.alwaysShowCreate = alwaysShowCreate
        self.action = action
        self.isExpanded = isExpanded
        self.onToggle = onToggle
    }

    var body: some View {
        HStack(spacing: Spacing.xsPlus) {
            if let onToggle, let isExpanded {
                Button(action: onToggle) {
                    headerLabel
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityValue(Text(isExpanded ? Copy.Accessibility.a11ySectionExpanded : Copy.Accessibility.a11ySectionCollapsed))
                .accessibilityHint(isExpanded ? Copy.Accessibility.a11ySectionExpandHint : Copy.Accessibility.a11ySectionCollapseHint)
            } else {
                headerLabel
                    .accessibilityHint(roleHint ?? "")
            }

            if let action {
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(Typography.sectionChevron)
                        .foregroundStyle(InkPalette.primary)
                        .frame(
                            width: LayoutMetrics.sidebarCreateButton,
                            height: LayoutMetrics.sidebarCreateButton
                        )
                        .background {
                            RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                                .fill(InkPalette.primary.opacity(isHovered ? 0.10 : 0))
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .focusable()
                .focused($isCreateFocused)
                // The add affordance stays quiet for pointer browsing, but
                // must be visible and reachable when VoiceOver is active.
                .opacity(isCreateControlVisible ? 1 : 0)
                .controlMotion(hovered: isHovered)
                .allowsHitTesting(isCreateControlVisible)
                .accessibilityHidden(!isCreateControlVisible)
                .help(help ?? title)
                .accessibilityLabel(help ?? title)
                .accessibilityIdentifier(createAccessibilityIdentifier ?? "")
            }
        }
        .frame(minHeight: LayoutMetrics.sidebarSectionHeaderMinHeight)
        .padding(.trailing, action == nil ? 0 : Spacing.sm)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    private let disclosureWidth: CGFloat = 10

    private var headerLabel: some View {
        HStack(spacing: Spacing.xsPlus) {
            if let isExpanded {
                Image(systemName: "chevron.right")
                    .font(Typography.sectionChevron)
                    .foregroundStyle(InkPalette.secondary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: disclosureWidth)
                    .animation(
                        Animations.resolved(Animations.sidebarTransition, reduceMotion: reduceMotion),
                        value: isExpanded
                    )
            }

            // Section descriptions help VoiceOver users distinguish albums
            // from tags, but showing them permanently turns compact sidebar
            // navigation into a second explanatory column. Keep that context
            // as an accessibility hint and preserve the native one-line
            // header rhythm for sighted navigation.
            Text(title)
                .font(Typography.sidebarSectionHeader)
                .foregroundStyle(InkPalette.secondary)
                .tracking(0.25)
                .textCase(nil)
                // Non-collapsible groups share the title axis without a dummy control.
                .padding(.leading, isExpanded == nil ? disclosureWidth + Spacing.xsPlus : 0)

            Spacer(minLength: Spacing.xsPlus)
        }
        .contentShape(Rectangle())
    }

    private var isCreateControlVisible: Bool {
        alwaysShowCreate || isHovered || isCreateFocused || isVoiceOverEnabled
    }
}
