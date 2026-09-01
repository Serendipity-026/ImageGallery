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
            .foregroundStyle(.primary)
    }
}

private struct SettingsPrimaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.primary)
    }
}

private struct SettingsSecondaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            // Borderless text actions fade into the form in dark appearance,
            // which makes navigation and recovery actions look unavailable.
            // Keep them visually quieter than primary actions while retaining
            // the native affordance of a clickable control.
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.secondary)
    }
}

extension View {
    /// Uses native bordered emphasis while keeping action text aligned with the settings palette.
    func settingsPrimaryActionStyle() -> some View {
        modifier(SettingsPrimaryActionModifier())
    }

    /// Keeps secondary settings actions quiet while preserving a native, visible affordance.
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
            .frame(width: SettingsLayoutMetrics.formWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, SettingsLayoutMetrics.paneHorizontalPadding)
            .padding(.top, SettingsLayoutMetrics.paneTopPadding)
            .padding(.bottom, SettingsLayoutMetrics.paneBottomPadding)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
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
            }

            VStack(alignment: .leading, spacing: SettingsLayoutMetrics.rowSpacing) {
                content()
            }
            // Settings is a native form, not a card dashboard. Keep section
            // boundaries to one quiet system separator so it matches the
            // sidebar and inspector instead of introducing a third surface.
            .overlay(alignment: .top) {
                Divider()
            }
            .overlay(alignment: .bottom) {
                Divider()
            }
        }
    }
}

struct SettingsRow<Trailing: View>: View {
    let title: String
    let description: String?
    let showsDivider: Bool
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        description: String? = nil,
        showsDivider: Bool = true,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.description = description
        self.showsDivider = showsDivider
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
            .frame(width: SettingsLayoutMetrics.textColumnWidth, alignment: .leading)
            .layoutPriority(1)

            HStack(spacing: 8) {
                trailing()
            }
            .frame(width: SettingsLayoutMetrics.controlColumnWidth, alignment: .trailing)
        }
        .frame(minHeight: SettingsLayoutMetrics.mainRowMinHeight)
        .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
        .padding(.vertical, SettingsLayoutMetrics.rowVerticalPadding)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Divider()
                    .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Full-width operation row for actions that are not preference values.
struct SettingsActionRow<Content: View>: View {
    let title: String
    let description: String?
    let showsDivider: Bool
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        description: String? = nil,
        showsDivider: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.description = description
        self.showsDivider = showsDivider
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
            .frame(width: SettingsLayoutMetrics.textColumnWidth, alignment: .leading)
            .layoutPriority(1)

            HStack(spacing: 8) {
                content()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(.primary)
            .frame(width: SettingsLayoutMetrics.controlColumnWidth, alignment: .trailing)
        }
        .frame(minHeight: SettingsLayoutMetrics.mainRowMinHeight)
        .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
        .padding(.vertical, SettingsLayoutMetrics.rowVerticalPadding)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Divider()
                    .padding(.horizontal, SettingsLayoutMetrics.groupHorizontalPadding)
            }
        }
        .accessibilityElement(children: .contain)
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
            Divider()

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
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
        .padding(.top, 2)
        .accessibilityElement(children: .contain)
    }
}
