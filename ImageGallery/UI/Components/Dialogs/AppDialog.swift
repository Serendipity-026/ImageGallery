import SwiftUI

enum DialogMetrics {
    // A 500 pt window leaves 448 pt beneath the unified toolbar.
    static let maximumHeight: CGFloat = 420
    static let messageLimit: CGFloat = 180
    static let headingGap = Spacing.md
    static let bodyBottom = Spacing.lg
}

/// Shared layout for short, app-owned modal tasks and confirmations.
struct AppDialog<Content: View, Actions: View>: View {
    let title: String
    var message: String? = nil
    var width: CGFloat = 420
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: DialogMetrics.headingGap) {
                AppDialogHeader(title: title, message: message)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding([.horizontal, .top], Spacing.xl)
            .padding(.bottom, DialogMetrics.bodyBottom)
            DialogFooter { AppDialogActions { actions } }
        }
        .frame(width: width)
        .frame(maxHeight: DialogMetrics.maximumHeight)
        .background(Surface.contentCanvas)
    }
}

private struct AppDialogHeader: View {
    let title: String
    let message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(title)
                .font(Typography.panelHeading)
                .foregroundStyle(Surface.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("appDialogTitle")
            if let message {
                let text = Text(verbatim: message)
                    .font(Typography.body)
                    .foregroundStyle(Surface.textSecondary)
                    .lineSpacing(Spacing.xxs)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .vertical) {
                    text
                    ScrollView {
                        text.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .accessibilityIdentifier("dialogMessageScroll")
                }
                .frame(maxHeight: DialogMetrics.messageLimit, alignment: .topLeading)
            }
        }
    }
}

/// Center the group as a unit, or center each action when labels need separate rows.
struct AppDialogActions<Actions: View>: View {
    @ViewBuilder let actions: Actions

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                actions
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .center, spacing: Spacing.sm) {
                actions
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

/// A longer form uses the same heading and action hierarchy, with a
/// scrollable body and a footer that remains visible while editing.
struct AppFormDialog<Content: View, Actions: View>: View {
    let title: String
    var message: String? = nil
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        AppDialogScaffold(title: title, message: message, width: width, height: height) {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.bottom, DialogMetrics.bodyBottom)
            }
            .accessibilityIdentifier("dialogFormScroll")
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
        } footer: {
            AppDialogActions { actions }
        }
    }
}

private struct DialogFooter<Content: View>: View {
    @ViewBuilder let content: Content

    private var preferences = OverlayPreferences()

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(preferences.rendering.border)
                .frame(height: preferences.rendering.lineWidth)
                .accessibilityHidden(true)
            content
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
                .frame(maxWidth: .infinity)
                .background(Surface.chrome)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Common header and footer for longer tasks, including bodies that already
/// manage their own scrolling (such as the health-check results list).
struct AppDialogScaffold<Content: View, Footer: View>: View {
    let title: String
    var message: String? = nil
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            AppDialogHeader(title: title, message: message)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.xl)
                .padding(.bottom, DialogMetrics.headingGap)
            content
            DialogFooter { footer }
        }
        .frame(width: width, height: min(height, DialogMetrics.maximumHeight))
        .background(Surface.contentCanvas)
    }
}

struct AppConfirmationDialog: View {
    let title: String
    let message: String
    let actionTitle: String
    var actionIdentifier: String? = nil
    var isDestructive = false
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AppDialog(title: title, message: message) {
            EmptyView()
        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            if isDestructive {
                Button(actionTitle, role: .destructive, action: confirm)
                    .sheetDestructiveActionStyle()
                    .accessibilityIdentifier(actionIdentifier ?? "")
            } else {
                Button(actionTitle, action: confirm)
                    .sheetPrimaryActionStyle()
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier(actionIdentifier ?? "")
            }
        }
    }

    private func confirm() {
        onConfirm()
        dismiss()
    }
}

struct AppTextEntryDialog: View {
    let title: String
    var message: String? = nil
    let placeholder: String
    @Binding var text: String
    let actionTitle: String
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool

    var body: some View {
        AppDialog(title: title, message: message) {
            TextField(formPrompt: placeholder, text: $text)
                .formField(focus: $isFocused)
        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) { dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(actionTitle) {
                onConfirm()
                dismiss()
            }
            .sheetPrimaryActionStyle()
            .keyboardShortcut(.defaultAction)
        }
        .onAppear { isFocused = true }
    }
}

struct AppInformationDialog: View {
    let title: String
    let message: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AppDialog(title: title, message: message) {
            EmptyView()
        } actions: {
            Button(Copy.Feedback.ok) { dismiss() }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
        }
        .onExitCommand { dismiss() }
    }
}
