//
//  MainWindowLifecycleHooks.swift
//  ImageGallery
//
//  Lifecycle and notification modifiers for the main window.
//

import SwiftUI
import os

extension View {
    func appLifecycleHooks(
        sidebarSelection: SidebarSelection?,
        viewModeRaw: String,
        actions: MainWindowLifecycleActions
    ) -> some View {
        self
            .onAppear { actions.appear() }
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
            .appleScriptNotificationHandlers(model: model)
            .saveFailureNotificationHandlers(model: model)
            .filterSelectionSync(
                filterState: filterState,
                selection: selection,
                onSelectionEscape: onSelectionEscape
            )
    }
}

private extension View {
    func appleScriptNotificationHandlers(model: ContentViewModel) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptImportRequested)) { notification in
                if let urls = notification.userInfo?["urls"] as? [URL], !urls.isEmpty {
                    model.importVM.runImportWithDuplicateCheck(urls: urls)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptSearchRequested)) { notification in
                if let query = notification.userInfo?["query"] as? String {
                    model.grid.searchText = query
                    Logger.app.info("AppleScript searchText \(query, privacy: .public)")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptCreateFolderRequested)) { notification in
                if let name = notification.userInfo?["name"] as? String {
                    let success = model.createFolderFromName(name)
                    if !success {
                        Logger.app.error("AppleScript createFolderFromName failed \(name, privacy: .public)")
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptAddTagRequested)) { notification in
                if let name = notification.userInfo?["name"] as? String {
                    let count = model.grid.batchAddTag(name)
                    Logger.app.info("AppleScript batchAddTag \(name, privacy: .public) -> \(count) photos")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptSetRatingRequested)) { notification in
                if let rating = notification.userInfo?["rating"] as? Int {
                    model.grid.batchSetRating(rating)
                }
            }
    }

    func saveFailureNotificationHandlers(model: ContentViewModel) -> some View {
        self
            .onReceive(NotificationCenter.default.publisher(for: .photoMetadataUpdateFailed)) { notification in
                guard let payload = notification.object as? PhotoMetadataUpdateError else { return }
                model.present(GalleryError.photoMetadataUpdateFailed(operation: payload.operation, underlying: payload.underlying))
            }
            .onReceive(NotificationCenter.default.publisher(for: .photoFolderMoveFailed)) { notification in
                guard let payload = notification.object as? PhotoFolderMoveError else { return }
                model.present(GalleryError.photoFolderMoveFailed(operation: payload.operation, folderName: payload.folderName, underlying: payload.underlying))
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
