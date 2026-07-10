import SwiftData
import SwiftUI

struct MainWindowPresentationConfiguration {
    let model: ContentViewModel
    let modelContext: ModelContext
    let bindableGrid: Bindable<GridViewModel>
    let folders: [Folder]
    let visiblePhotos: [Photo]
    let selection: SelectionState
    let photoDetailCommands: Binding<PhotoDetailCommandTokens>
    let focusSearch: @MainActor () -> Void
    let actions: MainWindowBodyActions
}

extension MainWindowPresentationConfiguration {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        Self(
            model: configuration.model,
            modelContext: configuration.modelContext,
            bindableGrid: configuration.bindableGrid,
            folders: configuration.folders,
            visiblePhotos: configuration.visiblePhotos,
            selection: configuration.selection,
            photoDetailCommands: configuration.photoDetailCommands,
            focusSearch: configuration.onFocusSearch,
            actions: configuration.actions
        )
    }
}

extension View {
    @MainActor
    func mainWindowPresentation(_ configuration: MainWindowPresentationConfiguration) -> some View {
        self
            .exposeMainWindowActions(.make(
                model: configuration.model,
                modelContext: configuration.modelContext,
                folders: configuration.folders,
                visiblePhotos: configuration.visiblePhotos,
                selection: configuration.selection,
                photoDetailCommands: configuration.photoDetailCommands,
                focusSearch: configuration.focusSearch,
                actions: configuration.actions
            ))
            .batchRenameSheet(
                model: configuration.model,
                selection: configuration.selection,
                visiblePhotos: configuration.visiblePhotos,
                showingBatchRename: configuration.bindableGrid.showingBatchRenameSheet
            )
            .smartFolderCreateSheet(
                model: configuration.model,
                showingSheet: configuration.bindableGrid.showingNewSmartFolderSheet,
                pendingFilter: configuration.model.grid.pendingSmartFolderFilter ?? .empty
            )
            .shareSheet(model: configuration.model)
            .fatalErrorAlert(model: configuration.model)
    }
}
