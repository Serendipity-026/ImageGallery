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
