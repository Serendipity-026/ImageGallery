import AppKit
import Combine
import SwiftUI

/// Tracks whether the last interaction was a key press or a pointer click, so
/// the custom sidebar focus indicator only appears for keyboard navigation.
private final class SettingsFocusModality: ObservableObject {
    static let shared = SettingsFocusModality()

    @Published private(set) var isKeyboard = false

    private var monitors: [Any] = []

    private init() {
        if let key = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            self?.isKeyboard = true
            return event
        }) {
            monitors.append(key)
        }
        let pointerEvents: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        if let mouse = NSEvent.addLocalMonitorForEvents(matching: pointerEvents, handler: { [weak self] event in
            self?.isKeyboard = false
            return event
        }) {
            monitors.append(mouse)
        }
    }
}

/// Window-local navigation; the binding remains the settings selection source.
struct SettingsSidebar: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Binding var selection: SettingsCategory
    @FocusState private var isSidebarFocused: Bool
    @Environment(\.controlActiveState) private var controlActiveState
    @ObservedObject private var focusModality = SettingsFocusModality.shared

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
                    .overlay(alignment: .leading) {
                        if isSidebarFocused,
                           focusModality.isKeyboard,
                           controlActiveState != .inactive,
                           selection == category {
                            Capsule()
                                // Primary ink stays distinct from both the
                                // lighter selection pill and the chrome in
                                // each appearance; the link ink collapses into
                                // the dark-mode pill.
                                .fill(InkPalette.primary)
                                .frame(width: 2)
                                .padding(.vertical, Spacing.xsPlus)
                                .offset(x: -Spacing.xs)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .accessibilityIdentifier("settingsNavigation-\(category.rawValue)")
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, SettingsLayoutMetrics.sidebarTopInset)
            .padding(.bottom, Spacing.lg)
        }
        .frame(width: SettingsLayoutMetrics.sidebarWidth)
        .background(contrast == .increased ? Surface.chrome : Surface.settingsSidebar)
        .modifier(SidebarKeyboardNavigation(
            selection: optionalSelection,
            order: SettingsCategory.allCases,
            focus: $isSidebarFocused
        ))
        .accessibilityLabel(Copy.settingsTitle)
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
