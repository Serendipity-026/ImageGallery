import SwiftUI

struct PhotosSidebarSectionHeader: View {
    @State private var isHovered = false
    @FocusState private var isCreateFocused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled

    private let title: String
    private let roleHint: String?
    private let help: String?
    private let createAccessibilityIdentifier: String?
    private let action: (() -> Void)?

    init(
        _ title: String,
        roleHint: String? = nil,
        help: String? = nil,
        createAccessibilityIdentifier: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.roleHint = roleHint
        self.help = help
        self.createAccessibilityIdentifier = createAccessibilityIdentifier
        self.action = action
    }

    var body: some View {
        HStack(spacing: Spacing.xsPlus) {
            // Section descriptions help VoiceOver users distinguish albums
            // from tags, but showing them permanently turns compact sidebar
            // navigation into a second explanatory column. Keep that context
            // as an accessibility hint and preserve the native one-line
            // header rhythm for sighted navigation.
            Text(title)
                .font(Typography.sidebarSectionHeader)
                .foregroundStyle(.secondary)
                .textCase(nil)
                .accessibilityHint(roleHint ?? "")
            .contentShape(Rectangle())

            Spacer(minLength: Spacing.xsPlus)

            if let action {
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(Typography.sectionChevron)
                        .foregroundStyle(.primary)
                        .frame(
                            width: LayoutMetrics.sidebarCreateButton,
                            height: LayoutMetrics.sidebarCreateButton
                        )
                        .background {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(.primary.opacity(isHovered ? 0.10 : 0))
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .focusable()
                .focused($isCreateFocused)
                // The add affordance stays quiet for pointer browsing, but
                // must be visible and reachable when VoiceOver is active.
                // Disabling hit testing while hidden also prevents an
                // invisible click target from competing with the section
                // disclosure control.
                .opacity(isCreateControlVisible ? 1 : 0)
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

    private var isCreateControlVisible: Bool {
        isHovered || isCreateFocused || isVoiceOverEnabled
    }
}
