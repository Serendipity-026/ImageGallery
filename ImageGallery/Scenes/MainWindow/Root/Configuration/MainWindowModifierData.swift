struct MainWindowModifierData {
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
}

extension MainWindowModifierData {
    @MainActor
    static func make(from contentView: ContentView) -> Self {
        Self(
            allPhotos: contentView.allPhotos,
            folders: contentView.folders,
            allTags: contentView.allTags,
            smartFolders: contentView.smartFolders
        )
    }
}
