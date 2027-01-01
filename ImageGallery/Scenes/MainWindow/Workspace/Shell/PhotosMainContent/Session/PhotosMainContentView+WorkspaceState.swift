//
//  PhotosMainContentView+WorkspaceState.swift
//  ImageGallery
//
//  Dismissal and focus restoration for the centered workspace panel.
//

import AppKit
import SwiftUI

extension PhotosMainContentView {
    func dismissWorkspacePanel() {
        model.grid.showingNewFolderAlert = false
        model.grid.showingNewTagAlert = false
        model.grid.newFolderName = ""
        model.grid.newTagName = ""
        isSearchFocused = false
        showingSearch = false
    }

    func restoreBrowsingFocusAfterCreation() {
        isCreationFocused = false
        Task { @MainActor in
            await Task.yield()
            guard !isViewerPresented, !showingSearch, !model.grid.showingNewFolderAlert,
                  !model.grid.showingNewTagAlert, !model.grid.selection.isEmpty,
                  let window = NSApp.keyWindow, window.identifier == MainWindowScenePolicy.windowIdentifier,
                  window.attachedSheet == nil, NSApp.modalWindow == nil else { return }
            if let grid = model.grid.nativeGridLayoutState.gridView as? NativePhotoCollectionView,
               grid.window === window {
                window.makeFirstResponder(grid)
            } else {
                model.grid.keyboardFocusedPhotoID = model.grid.selection.activationTarget(in: model.grid.visiblePhotos)?.id
            }
        }
    }
}
