//
//  SettingsView+Components+SettingRow.swift
//  ImageGallery
//
//  Native macOS labeled setting row.
//

import SwiftUI

struct SettingsActionLabel: View {
    let title: String

    var body: some View {
        Text(title)
    }
}

/// The visual emphasis of an action in a settings form. Call sites choose the
/// role explicitly so an operation row cannot accidentally promote every
/// button it contains to the same importance.
enum SettingsActionEmphasis {
    case primary
    case secondary
}

struct SettingsActionButton: View {
    let title: String
    let emphasis: SettingsActionEmphasis
    let action: () -> Void

    init(
        _ title: String,
        emphasis: SettingsActionEmphasis,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.emphasis = emphasis
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            SettingsActionLabel(title: title)
        }
        .settingsActionStyle(emphasis)
    }
}

private struct SettingsPrimaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.accentColor)
    }
}

private struct SettingsSecondaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            // Recovery, maintenance, and navigation are still actions, not
            // inline links. A standard system button separates them from
            // explanatory copy while allowing the one primary action in a
            // row to remain visually distinct.
            .buttonStyle(.bordered)
            .controlSize(.small)
            // The application tint is intentionally expressive for the
            // selected tab and a row's one primary action. Secondary
            // recovery and maintenance controls should remain neutral, so
            // they do not compete with those states or read like links.
            .tint(.secondary)
    }
}

extension View {
    /// Applies the declared action hierarchy consistently across Settings.
    @ViewBuilder
    func settingsActionStyle(_ emphasis: SettingsActionEmphasis) -> some View {
        switch emphasis {
        case .primary:
            settingsPrimaryActionStyle()
        case .secondary:
            settingsSecondaryActionStyle()
        }
    }

    /// Uses the system's single emphasized action treatment for a settings row.
    func settingsPrimaryActionStyle() -> some View {
        modifier(SettingsPrimaryActionModifier())
    }

    /// Renders secondary settings actions as readable text controls with a stable hit target.
    func settingsSecondaryActionStyle() -> some View {
        modifier(SettingsSecondaryActionModifier())
    }
}

struct SettingsPane<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: SettingsLayoutMetrics.groupSpacing) {
                content()
            }
            // Grow with a resized window but keep the two-column axis aligned
            // to a readable maximum instead of pinning a rigid 684pt frame.
            .frame(maxWidth: SettingsLayoutMetrics.formWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, SettingsLayoutMetrics.paneHorizontalPadding)
            .padding(.top, SettingsLayoutMetrics.paneTopPadding)
            .padding(.bottom, SettingsLayoutMetrics.paneBottomPadding)
        }
        // When a category is longer than the shared content area, make the
        // native content scroll affordance visible instead of clipping groups.
        .scrollIndicators(.automatic)
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityIdentifier("settingsContentScroll")
    }
}

struct SettingsGroup<Content: View>: View {
    let title: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayoutMetrics.groupTitleSpacing) {
            if let title {
                Text(title)
                    .font(Typography.settingsSectionTitle)
                    .foregroundStyle(Surface.textSecondary)
                    .padding(.leading, SettingsLayoutMetrics.groupTitleLeadingPadding)
                    // Mirror the semantics a native Form Section header gets
                    // for free, so VoiceOver can navigate settings by group.
                    .accessibilityAddTraits(.isHeader)
            }

            VStack(alignment: .leading, spacing: SettingsLayoutMetrics.rowSpacing) {
                content()
            }
            // Section titles and generous whitespace create the hierarchy.
            // Keeping the content on the native window surface avoids both
            // spreadsheet-like rules and a stack of heavy dark cards.
        }
    }
}

struct SettingsRow<Trailing: View>: View {
    let title: String
    let description: String?
    let textColumnWidth: CGFloat
    let controlColumnWidth: CGFloat
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        description: String? = nil,
        textColumnWidth: CGFloat = SettingsLayoutMetrics.textColumnWidth,
        controlColumnWidth: CGFloat = SettingsLayoutMetrics.controlColumnWidth,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.description = description
        self.textColumnWidth = textColumnWidth
        self.controlColumnWidth = controlColumnWidth
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .center, spacing: SettingsLayoutMetrics.labelToControlSpacing) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Typography.settingsRowTitle)
                    .foregroundStyle(Surface.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let description {
                    Text(description)
                        .font(Typography.settingsRowDescription)
                        .foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: SettingsLayoutMetrics.descriptionMaxWidth, alignment: .leading)
                }
            }
            .frame(
                minWidth: SettingsLayoutMetrics.minimumTextColumnWidth,
                maxWidth: textColumnWidth,
                alignment: .leading
            )
            .layoutPriority(1)

            HStack(spacing: 8) {
                trailing()
            }
            .frame(
                minWidth: SettingsLayoutMetrics.minimumControlColumnWidth,
                maxWidth: controlColumnWidth,
                alignment: .trailing
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: SettingsLayoutMetrics.mainRowMinHeight)
        .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
        .padding(.vertical, SettingsLayoutMetrics.rowVerticalPadding)
        .accessibilityElement(children: .contain)
    }
}

/// Full-width operation row for actions that are not preference values.
struct SettingsActionRow<Content: View>: View {
    let title: String
    let description: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        description: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.description = description
        self.content = content
    }

    var body: some View {
        HStack(alignment: .center, spacing: SettingsLayoutMetrics.labelToControlSpacing) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Typography.settingsRowTitle)
                    .foregroundStyle(Surface.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let description {
                    Text(description)
                        .font(Typography.settingsRowDescription)
                        .foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: SettingsLayoutMetrics.descriptionMaxWidth, alignment: .leading)
                }
            }
            .frame(
                minWidth: SettingsLayoutMetrics.minimumTextColumnWidth,
                maxWidth: SettingsLayoutMetrics.textColumnWidth,
                alignment: .leading
            )
            .layoutPriority(1)

            HStack(spacing: 8) {
                content()
            }
            .frame(
                minWidth: SettingsLayoutMetrics.minimumControlColumnWidth,
                maxWidth: SettingsLayoutMetrics.controlColumnWidth,
                alignment: .trailing
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: SettingsLayoutMetrics.mainRowMinHeight)
        .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
        .padding(.vertical, SettingsLayoutMetrics.rowVerticalPadding)
        .accessibilityElement(children: .contain)
    }
}

/// Shared, persistent opt-in for controls that are useful mainly during
/// troubleshooting or performance tuning. Keeping this row shared prevents
/// individual settings categories from drifting in wording or accessibility.
struct SettingsAdvancedVisibilityRow: View {
    @Binding var isEnabled: Bool

    var body: some View {
        SettingsRow(
            title: Copy.settingsShowAdvancedSettingsTitle,
            description: Copy.settingsShowAdvancedSettingsSubtitle
        ) {
            Toggle("", isOn: $isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
                .fixedSize()
                .accessibilityLabel(Copy.settingsShowAdvancedSettingsTitle)
                .accessibilityIdentifier("settingsShowAdvancedSettingsToggle")
        }
    }
}

/// Explains why a group of preferences is unavailable in the current context
/// and, in the same sentence, tells the user where to restore availability.
struct SettingsAvailabilityNotice: View {
    let message: String
    let accessibilityIdentifier: String

    init(
        _ message: String,
        accessibilityIdentifier: String = "settingsAvailabilityNotice"
    ) {
        self.message = message
        self.accessibilityIdentifier = accessibilityIdentifier
    }

    var body: some View {
        Label(message, systemImage: "info.circle")
            .font(Typography.settingsRowDescription)
            .foregroundStyle(Surface.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
            .accessibilityIdentifier(accessibilityIdentifier)
    }
}

struct SettingsFooterActionRow<Content: View>: View {
    let title: String?
    let description: String?
    @ViewBuilder let content: () -> Content

    init(
        title: String? = nil,
        description: String? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.description = description
        self.content = content
    }

    var body: some View {
        VStack(spacing: SettingsLayoutMetrics.groupTitleSpacing) {
            HStack(alignment: .center, spacing: SettingsLayoutMetrics.labelToControlSpacing) {
                if let title {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(Typography.settingsRowTitle)
                            .foregroundStyle(Surface.textPrimary)

                        if let description {
                            Text(description)
                                .font(Typography.settingsRowDescription)
                                .foregroundStyle(Surface.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: SettingsLayoutMetrics.textColumnWidth, alignment: .leading)
                }

                Spacer()
                content()
            }
        }
        .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
        .padding(.vertical, SettingsLayoutMetrics.rowVerticalPadding)
        .accessibilityElement(children: .contain)
    }
}
