//
//  SettingsView+Components+SettingRow.swift
//  ImageGallery
//
//  Native macOS setting row built on LabeledContent inside a Form.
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
            .controlSize(.regular)
    }
}

private struct SettingsSecondaryActionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            // Recovery, maintenance, and navigation are still actions, not
            // inline links. A standard system bordered button separates them
            // from explanatory copy while allowing the one primary action in
            // a row to remain visually distinct. Let AppKit supply the default
            // label color: tinting a bordered button .secondary grays out its
            // text, which reads disabled and breaks the native control look.
            .buttonStyle(.bordered)
            .controlSize(.regular)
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

    /// Menu pickers keep their native appearance with adaptive neutral text.
    func settingsMenuPickerStyle() -> some View {
        pickerStyle(.menu)
            .tint(.primary)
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

/// Shared flat, independently scrolling settings content.
struct SettingsPane<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsLayoutMetrics.sectionSpacing) {
                Text(title)
                    .font(Typography.formTitle.weight(.semibold))
                    .foregroundStyle(Surface.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(SettingsLayoutMetrics.contentInset)
        }
        .accessibilityIdentifier("settingsContentScroll")
    }
}

/// A flat section keeps its rows close together while the page separates groups.
struct SettingsSection<Content: View, Header: View, Footer: View>: View {
    private let content: Content
    private let header: Header
    private let footer: Footer

    /// One point above the 13pt row label, scaled with the body text style.
    /// The page title owns 22pt; this keeps the group label in the form
    /// hierarchy instead of letting it collapse into the row label.
    @ScaledMetric(relativeTo: .body) private var headerSize: CGFloat = 14

    init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header,
        @ViewBuilder footer: () -> Footer
    ) {
        self.content = content()
        self.header = header()
        self.footer = footer()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayoutMetrics.rowSpacing) {
            // A settings section is a group label, not a second page title.
            // 14pt keeps the page title dominant while separating the group
            // label from the 13pt row label by more than weight alone.
            header
                .font(Typography.settingsSectionTitle(size: headerSize))
                .foregroundStyle(Surface.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension SettingsSection where Header == Text, Footer == EmptyView {
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.init(content: content, header: { Text(title) }, footer: { EmptyView() })
    }
}

/// A two-column setting row: title (and optional description) on the left,
/// control on the right.
struct SettingsRow<Trailing: View>: View {
    let title: String
    let description: String?
    /// Draws a hairline in the gap below this row. Multi-row groups enable it
    /// on every row except the last, so options read as one list rather than
    /// as separate floating labels.
    let showsDivider: Bool
    @ViewBuilder let trailing: () -> Trailing
    @ScaledMetric(relativeTo: .body) private var minimumLabelWidth: CGFloat = 150

    init(
        title: String,
        description: String? = nil,
        showsDivider: Bool = false,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.description = description
        self.showsDivider = showsDivider
        self.trailing = trailing
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: rowAlignment, spacing: Spacing.xl) {
                labelContent
                    .frame(minWidth: minimumLabelWidth, maxWidth: .infinity, alignment: .leading)
                trailing()
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                labelContent
                trailing()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                .foregroundStyle(Surface.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let description {
                Text(description)
                    .font(Typography.settingsRowDescription)
                    .foregroundStyle(Surface.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A one-line row keeps its control optically centered. A row with a
    /// description aligns the control to the title line; centering it on the
    /// whole text block leaves buttons floating between two lines.
    private var rowAlignment: VerticalAlignment {
        description == nil ? .center : .top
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
        // System Settings renders section footers as plain secondary text,
        // not as an info-glyph banner. Keeping it a bare Text makes the note
        // read as a footnote of the card it belongs to.
        Text(message)
            .font(Typography.settingsRowDescription)
            .foregroundStyle(Surface.textSecondary)
            .lineSpacing(2)
            .accessibilityIdentifier(accessibilityIdentifier)
    }
}
