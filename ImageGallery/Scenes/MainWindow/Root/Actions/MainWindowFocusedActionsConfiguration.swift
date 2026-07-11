import SwiftData
import SwiftUI

struct MainWindowFocusedActionsConfiguration {
    let model: ContentViewModel
    let modelContext: ModelContext
    let folders: [Folder]
    let visiblePhotos: [Photo]
    let selection: SelectionState
    let photoDetailCommands: Binding<PhotoDetailCommandTokens>
    let focusSearch: @MainActor () -> Void
    let actions: MainWindowBodyActions
}
