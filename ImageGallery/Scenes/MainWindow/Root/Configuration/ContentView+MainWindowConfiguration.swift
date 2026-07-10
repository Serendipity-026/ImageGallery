//
//  ContentView+MainWindowConfiguration.swift
//  ImageGallery
//
//  Builders that connect ContentView state/model objects to main-window
//  configuration and action structs.
//

import SwiftUI

extension ContentView {
    @MainActor
    func makeMainWindowModifierConfiguration() -> MainWindowModifierConfiguration {
        MainWindowModifierConfiguration(
            model: model,
            bindableGrid: bindableGrid,
            settings: settings,
            modelContext: modelContext,
            allPhotos: allPhotos,
            folders: folders,
            allTags: allTags,
            smartFolders: smartFolders,
            selection: model.grid.selection,
            photoDetailCommands: $photoDetailCommands,
            sidebarSelection: model.sidebarSelection,
            filterState: model.filterState,
            visiblePhotos: model.grid.visiblePhotos,
            batchDeleteTitle: model.grid.batchDeleteTitle,
            duplicateDialogTitle: model.grid.duplicateDialogTitle,
            undoManager: model.undoManager,
            accentColor: model.accentColor,
            hasPurgedExpiredTrash: $hasPurgedExpiredTrash,
            onFocusSearch: {
                isSearchFocused = true
            },
            actions: makeMainWindowBodyActions()
        )
    }

    @MainActor
    func makeMainWindowBodyActions() -> MainWindowBodyActions {
        MainWindowBodyActions(
            onImport: { model.importVM.startImport() },
            onNewFolder: { model.grid.newFolderName = ""; model.grid.showingNewFolderAlert = true },
            onCreateFolder: { model.createFolderFromAlert() },
            onConfirmSkipDuplicates: { model.importVM.confirmSkipDuplicates() },
            onConfirmImportAllDuplicates: { model.importVM.confirmImportAllDuplicates() },
            onCancelDuplicateImport: { model.importVM.cancelDuplicateImport() },
            onResetFilters: { model.grid.resetFilters() },
            onCopy: { model.grid.copyToPasteboard() },
            onToggleSortDirection: { model.toggleSortDirection() },
            onToggleSidebar: { withAnimation(Animations.medium) { model.settings.showSidebar.toggle() } },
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
            onEmptyTrash: { model.grid.emptyTrash() },
            onSelectionEscape: { model.grid.selection = .empty },
            onRestoreSelection: { model.restoreSelection(model.settings.sidebarSelection) },
            onSerializeSidebarSelection: { model.serializeSelection($0) },
            onClearSelectionOnFilterChange: { model.grid.clearSelectionOnFilterChange() },
            onPurgeExpiredTrashOnStartup: { model.purgeExpiredTrashOnStartup() },
            onCheckStorage: { model.checkStorage() },
            onConsumePendingPhotoId: { model.consumePendingPhotoId() },
            onCheckLegacyMigrationFailed: { model.checkLegacyMigrationFailed() }
        )
    }
}
