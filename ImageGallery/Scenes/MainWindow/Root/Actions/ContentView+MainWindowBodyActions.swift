//
//  ContentView+MainWindowBodyActions.swift
//  ImageGallery
//
//  Builds window-scoped action closures from ContentView-owned models.
//

import SwiftUI

extension ContentView {
    @MainActor
    func makeMainWindowBodyActions() -> MainWindowBodyActions {
        MainWindowBodyActions(
            onImport: { model.importVM.startImport() },
            onNewFolder: { model.grid.newFolderName = ""; model.grid.showingNewFolderAlert = true },
            onCreateFolder: { model.createFolderFromAlert() },
            onNewTag: { model.grid.newTagName = ""; model.grid.showingNewTagAlert = true },
            onCreateTag: { model.createTagFromAlert() },
            onConfirmSkipDuplicates: { model.importVM.confirmSkipDuplicates() },
            onConfirmImportAllDuplicates: { model.importVM.confirmImportAllDuplicates() },
            onCancelDuplicateImport: { model.importVM.cancelDuplicateImport() },
            onResetFilters: { model.grid.resetFilters() },
            onCopy: { model.grid.copyToPasteboard() },
            onToggleSortDirection: { model.toggleSortDirection() },
            // NavigationSplitView owns the native sidebar transition. Animating
            // this binding again makes the detail width step through many
            // intermediate values, which restarts grid layout work.
            onToggleSidebar: {
                PerformanceSignposts.sidebarToggleRequested()
                showSidebar.toggle()
                model.settings.showSidebar = showSidebar
            },
            onSetRating: { model.grid.batchSetRating($0) },
            onDelete: { model.grid.handleDelete() },
            onSelectAll: { model.grid.selection = model.grid.selection.settingAll(in: model.grid.visiblePhotos) },
            onZoomIn: { model.grid.zoomIn() },
            onZoomOut: { model.grid.zoomOut() },
            onResetZoom: { model.grid.resetThumbnailSize() },
            onExport: { model.grid.batchExport() },
            onReturn: { model.grid.enterImmersiveFromSelection() },
            // Space is Quick Look on every browsing surface (Finder/Photos
            // layering). The window-level SwiftUI surface receives the key
            // whenever focus is off the AppKit collection view — after a
            // toolbar click or an empty-area click — so it must resolve the
            // same ordered selection as the grid instead of opening viewer.
            onSpace: {
                let photos = model.grid.visiblePhotos
                let fileURLsByID = Dictionary(
                    photos.map { ($0.id, $0.fileURL) },
                    uniquingKeysWith: { first, _ in first }
                )
                let selection = model.grid.selection
                let preview = QuickLookSelectionResolver.resolve(
                    orderedIDs: photos.map(\.id),
                    fileURLsByID: fileURLsByID,
                    selectedIDs: selection.selectedIDs,
                    anchorID: selection.lastSelectedID
                        ?? selection.selectedPhotoID
                        ?? selection.selectedIDs.first
                )
                // Pass straight to toggle so Space also closes an already
                // visible panel when the selection emptied during preview.
                QuickLookController.shared.toggle(
                    fileURLs: preview.fileURLs,
                    at: preview.startIndex
                )
            },
            onBatchDelete: { model.grid.batchDelete() },
            onEmptyTrash: {
                Task { @MainActor in await model.grid.emptyTrash() }
            },
            onSelectionEscape: { model.grid.selection = .empty },
            onRestoreSelection: { model.restoreSelection(model.settings.sidebarSelection) },
            onSerializeSidebarSelection: { model.persistSelection($0) },
            onClearSelectionOnFilterChange: { model.grid.clearSelectionOnFilterChange() },
            onPurgeExpiredTrashOnStartup: { model.purgeExpiredTrashOnStartup() },
            onCheckStorage: { model.checkStorage() },
            onConsumePendingPhotoId: { model.consumePendingPhotoId() },
            onCheckLegacyMigrationFailed: { model.checkLegacyMigrationFailed() }
        )
    }
}
