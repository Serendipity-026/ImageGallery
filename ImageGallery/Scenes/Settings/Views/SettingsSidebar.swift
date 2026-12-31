import SwiftUI

/// Window-local navigation; the binding remains the settings selection source.
struct SettingsSidebar: View {
    @Environment(\.colorScheme) private var scheme
    @Binding var selection: SettingsCategory
    @FocusState private var isSidebarFocused: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: LayoutMetrics.sidebarRowSpacing) {
                ForEach(SettingsCategory.allCases) { category in
                    SidebarSelectableRow(
                        systemImage: category.icon,
                        title: category.title,
                        isSelected: selection == category,
                        minHeight: SettingsLayoutMetrics.navigationRowHeight,
                        iconWidth: 18,
                        horizontalInset: 10,
                        cornerRadius: SettingsLayoutMetrics.navigationRadius,
                        titleFont: selection == category ? Typography.body.weight(.semibold) : Typography.body,
                        selectionBackground: scheme == .light ? SidebarAccent.selection.opacity(0.21) : nil
                    ) {
                        selection = category
                        isSidebarFocused = true
                    }
                    .accessibilityIdentifier("settingsNavigation-\(category.rawValue)")
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, SettingsLayoutMetrics.sidebarTopInset)
            .padding(.bottom, Spacing.lg)
        }
        .frame(width: SettingsLayoutMetrics.sidebarWidth)
        .background(Surface.chrome)
        .modifier(SidebarKeyboardNavigation(
            selection: optionalSelection,
            order: SettingsCategory.allCases,
            focus: $isSidebarFocused
        ))
        .accessibilityLabel(Copy.Settings.settingsTitle)
    }

    private var optionalSelection: Binding<SettingsCategory?> {
        Binding(
            get: { selection },
            set: { newValue in
                if let newValue { selection = newValue }
            }
        )
    }
}
