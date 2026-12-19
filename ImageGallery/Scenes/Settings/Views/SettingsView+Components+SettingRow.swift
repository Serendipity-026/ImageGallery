//
//  SettingsView+Components+SettingRow.swift
//  ImageGallery
//
//  Shared layout and actions for the four settings panes.
//

import SwiftUI

extension View {
    func settingsSwitch(_ label: String) -> some View {
        toggleStyle(.switch)
            .labelsHidden()
            .tint(InkPalette.link)
            .fixedSize()
            .frame(minHeight: SettingsLayoutMetrics.controlHeight)
            .accessibilityLabel(label)
    }

    func settingsMenuPickerStyle() -> some View {
        pickerStyle(.menu)
            .tint(Surface.textPrimary)
            .frame(idealWidth: 130, minHeight: SettingsLayoutMetrics.controlHeight, alignment: .trailing)
    }
}

/// Shared flat, independently scrolling settings content.
struct SettingsPane<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 18

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(Typography.settingsSectionTitle(size: titleSize))
                .foregroundStyle(Surface.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("settingsPaneTitle")
                .padding(.horizontal, SettingsLayoutMetrics.contentInset)
                .padding(.bottom, SettingsLayoutMetrics.titleBottomInset)
            ScrollView {
                VStack(alignment: .leading, spacing: SettingsLayoutMetrics.sectionSpacing) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, SettingsLayoutMetrics.contentInset)
                .padding(.bottom, Spacing.xl)
            }
            .accessibilityIdentifier("settingsContentScroll")
        }
    }
}

/// A flat section keeps its rows close together while the page separates groups.
struct SettingsSection<Content: View, Header: View, Footer: View>: View {
    private let content: Content
    private let header: Header
    private let footer: Footer

    private let recovery: Bool
    @ScaledMetric(relativeTo: .body) private var headerSize: CGFloat = 13

    init(
        recovery: Bool = false,
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header,
        @ViewBuilder footer: () -> Footer
    ) {
        self.recovery = recovery
        self.content = content()
        self.header = header()
        self.footer = footer()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayoutMetrics.headingSpacing) {
            header
                .font(Typography.settingsSectionTitle(size: headerSize))
                .foregroundStyle(recovery ? Surface.textPrimary : InkPalette.link)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: SettingsLayoutMetrics.rowSpacing) {
                content
            }
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sectionDivider(
            visible: recovery,
            stackSpacing: SettingsLayoutMetrics.sectionSpacing,
            gap: SettingsLayoutMetrics.recoverySpacing
        )
    }
}

extension SettingsSection where Header == Text, Footer == EmptyView {
    init(_ title: String, recovery: Bool = false, @ViewBuilder content: () -> Content) {
        self.init(recovery: recovery, content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}

/// A two-column setting row: title (and optional description) on the left,
/// control on the right.
struct SettingsRow<Trailing: View>: View {
    let title: String
    let description: String?
    let location: (path: String?, identifier: String)?
    /// Draws a hairline in the gap below this row. Multi-row groups enable it
    /// on every row except the last, so options read as one list rather than
    /// as separate floating labels.
    let showsDivider: Bool
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        description: String? = nil,
        location: (path: String?, identifier: String)? = nil,
        showsDivider: Bool = false,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.description = description
        self.location = location
        self.showsDivider = showsDivider
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .top, spacing: SettingsLayoutMetrics.columnGap) {
            labelContent
                .frame(maxWidth: .infinity, alignment: .leading)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.xsPlus) { trailing() }
                VStack(alignment: .trailing, spacing: Spacing.xsPlus) { trailing() }
            }
            .frame(width: SettingsLayoutMetrics.valueWidth, alignment: .trailing)
            .frame(minHeight: SettingsLayoutMetrics.controlHeight)
        }
        .frame(maxWidth: .infinity, minHeight: SettingsLayoutMetrics.rowMinimumHeight, alignment: .leading)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Rectangle()
                    .fill(Surface.separator)
                    .frame(height: 1)
                    .offset(y: SettingsLayoutMetrics.rowSpacing / 2)
                    .accessibilityHidden(true)
            }
        }
    }

    private var labelContent: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(title)
                .font(Typography.settingsRowTitle)
                .frame(minHeight: SettingsLayoutMetrics.controlHeight, alignment: .leading)
                .foregroundStyle(Surface.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let description {
                Text(description)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .lineSpacing(Spacing.xxs)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let location {
                Group {
                    if let path = location.path, !path.isEmpty {
                        FilePathReadout(path: path, label: title, identifier: location.identifier)
                    } else {
                        Text(Copy.settingsImportLocationEmpty)
                    }
                }
                .font(Typography.settingsRowDescription)
                .foregroundStyle(Surface.textSecondary)
            }
        }
        .frame(maxWidth: SettingsLayoutMetrics.descriptionWidth, alignment: .leading)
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
                .settingsSwitch(Copy.settingsShowAdvancedSettingsTitle)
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
        // System Settings renders section footers as plain secondary text,
        // not as an info-glyph banner. Keeping it a bare Text makes the note
        // read as a footnote of the card it belongs to.
        Text(message)
            .font(Typography.settingsRowDescription)
            .foregroundStyle(Surface.textSecondary)
            .lineSpacing(Spacing.xxs)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: SettingsLayoutMetrics.descriptionWidth, alignment: .leading)
            .accessibilityIdentifier(accessibilityIdentifier)
    }
}
