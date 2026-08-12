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
            onPrev: { model.grid.goPrev() },
            onNext: { model.grid.goNext() },
            onSelectAll: { model.grid.selection = model.grid.selection.settingAll(in: model.grid.visiblePhotos) },
            onZoomIn: { model.grid.zoomIn() },
            onZoomOut: { model.grid.zoomOut() },
            onResetZoom: { model.grid.resetThumbnailSize() },
            onExport: { model.grid.batchExport() },
            onReturn: { model.grid.enterImmersiveFromSelection() },
            onSpace: { model.grid.enterImmersiveFromSelection() },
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
