import SwiftUI

/// Window-local navigation; the binding remains the settings selection source.
struct SettingsSidebar: View {
    @Binding var selection: SettingsCategory

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxs) {
                ForEach(SettingsCategory.allCases) { category in
                    SettingsNavigationItem(category: category, isSelected: selection == category) {
                        selection = category
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 16)
        }
        .frame(width: SettingsLayoutMetrics.sidebarWidth)
        .background(Color(nsColor: .windowBackgroundColor))
        .accessibilityLabel(Copy.settingsTitle)
    }
}

private struct SettingsNavigationItem: View {
    let category: SettingsCategory
    let isSelected: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: category.icon)
                    .frame(width: 18)
                    .foregroundStyle(.secondary)
                Text(category.title)
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
            .font(Typography.body)
            .padding(.horizontal, 10)
            .frame(height: SettingsLayoutMetrics.navigationRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsNavigationButtonStyle(isSelected: isSelected, isHovered: hovered))
        .onHover { hovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("settingsNavigation-\(category.rawValue)")
    }
}

private struct SettingsNavigationButtonStyle: ButtonStyle {
    let isSelected: Bool
    let isHovered: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                if configuration.isPressed || isSelected || isHovered {
                    RoundedRectangle(cornerRadius: SettingsLayoutMetrics.navigationRadius)
                        .fill(Color.primary.opacity(configuration.isPressed ? 0.16 : (isSelected ? 0.10 : 0.06)))
                }
            }
    }
}
