//
//  MainWindowLifecycleHooks.swift
//  ImageGallery
//
//  Lifecycle and notification modifiers for the main window.
//

import SwiftUI

extension View {
    func appLifecycleHooks(
        sidebarSelection: SidebarSelection?,
        viewModeRaw: String,
        actions: MainWindowLifecycleActions
    ) -> some View {
        self
            .onAppear { actions.appear() }
            .onDisappear { actions.disappear() }
            .onChange(of: viewModeRaw) { _, _ in }
            .onChange(of: sidebarSelection) { _, new in actions.sidebarSelectionChange(new) }
    }

    @MainActor
    @discardableResult
    func notificationHandlers(
        model: ContentViewModel,
        filterState: FilterState,
        selection: SelectionState,
        onSelectionEscape: @escaping () -> Void
    ) -> some View {
        self
            .externalCommandHandler(model: model)
            .filterSelectionSync(
                filterState: filterState,
                selection: selection,
                onSelectionEscape: onSelectionEscape
            )
    }
}

private extension View {
    func externalCommandHandler(model: ContentViewModel) -> some View {
        self
            .onReceive(
                NotificationCenter.default.publisher(
                    for: ExternalCommandBridge.requestNotification
                )
            ) { notification in
                if let request = notification.object as? ExternalCommandRequest {
                    model.handleExternalCommand(request)
                }
            }
    }

    func filterSelectionSync(
        filterState: FilterState,
        selection: SelectionState,
        onSelectionEscape: @escaping () -> Void
    ) -> some View {
        self.onChange(of: filterState) { _, _ in
            if !selection.isEmpty {
                onSelectionEscape()
            }
        }
    }
}
