//
//  MainWindowBatchDialogs.swift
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
            .renameFolderAlert(configuration)
            .newTagAlert(configuration)
            .renameTagAlert(configuration)
            .renameSmartFolderAlert(configuration)
            .permanentDeleteAlert(configuration)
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
                    .accessibilityIdentifier("confirmRecycleDelete")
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

    func newTagAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(Copy.newTag, isPresented: configuration.showingNewTag) {
                TextField(Copy.tagNamePlaceholder, text: configuration.newTagName)
                Button(Copy.cancel, role: .cancel) { configuration.newTagName.wrappedValue = "" }
                Button(Copy.create) {
                    configuration.confirmNewTag()
                    configuration.newTagName.wrappedValue = ""
                }
            }
    }

    func renameFolderAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(Copy.renameAlbum, isPresented: configuration.showingRenameFolder) {
                TextField(Copy.folderNamePlaceholder, text: configuration.renameFolderName)
                Button(Copy.cancel, role: .cancel) {
                    configuration.renameFolderName.wrappedValue = ""
                }
                Button(Copy.rename) {
                    configuration.confirmRenameFolder()
                    configuration.renameFolderName.wrappedValue = ""
                }
            }
    }

    func renameTagAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(Copy.renameTag, isPresented: configuration.showingRenameTag) {
                TextField(Copy.tagNamePlaceholder, text: configuration.renameTagName)
                Button(Copy.cancel, role: .cancel) {
                    configuration.renameTagName.wrappedValue = ""
                }
                Button(Copy.rename) {
                    configuration.confirmRenameTag()
                    configuration.renameTagName.wrappedValue = ""
                }
            }
    }

    func emptyTrashAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(
                Copy.emptyRecycleBinConfirmTitle,
                isPresented: configuration.showingEmptyTrash
            ) {
                Button(Copy.empty, role: .destructive, action: configuration.confirmEmptyTrash)
                    .accessibilityIdentifier("confirmEmptyTrash")
                Button(Copy.cancel, role: .cancel) {}
            } message: {
                Text(Copy.emptyRecycleBinConfirm)
            }
    }

    func renameSmartFolderAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(Copy.renameSmartFolder, isPresented: configuration.showingRenameSmartFolder) {
                TextField(Copy.smartFolderNamePlaceholder, text: configuration.renameSmartFolderName)
                Button(Copy.cancel, role: .cancel) {
                    configuration.renameSmartFolderName.wrappedValue = ""
                }
                Button(Copy.rename) {
                    configuration.confirmRenameSmartFolder()
                    configuration.renameSmartFolderName.wrappedValue = ""
                }
            }
    }

    func permanentDeleteAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(
                Copy.permanentlyDeleteSelected,
                isPresented: configuration.showingPermanentDelete
            ) {
                Button(Copy.delete, role: .destructive, action: configuration.confirmPermanentDelete)
                    .accessibilityIdentifier("confirmPermanentDelete")
                Button(Copy.cancel, role: .cancel) {}
            } message: {
                Text(Copy.permanentlyDeleteWarning)
            }
    }

    func duplicateImportAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .alert(
                configuration.duplicateDialogTitle,
                isPresented: configuration.showingDuplicateCheck
            ) {
                Button(Copy.skipAll, action: configuration.confirmSkipDuplicates)
                // Importing duplicates can add files, but it does not delete
                // or overwrite existing data. Keep the native confirmation
                // action neutral instead of presenting it with destructive
                // red emphasis.
                Button(Copy.importAll, action: configuration.confirmImportAllDuplicates)
                Button(Copy.cancel, role: .cancel, action: configuration.cancelDuplicateImport)
            } message: {
                Text(Copy.importDuplicateMessage)
            }
    }
}
