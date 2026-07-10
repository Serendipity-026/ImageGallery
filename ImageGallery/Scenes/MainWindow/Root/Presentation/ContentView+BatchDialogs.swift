//
//  ContentView+BatchDialogs.swift
//  ImageGallery
//
//  Main-window alerts for destructive actions, folder creation, and duplicate
//  import handling.
//

import SwiftUI

extension View {
    func batchActionDialogs(
        configuration: MainWindowDialogConfiguration
    ) -> some View {
        self
            .batchDeleteAlert(configuration)
            .newFolderAlert(configuration)
            .emptyTrashAlert(configuration)
            .duplicateImportAlert(configuration)
    }
}

private extension View {
    func batchDeleteAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(
                configuration.batchDeleteTitle,
                isPresented: configuration.showingBatchDelete
            ) {
                Button(Copy.delete, role: .destructive, action: configuration.confirmBatchDelete)
                Button(Copy.cancel, role: .cancel) {}
            } message: {
                Text(Copy.deletePhotosConfirm(retentionDays: configuration.retentionDays))
            }
    }

    func newFolderAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(Copy.newFolder, isPresented: configuration.showingNewFolder) {
                TextField(Copy.folderNamePlaceholder, text: configuration.newFolderName)
                Button(Copy.cancel, role: .cancel) { configuration.newFolderName.wrappedValue = "" }
                Button(Copy.create) {
                    configuration.confirmNewFolder()
                    configuration.newFolderName.wrappedValue = ""
                }
            } message: {
                Text(Copy.newFolderPrompt)
            }
    }

    func emptyTrashAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(
                Copy.emptyRecycleBinConfirmTitle,
                isPresented: configuration.showingEmptyTrash
            ) {
                Button(Copy.empty, role: .destructive, action: configuration.confirmEmptyTrash)
                Button(Copy.cancel, role: .cancel) {}
            } message: {
                Text(Copy.emptyRecycleBinConfirm)
            }
    }

    func duplicateImportAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(
                configuration.duplicateDialogTitle,
                isPresented: configuration.showingDuplicateCheck
            ) {
                Button(Copy.skipAll, action: configuration.confirmSkipDuplicates)
                Button(Copy.importAll, role: .destructive, action: configuration.confirmImportAllDuplicates)
                Button(Copy.cancel, role: .cancel, action: configuration.cancelDuplicateImport)
            } message: {
                Text(Copy.importDuplicateMessage)
            }
    }
}
