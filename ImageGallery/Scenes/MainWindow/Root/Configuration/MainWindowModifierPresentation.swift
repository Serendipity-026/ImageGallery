import SwiftUI

struct MainWindowModifierPresentation {
    let photoDetailCommands: Binding<PhotoDetailCommandTokens>
    let visiblePhotos: [Photo]
    let batchDeleteTitle: String
    let duplicateDialogTitle: String
    let undoManager: ImageGalleryUndoManager
    let accentColor: AccentColor
    let onFocusSearch: @MainActor () -> Void
}

extension MainWindowModifierPresentation {
    @MainActor
    static func make(from contentView: ContentView) -> Self {
        Self(
            photoDetailCommands: contentView.$photoDetailCommands,
            visiblePhotos: contentView.model.grid.visiblePhotos,
            batchDeleteTitle: contentView.model.grid.batchDeleteTitle,
            duplicateDialogTitle: contentView.model.grid.duplicateDialogTitle,
            undoManager: contentView.model.undoManager,
            accentColor: contentView.model.accentColor,
            onFocusSearch: {
                contentView.isSearchFocused = true
            }
        )
    }
}
