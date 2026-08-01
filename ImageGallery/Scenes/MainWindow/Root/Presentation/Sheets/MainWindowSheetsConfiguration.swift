import SwiftUI

struct MainWindowSheetsConfiguration {
    let model: ContentViewModel
    let selection: SelectionState
    let visiblePhotos: [Photo]
    let showingBatchRename: Binding<Bool>
    let showingCaptureDateEditor: Binding<Bool>
    let showingNewSmartFolder: Binding<Bool>
    let pendingSmartFolderFilter: FilterState
}

extension MainWindowSheetsConfiguration {
    @MainActor
    static func make(
        from configuration: MainWindowPresentationConfiguration
    ) -> Self {
        Self(
            model: configuration.model,
            selection: configuration.selection,
            visiblePhotos: configuration.visiblePhotos,
            showingBatchRename: configuration.bindableGrid.showingBatchRenameSheet,
            showingCaptureDateEditor: configuration.bindableGrid.showingCaptureDateEditor,
            showingNewSmartFolder: configuration.bindableGrid.showingNewSmartFolderSheet,
            pendingSmartFolderFilter: configuration.model.grid.pendingSmartFolderFilter ?? .empty
        )
    }
}
