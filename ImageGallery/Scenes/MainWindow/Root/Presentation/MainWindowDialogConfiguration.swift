import SwiftUI

struct MainWindowDialogConfiguration {
    let showingBatchDelete: Binding<Bool>
    let batchDeleteTitle: String
    let retentionDays: Int
    let confirmBatchDelete: () -> Void

    let showingNewFolder: Binding<Bool>
    let newFolderName: Binding<String>
    let confirmNewFolder: () -> Void

    let showingEmptyTrash: Binding<Bool>
    let confirmEmptyTrash: () -> Void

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
            showingEmptyTrash: bindableGrid.showingEmptyTrashConfirm,
            confirmEmptyTrash: bodyActions.onEmptyTrash,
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
