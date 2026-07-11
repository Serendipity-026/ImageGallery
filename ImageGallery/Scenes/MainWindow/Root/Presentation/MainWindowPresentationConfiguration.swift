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
    var focusedActionsConfiguration: MainWindowFocusedActionsConfiguration {
        MainWindowFocusedActionsConfiguration(
            model: model,
            modelContext: modelContext,
            folders: folders,
            visiblePhotos: visiblePhotos,
            selection: selection,
            photoDetailCommands: photoDetailCommands,
            focusSearch: focusSearch,
            actions: actions
        )
    }

    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        Self(
            model: configuration.core.model,
            modelContext: configuration.core.modelContext,
            bindableGrid: configuration.core.bindableGrid,
            folders: configuration.data.folders,
            visiblePhotos: configuration.presentation.visiblePhotos,
            selection: configuration.state.selection,
            photoDetailCommands: configuration.presentation.photoDetailCommands,
            focusSearch: configuration.presentation.onFocusSearch,
            actions: configuration.actions
        )
    }
}
