//
//  SettingsView+Body.swift
//  ImageGallery
//
//  Settings tab composition and reset confirmation.

import Foundation
import SwiftUI

extension SettingsView {
    var bodyContent: some View {
        TabView(selection: selectedCategory) {
            GeneralSettingsView(
                settings: settings,
                onRequestResetAll: { pendingResetScope = .all }
            )
            .tabItem { Label(SettingsCategory.general.title, systemImage: SettingsCategory.general.icon) }
            .tag(SettingsCategory.general)

            LibrarySettingsView(
                settings: settings,
                modelContainer: modelContainer,
                maintenance: libraryMaintenance,
                onRequestResetLibrary: { pendingResetScope = .library }
            )
                .tabItem { Label(SettingsCategory.library.title, systemImage: SettingsCategory.library.icon) }
                .tag(SettingsCategory.library)

            ThumbnailSettingsView(
                settings: settings,
                onRequestResetViewing: { pendingResetScope = .viewing }
            )
                .tabItem { Label(SettingsCategory.viewing.title, systemImage: SettingsCategory.viewing.icon) }
                .tag(SettingsCategory.viewing)

        }
        // The scene declares the default 740x480 size; the content only sets a
        // floor so the window can grow with the display instead of being pinned
        // to a rigid frame. Tab switches never change these minimums, so the
        // window frame stays stable across category changes.
        .frame(
            minWidth: SettingsLayoutMetrics.minimumContentWidth,
            minHeight: SettingsLayoutMetrics.minimumContentHeight
        )
        .tabViewStyle(.automatic)
        .navigationTitle(Copy.settingsTitle)
        .overlay(alignment: .bottom) {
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
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        // Match the rest of the application: completion feedback should be
        // quiet, and must not move when the system asks for reduced motion.
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: completedResetScope
        )
        .task(id: completedResetScope) {
            guard completedResetScope != nil else { return }
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            completedResetScope = nil
        }
        .alert(
            pendingResetScope?.confirmationTitle ?? Copy.settingsResetConfirmTitle,
            isPresented: showingResetConfirm
        ) {
            if let pendingResetScope {
                // Restoring preferences is reversible and never removes
                // photos, library data, backups, or recycle-bin contents.
                // Keep the native confirmation neutral rather than assigning
                // the red destructive role reserved for data loss.
                Button(pendingResetScope.actionTitle) {
                    applyReset(pendingResetScope)
                }
            }
            Button(Copy.cancel, role: .cancel) {}
        } message: {
            Text(pendingResetScope?.confirmationMessage ?? Copy.settingsResetConfirmMessage)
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
        case .all: Copy.settingsResetConfirmTitle
        case .viewing: Copy.settingsResetViewingConfirmTitle
        case .library: Copy.settingsResetLibraryConfirmTitle
        }
    }

    var confirmationMessage: String {
        switch self {
        case .all: Copy.settingsResetConfirmMessage
        case .viewing: Copy.settingsResetViewingConfirmMessage
        case .library: Copy.settingsResetLibraryConfirmMessage
        }
    }

    var actionTitle: String {
        switch self {
        case .all: Copy.settingsResetConfirmAction
        case .viewing: Copy.settingsResetViewingAction
        case .library: Copy.settingsResetLibraryAction
        }
    }

    var completionMessage: String {
        switch self {
        case .all: Copy.settingsResetAllComplete
        case .viewing: Copy.settingsResetViewingComplete
        case .library: Copy.settingsResetLibraryComplete
        }
    }
}

nonisolated enum SettingsLayoutMetrics {
    /// A focused utility-window width that keeps the shared form axis stable
    /// across all three categories.
    static let contentWidth: CGFloat = 740
    /// Fixed across categories so switching tabs never resizes or bounces the
    /// settings window. Short forms no longer carry a large empty lower area;
    /// longer forms scroll inside their content pane instead of being clipped.
    static let contentHeight: CGFloat = 480
    static let minimumContentWidth: CGFloat = 680
    static let minimumContentHeight: CGFloat = 440
    static let formWidth: CGFloat = 684
    static let paneHorizontalPadding: CGFloat = 28
    static let paneTopPadding: CGFloat = 16
    static let paneBottomPadding: CGFloat = 20
    static let groupHorizontalPadding: CGFloat = 14
    static let rowVerticalPadding: CGFloat = 8
    static let groupTitleLeadingPadding: CGFloat = 12
    static let textColumnWidth: CGFloat = 292
    static let controlColumnWidth: CGFloat = 304
    /// The visual width occupied by a standard preference row, including its
    /// horizontal insets. Inline previews use the same footprint so every
    /// settings category shares one stable content edge.
    static let settingsRowWidth: CGFloat = textColumnWidth
        + labelToControlSpacing
        + controlColumnWidth
        + groupHorizontalPadding * 2
    static let descriptionMaxWidth: CGFloat = 292
    static let mainRowMinHeight: CGFloat = 28
    static let groupSpacing: CGFloat = 20
    static let groupTitleSpacing: CGFloat = 10
    static let rowSpacing: CGFloat = 5
    static let labelToControlSpacing: CGFloat = 20
    static let segmentedControlWidth: CGFloat = 276
    static let sliderWidth: CGFloat = 220
    /// Keeps the live thumbnail swatch at the same visual density as a setting
    /// row rather than elevating it to a standalone card.
    static let thumbnailPreviewHeight: CGFloat = 48
    static let resetFeedbackBottomPadding: CGFloat = 14
}
