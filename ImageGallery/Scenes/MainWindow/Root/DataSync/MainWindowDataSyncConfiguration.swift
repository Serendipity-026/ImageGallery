import SwiftData

struct MainWindowDataSyncConfiguration {
    let model: ContentViewModel
    let modelContext: ModelContext
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
    let photoMetadata: [PhotoMetadataSnapshot]
    let albumMemberships: [PhotoAlbumMembershipSnapshot]
    let relationSnapshots: MainWindowRelationSnapshotState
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
            model: configuration.core.model,
            modelContext: configuration.core.modelContext,
            allPhotos: configuration.data.allPhotos,
            folders: configuration.data.folders,
            allTags: configuration.data.allTags,
            smartFolders: configuration.data.smartFolders,
            photoMetadata: configuration.data.photoMetadata,
            albumMemberships: configuration.data.albumMemberships,
            relationSnapshots: configuration.data.relationSnapshots,
            filterState: configuration.state.filterState,
            selection: configuration.state.selection,
            onSelectionEscape: configuration.actions.onSelectionEscape
        )
    }
}
