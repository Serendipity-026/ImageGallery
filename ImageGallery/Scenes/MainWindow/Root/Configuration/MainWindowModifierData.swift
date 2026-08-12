struct MainWindowModifierData {
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
    let photoMetadata: [PhotoMetadataSnapshot]
    let albumMemberships: [PhotoAlbumMembershipSnapshot]
    let relationSnapshots: MainWindowRelationSnapshotState
}

extension MainWindowModifierData {
    @MainActor
    static func make(from contentView: ContentView) -> Self {
        Self(
            allPhotos: contentView.allPhotos,
            folders: contentView.folders,
            allTags: contentView.allTags,
            smartFolders: contentView.smartFolders,
            photoMetadata: contentView.relationSnapshots.metadata,
            albumMemberships: contentView.relationSnapshots.memberships,
            relationSnapshots: contentView.relationSnapshots
        )
    }
}
