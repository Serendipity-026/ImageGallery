//
//  ContentView+GridCacheSync.swift
//  ImageGallery
//
//  SwiftData query snapshots are copied into the grid model outside body
//  evaluation, then the grid refresh is debounced through one shared pipeline.
//

import Foundation
import SwiftUI

@MainActor
private final class GridDebounceStorage {
    static let shared = GridDebounceStorage()
    var task: Task<Void, Never>?
    private init() {}
}

extension View {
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
