import SwiftUI

extension ContentView {
    func mainLayout(mode: MainWindowMode) -> some View {
        PhotosMainWindowView(
            model: model,
            mode: mode,
            showSidebar: $showSidebar,
            isDropTargeted: $isDropTargeted,
            isSearchFocused: $isSearchFocused,
            folders: folders,
            tags: allTags,
            smartFolders: smartFolders,
            photoDetailCommands: $photoDetailCommands,
            onDrop: { providers in model.importVM.handleDrop(providers: providers) },
            onPhotoDoubleTap: { handlePhotoDoubleTap($0) },
            onToastDismiss: { model.scheduleDismissToast(id: $0) },
            onRetryStorage: { model.checkStorage() },
            onDismissStorageError: { model.storageErrorMessage = nil }
        )
    }
}
