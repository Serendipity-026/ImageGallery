import SwiftData
import SwiftUI

struct MainWindowModifierConfiguration {
    let model: ContentViewModel
    let bindableGrid: Bindable<GridViewModel>
    let settings: UserSettings
    let modelContext: ModelContext
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
    let selection: SelectionState
    let photoDetailCommands: Binding<PhotoDetailCommandTokens>
    let sidebarSelection: SidebarSelection?
    let filterState: FilterState
    let visiblePhotos: [Photo]
    let batchDeleteTitle: String
    let duplicateDialogTitle: String
    let undoManager: ImageGalleryUndoManager
    let accentColor: AccentColor
    let hasPurgedExpiredTrash: Binding<Bool>
    let onFocusSearch: @MainActor () -> Void
    let actions: MainWindowBodyActions
}
