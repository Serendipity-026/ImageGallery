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
            .tint(.accentColor)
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

    /// Uses the system's single emphasized action treatment for a settings row.
    func settingsPrimaryActionStyle() -> some View {
        modifier(SettingsPrimaryActionModifier())
    }

    /// Renders secondary settings actions as readable text controls with a stable hit target.
    func settingsSecondaryActionStyle() -> some View {
        modifier(SettingsSecondaryActionModifier())
    }
}

/// Native macOS settings pane.
///
/// `.grouped` is the layout macOS 13+ Settings uses: section headers sit on the
/// content axis, each section is a rounded card, and every row keeps the label
/// on the leading edge with its control in the trailing column. It also gives
/// AppKit ownership of row metrics, separators, and card insets, which keeps the
/// page stable at any window width.
///
/// `.columns` was tried first and rejected: its label column width is derived
/// from the widest label in the form, so one long description widened the whole
/// column, pushed the control column toward the middle of the window, and left
/// the right half empty — and long labels broke the right-aligned label axis.
struct SettingsPane<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        Form {
            content()
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("settingsContentScroll")
    }
}

/// A two-column setting row: title (and optional description) on the left,
/// control on the right. `LabeledContent` inside a Form keeps every row on the
/// same system-computed label axis instead of hand-tuned pt widths.
struct SettingsRow<Trailing: View>: View {
    let title: String
    let description: String?
    @ViewBuilder let trailing: () -> Trailing

    init(
        title: String,
        description: String? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.description = description
        self.trailing = trailing
    }

    var body: some View {
        LabeledContent {
            HStack(spacing: Spacing.sm) {
                trailing()
            }
            // Grouped forms right-align the control column by default, so a
            // lone button or switch sits on the trailing edge like System
            // Settings. Flexible children (sliders, path labels, progress
            // bars) expand through their own maxWidth frame; forcing the
            // HStack to leading alignment would drag those controls toward
            // the middle of the window instead.
        } label: {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .font(Typography.settingsRowTitle)
                if let description {
                    Text(description)
                        .font(Typography.settingsRowDescription)
                        .foregroundStyle(Surface.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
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
            .accessibilityIdentifier(accessibilityIdentifier)
    }
}
