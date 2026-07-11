import SwiftUI

extension View {
    @MainActor
    func mainWindowPresentation(_ configuration: MainWindowPresentationConfiguration) -> some View {
        self
            .exposeMainWindowActions(.make(
                model: configuration.model,
                modelContext: configuration.modelContext,
                folders: configuration.folders,
                visiblePhotos: configuration.visiblePhotos,
                selection: configuration.selection,
                photoDetailCommands: configuration.photoDetailCommands,
                focusSearch: configuration.focusSearch,
                actions: configuration.actions
            ))
            .mainWindowSheets(.make(from: configuration))
            .fatalErrorAlert(model: configuration.model)
    }
}
