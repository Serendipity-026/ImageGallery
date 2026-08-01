struct MainWindowModifierData {
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
    let photoMetadata: [PhotoMetadata]
    let albumMemberships: [PhotoAlbumMembership]
}

extension MainWindowModifierData {
    @MainActor
    static func make(from contentView: ContentView) -> Self {
        Self(
            allPhotos: contentView.allPhotos,
            folders: contentView.folders,
            allTags: contentView.allTags,
            smartFolders: contentView.smartFolders,
            photoMetadata: contentView.photoMetadata,
            albumMemberships: contentView.albumMemberships
        )
    }
}
