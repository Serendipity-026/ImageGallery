import SwiftUI

/// Shared layout for short, app-owned modal tasks and confirmations.
struct AppDialog<Content: View, Actions: View>: View {
    let title: String
    var message: String? = nil
    var width: CGFloat = 420
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            AppDialogHeader(title: title, message: message)
            content
            AppDialogActions { actions }
        }
        .padding(Spacing.xl)
        .frame(width: width)
        .background(Surface.chrome)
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
                Text(message)
                    .foregroundStyle(Surface.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Keeps long localized actions readable when they no longer fit side by side.
private struct AppDialogActions<Actions: View>: View {
    @ViewBuilder let actions: Actions

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Spacer(minLength: 0)
                actions
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .trailing, spacing: Spacing.sm) {
                actions
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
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
        VStack(spacing: 0) {
            AppDialogHeader(title: title, message: message)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.xl)
                .padding(.bottom, Spacing.lg)
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.automatic)
            .scrollBounceBehavior(.basedOnSize)
            Divider()
            AppDialogActions { actions }
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
                .frame(maxWidth: .infinity)
                .background(Surface.chrome)
        }
        .frame(width: width, height: height)
        .background(Surface.contentCanvas)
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
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xl)
                .padding(.top, Spacing.xl)
                .padding(.bottom, Spacing.lg)
            content
            Divider()
            footer
                .padding(.horizontal, Spacing.xl)
                .padding(.vertical, Spacing.md)
                .frame(maxWidth: .infinity)
                .background(Surface.chrome)
        }
        .frame(width: width, height: height)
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
            Button(Copy.cancel, role: .cancel) { dismiss() }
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
            TextField(placeholder, text: $text)
                .textFieldStyle(.roundedBorder)
                .focused($isFocused)
        } actions: {
            Button(Copy.cancel, role: .cancel) { dismiss() }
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
            Button(Copy.ok) { dismiss() }
                .sheetPrimaryActionStyle()
                .keyboardShortcut(.defaultAction)
        }
        .onExitCommand { dismiss() }
    }
}
