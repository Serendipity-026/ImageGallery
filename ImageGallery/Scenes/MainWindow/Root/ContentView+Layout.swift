import SwiftUI

extension ContentView {
    var mainLayout: some View {
        PhotosMainWindowView(
            model: model,
            showSidebar: Bindable(model.settings).showSidebar,
            isDropTargeted: $isDropTargeted,
            folders: folders,
            tags: allTags,
            smartFolders: smartFolders,
            photoDetailCommands: $photoDetailCommands,
            onDrop: { providers in model.importVM.handleDrop(providers: providers) },
            onPhotoDoubleTap: { handlePhotoDoubleTap($0) },
            onToastDismiss: { model.scheduleDismissToast() },
            onRetryStorage: { model.checkStorage() },
            onDismissStorageError: { model.storageErrorMessage = nil }
        )
    }
}
