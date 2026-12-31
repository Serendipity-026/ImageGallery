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
            .renameFolderAlert(configuration)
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
            .sheet(isPresented: configuration.showingBatchDelete) {
                AppConfirmationDialog(
                    title: configuration.batchDeleteTitle,
                    message: Copy.Feedback.deletePhotosConfirm(retentionDays: configuration.retentionDays),
                    actionTitle: Copy.Accessibility.toolbarMoveToRecycleBin,
                    actionIdentifier: "confirmRecycleDelete",
                    isDestructive: true,
                    onConfirm: configuration.confirmBatchDelete
                )
            }
    }

    func renameFolderAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .sheet(isPresented: configuration.showingRenameFolder, onDismiss: {
                configuration.renameFolderName.wrappedValue = ""
            }) {
                AppTextEntryDialog(title: Copy.Navigation.renameAlbum, placeholder: Copy.Navigation.folderNamePlaceholder,
                                   text: configuration.renameFolderName, actionTitle: Copy.Navigation.rename,
                                   onConfirm: configuration.confirmRenameFolder)
            }
    }

    func renameTagAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .sheet(isPresented: configuration.showingRenameTag, onDismiss: {
                configuration.renameTagName.wrappedValue = ""
            }) {
                AppTextEntryDialog(title: Copy.Navigation.renameTag, placeholder: Copy.Navigation.tagNamePlaceholder,
                                   text: configuration.renameTagName, actionTitle: Copy.Navigation.rename,
                                   onConfirm: configuration.confirmRenameTag)
            }
    }

    func emptyTrashAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .sheet(isPresented: configuration.showingEmptyTrash) {
                AppConfirmationDialog(
                    title: Copy.Panel.emptyRecycleBinConfirmTitle,
                    message: Copy.Panel.emptyRecycleBinConfirm,
                    actionTitle: Copy.Import.settingsEmptyTrashConfirmAction,
                    actionIdentifier: "confirmEmptyTrash",
                    isDestructive: true,
                    onConfirm: configuration.confirmEmptyTrash
                )
            }
    }

    func renameSmartFolderAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .sheet(isPresented: configuration.showingRenameSmartFolder, onDismiss: {
                configuration.renameSmartFolderName.wrappedValue = ""
            }) {
                AppTextEntryDialog(title: Copy.Navigation.renameSmartFolder, placeholder: Copy.Navigation.smartFolderNamePlaceholder,
                                   text: configuration.renameSmartFolderName, actionTitle: Copy.Navigation.rename,
                                   onConfirm: configuration.confirmRenameSmartFolder)
            }
    }

    func permanentDeleteAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .sheet(isPresented: configuration.showingPermanentDelete) {
                AppConfirmationDialog(
                    title: configuration.permanentDeleteTitle(),
                    message: Copy.Panel.permanentlyDeleteWarning,
                    actionTitle: Copy.Import.settingsEmptyTrashConfirmAction,
                    actionIdentifier: "confirmPermanentDelete",
                    isDestructive: true,
                    onConfirm: configuration.confirmPermanentDelete
                )
            }
    }

    func duplicateImportAlert(_ configuration: MainWindowDialogConfiguration) -> some View {
        self
            .sheet(isPresented: Binding(
                get: { configuration.showingDuplicateCheck.wrappedValue },
                set: { if !$0 && configuration.showingDuplicateCheck.wrappedValue {
                    configuration.cancelDuplicateImport()
                } }
            )) {
                AppDialog(title: configuration.duplicateDialogTitle, message: Copy.Feedback.importDuplicateMessage) {
                    EmptyView()
                } actions: {
                    Button(Copy.Navigation.cancel, role: .cancel, action: configuration.cancelDuplicateImport)
                        .sheetSecondaryActionStyle()
                        .keyboardShortcut(.cancelAction)
                    Button(Copy.Navigation.importAll, action: configuration.confirmImportAllDuplicates)
                        .sheetSecondaryActionStyle()
                    Button(Copy.Navigation.skipAll, action: configuration.confirmSkipDuplicates)
                        .sheetPrimaryActionStyle()
                }
            }
    }
}
