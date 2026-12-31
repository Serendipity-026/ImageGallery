//
//  SettingsView+Body.swift
//  ImageGallery
//
//  Settings tab composition and reset confirmation.

import Foundation
import SwiftUI

extension SettingsView {
    var bodyContent: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: selectedCategory)
            Rectangle()
                .fill(Surface.WorkspaceLayer.boundary)
                .frame(width: 1)
                // The columns run edge-to-edge under a hidden titlebar; the
                // divider must span the full window too. Negative padding
                // extends it through the titlebar safe area without moving
                // either column.
                .padding(.top, -SettingsLayoutMetrics.dividerTopOverflow)
                .accessibilityHidden(true)
            ZStack {
                switch selectedCategory.wrappedValue {
                case .general:
                    GeneralSettingsView(settings: settings, onRequestResetAll: { pendingResetScope = .all })
                case .library:
                    LibrarySettingsView(settings: settings, modelContainer: modelContainer, maintenance: libraryMaintenance, onRequestResetLibrary: { pendingResetScope = .library })
                case .viewing:
                    ThumbnailSettingsView(settings: settings, onRequestResetViewing: { pendingResetScope = .viewing })
                case .intelligence:
                    AISettingsView()
                case .browser:
                    BrowserSettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .pageReveal(on: selectedCategory.wrappedValue.rawValue)
            // Paint the content canvas through the titlebar safe area. The
            // settings window hides its titlebar; without this the native
            // titlebar strip remains exposed above the right column and
            // changes tone when the pointer enters it.
            .background(Surface.contentCanvas.ignoresSafeArea(edges: .top))
        }
        // The settings window has no navigation bar: the two columns run to
        // the window edge and only the vertical divider separates them.
        .foregroundStyle(Surface.textPrimary)
        // The scene declares the default window size; the content only sets a
        // floor so the window can grow with the display instead of being pinned
        // to a rigid frame. Tab switches never change these minimums, so the
        // window frame stays stable across category changes.
        .frame(
            minWidth: SettingsLayoutMetrics.minimumContentWidth,
            // AppKit adds the hidden title bar above the proposed content.
            minHeight: SettingsLayoutMetrics.minimumContentHeight - SettingsLayoutMetrics.dividerTopOverflow
        )
        .overlay(alignment: .bottom) {
            ZStack {
                if let completedResetScope {
                    ToastView(
                        message: completedResetScope.completionMessage,
                        type: .success,
                        duration: 2.5,
                        onDismiss: { self.completedResetScope = nil },
                        undoAction: nil,
                        action: nil
                    )
                    .padding(.bottom, SettingsLayoutMetrics.resetFeedbackBottomPadding)
                    .accessibilityIdentifier("settingsResetCompletionFeedback")
                    .transition(MotionTransitions.bottomStatus)
                }
            }
            .animation(
                Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
                value: completedResetScope != nil
            )
        }
        .task(id: completedResetScope) {
            guard completedResetScope != nil else { return }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            completedResetScope = nil
        }
        .sheet(isPresented: showingResetConfirm) {
            if let scope = pendingResetScope {
                AppConfirmationDialog(
                    title: scope.confirmationTitle,
                    message: scope.confirmationMessage,
                    actionTitle: scope.actionTitle
                ) {
                    applyReset(scope)
                }
            }
        }
    }

    private var showingResetConfirm: Binding<Bool> {
        Binding(
            get: { pendingResetScope != nil },
            set: { if !$0 { pendingResetScope = nil } }
        )
    }

    private func applyReset(_ scope: SettingsResetScope) {
        switch scope {
        case .all:
            settings.reset()
        case .viewing:
            settings.resetViewingPreferences()
        case .library:
            settings.resetLibraryPreferences()
        }
        completedResetScope = scope
        pendingResetScope = nil
    }
}

enum SettingsResetScope: Hashable {
    case all
    case viewing
    case library

    var confirmationTitle: String {
        switch self {
        case .all: Copy.Feedback.settingsResetConfirmTitle
        case .viewing: Copy.Feedback.settingsResetViewingConfirmTitle
        case .library: Copy.Feedback.settingsResetLibraryConfirmTitle
        }
    }

    var confirmationMessage: String {
        switch self {
        case .all: Copy.Feedback.settingsResetConfirmMessage
        case .viewing: Copy.Feedback.settingsResetViewingConfirmMessage
        case .library: Copy.Feedback.settingsResetLibraryConfirmMessage
        }
    }

    var actionTitle: String {
        switch self {
        case .all: Copy.Feedback.settingsResetConfirmAction
        case .viewing: Copy.Feedback.settingsResetViewingAction
        case .library: Copy.Feedback.settingsResetLibraryAction
        }
    }

    var completionMessage: String {
        switch self {
        case .all: Copy.Feedback.settingsResetAllComplete
        case .viewing: Copy.Feedback.settingsResetViewingComplete
        case .library: Copy.Feedback.settingsResetLibraryComplete
        }
    }
}

nonisolated enum SettingsLayoutMetrics {
    /// A focused utility-window size. The window frame stays fixed across
    /// category switches; the content pane scrolls independently instead.
    static let contentWidth: CGFloat = 820
    static let contentHeight: CGFloat = 600
    static let minimumContentWidth: CGFloat = 720
    static let minimumContentHeight: CGFloat = 480
    static let sidebarWidth: CGFloat = 190
    /// Clears the floating traffic lights once the scene hides its title bar.
    /// The traffic-light cluster ends well above this inset, so the first
    /// navigation row starts directly under the window chrome instead of
    /// leaving a visible band of empty sidebar.
    static let sidebarTopInset: CGFloat = 16
    /// Height of the hidden-titlebar safe area above the settings columns.
    static let dividerTopOverflow: CGFloat = 32
    static let navigationRowHeight = LayoutMetrics.navigationHeight
    static let navigationRadius: CGFloat = 8
    static let contentInset: CGFloat = 26
    static let titleBottomInset = Spacing.lg
    static let headingSpacing = Spacing.sm
    static let sectionSpacing = Spacing.xl
    static let recoverySpacing = 2 * Spacing.lg
    static let valueWidth: CGFloat = 206
    static let columnGap: CGFloat = 22
    static let controlHeight = LayoutMetrics.controlHeight
    static let descriptionWidth: CGFloat = 336
    static let rowSpacing = Spacing.md
    static let rowMinimumHeight: CGFloat = 40
    /// Inset for the transient reset-confirmation toast, kept above the Form.
    static let resetFeedbackBottomPadding: CGFloat = 14
}
