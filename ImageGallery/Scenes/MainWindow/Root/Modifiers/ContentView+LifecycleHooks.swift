//
//  ContentView+LifecycleHooks.swift
//  ImageGallery
//
//  Lifecycle, notification, and model-cache synchronization modifiers for the
//  main window. Configuration objects keep the call site compact while this
//  file owns the event wiring.
//

import Foundation
import SwiftUI
import os

// File-level storage keeps debounce state out of protocol extensions while
// preserving one shared grid refresh pipeline for the main window.
@MainActor
private final class GridDebounceStorage {
    static var shared = GridDebounceStorage()
    var task: Task<Void, Never>?
    private init() {}
}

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

    @MainActor
    static func postGridChanged() {
        GridDebounceStorage.shared.task?.cancel()
        GridDebounceStorage.shared.task = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        }
    }

    @MainActor
    static func syncGridCache(
        model: ContentViewModel,
        allPhotos: [Photo]? = nil,
        folders: [Folder]? = nil,
        allTags: [Tag]? = nil,
        smartFolders: [SmartFolder]? = nil
    ) {
        if let allPhotos {
            model.grid.allPhotos = allPhotos
        }
        if let folders {
            model.grid.folders = folders
        }
        if let allTags {
            model.grid.allTags = allTags
        }
        if let smartFolders {
            model.grid.smartFoldersCache = smartFolders
        }
        Self.postGridChanged()
    }

    @discardableResult
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder]
    ) -> some View {
        self
            .onChange(of: allPhotos) { _, new in
                Self.syncGridCache(model: model, allPhotos: new)
            }
            .onChange(of: folders) { _, new in
                Self.syncGridCache(model: model, folders: new)
            }
            .onChange(of: allTags) { _, new in
                Self.syncGridCache(model: model, allTags: new)
            }
            .onChange(of: smartFolders) { _, new in
                Self.syncGridCache(model: model, smartFolders: new)
            }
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
                    Logger.app.info("V6.95.53: searchText \(query, privacy: .public)")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptCreateFolderRequested)) { notification in
                if let name = notification.userInfo?["name"] as? String {
                    let success = model.createFolderFromName(name)
                    if !success {
                        Logger.app.error("V6.95.53: createFolderFromName 失败 \(name, privacy: .public)")
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .appleScriptAddTagRequested)) { notification in
                if let name = notification.userInfo?["name"] as? String {
                    let count = model.grid.batchAddTag(name)
                    Logger.app.info("V6.95.53: batchAddTag \(name, privacy: .public) -> \(count) 张")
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
