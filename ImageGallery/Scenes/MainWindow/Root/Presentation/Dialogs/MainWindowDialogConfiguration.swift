import SwiftUI

struct MainWindowDialogConfiguration {
    let showingBatchDelete: Binding<Bool>
    let batchDeleteTitle: String
    let retentionDays: Int
    let confirmBatchDelete: () -> Void

    let showingNewFolder: Binding<Bool>
    let newFolderName: Binding<String>
    let confirmNewFolder: () -> Void
    let showingRenameFolder: Binding<Bool>
    let renameFolderName: Binding<String>
    let confirmRenameFolder: () -> Void

    let showingNewTag: Binding<Bool>
    let newTagName: Binding<String>
    let confirmNewTag: () -> Void
    let showingRenameTag: Binding<Bool>
    let renameTagName: Binding<String>
    let confirmRenameTag: () -> Void

    let showingRenameSmartFolder: Binding<Bool>
    let renameSmartFolderName: Binding<String>
    let confirmRenameSmartFolder: () -> Void

    let showingEmptyTrash: Binding<Bool>
    let confirmEmptyTrash: () -> Void
    let showingPermanentDelete: Binding<Bool>
    let permanentDeleteTitle: () -> String
    let confirmPermanentDelete: () -> Void

    let showingDuplicateCheck: Binding<Bool>
    let duplicateDialogTitle: String
    let confirmSkipDuplicates: () -> Void
    let confirmImportAllDuplicates: () -> Void
    let cancelDuplicateImport: () -> Void
}

extension MainWindowDialogConfiguration {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        make(
            model: configuration.core.model,
            bindableGrid: configuration.core.bindableGrid,
            batchDeleteTitle: configuration.presentation.batchDeleteTitle,
            duplicateDialogTitle: configuration.presentation.duplicateDialogTitle,
            bodyActions: configuration.actions
        )
    }

    @MainActor
    static func make(
        model: ContentViewModel,
        bindableGrid: Bindable<GridViewModel>,
        batchDeleteTitle: String,
        duplicateDialogTitle: String,
        bodyActions: MainWindowBodyActions
    ) -> Self {
        Self(
            showingBatchDelete: bindableGrid.showingBatchDeleteConfirm,
            batchDeleteTitle: batchDeleteTitle,
            retentionDays: model.settings.trashRetentionDays,
            confirmBatchDelete: bodyActions.onBatchDelete,
            showingNewFolder: bindableGrid.showingNewFolderAlert,
            newFolderName: bindableGrid.newFolderName,
            confirmNewFolder: bodyActions.onCreateFolder,
            showingRenameFolder: bindableGrid.showingRenameFolderAlert,
            renameFolderName: bindableGrid.renameFolderName,
            confirmRenameFolder: { model.sidebarEditor.confirmRenameFolder() },
            showingNewTag: bindableGrid.showingNewTagAlert,
            newTagName: bindableGrid.newTagName,
            confirmNewTag: bodyActions.onCreateTag,
            showingRenameTag: bindableGrid.showingRenameTagAlert,
            renameTagName: bindableGrid.renameTagName,
            confirmRenameTag: { model.sidebarEditor.confirmRenameTag() },
            showingRenameSmartFolder: bindableGrid.showingRenameSmartFolderAlert,
            renameSmartFolderName: bindableGrid.renameSmartFolderName,
            confirmRenameSmartFolder: { model.sidebarEditor.confirmRenameSmartFolder() },
            showingEmptyTrash: bindableGrid.showingEmptyTrashConfirm,
            confirmEmptyTrash: bodyActions.onEmptyTrash,
            showingPermanentDelete: bindableGrid.showingPermanentDeleteConfirm,
            permanentDeleteTitle: {
                Copy.Library.confirmPermanentDeletion(model.grid.selectedPhotosInVisible.count { $0.isInTrash })
            },
            confirmPermanentDelete: {
                Task { @MainActor in await model.grid.removalCoordinator.permanentDeleteSelected() }
            },
            showingDuplicateCheck: Binding(
                get: { model.importVM.importDuplicateCheck != nil },
                set: { if !$0 { model.importVM.importDuplicateCheck = nil } }
            ),
            duplicateDialogTitle: duplicateDialogTitle,
            confirmSkipDuplicates: bodyActions.onConfirmSkipDuplicates,
            confirmImportAllDuplicates: bodyActions.onConfirmImportAllDuplicates,
            cancelDuplicateImport: bodyActions.onCancelDuplicateImport
        )
    }
}
