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
