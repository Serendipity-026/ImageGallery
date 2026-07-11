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
            folders: configuration.data.folders,
            visiblePhotos: configuration.visiblePhotos,
            selection: configuration.state.selection,
            photoDetailCommands: configuration.photoDetailCommands,
            focusSearch: configuration.onFocusSearch,
            actions: configuration.actions
        )
    }
}
