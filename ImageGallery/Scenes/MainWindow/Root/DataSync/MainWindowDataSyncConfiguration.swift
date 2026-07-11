import SwiftData

struct MainWindowDataSyncConfiguration {
    let model: ContentViewModel
    let modelContext: ModelContext
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
    let filterState: FilterState
    let selection: SelectionState
    let onSelectionEscape: () -> Void
}

extension MainWindowDataSyncConfiguration {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        Self(
            model: configuration.model,
            modelContext: configuration.modelContext,
            allPhotos: configuration.allPhotos,
            folders: configuration.folders,
            allTags: configuration.allTags,
            smartFolders: configuration.smartFolders,
            filterState: configuration.filterState,
            selection: configuration.selection,
            onSelectionEscape: configuration.actions.onSelectionEscape
        )
    }
}
