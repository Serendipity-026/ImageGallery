import Foundation

struct NativePhotosToolbarActions {
    let mergeDuplicates: () -> Void
    let revealSelectionInFinder: () -> Void
    let rotateSelectionLeft: () -> Void
    let rotateSelectionRight: () -> Void
    let markupSelection: () -> Void
}

extension NativePhotosToolbarActions {
    @MainActor
    static func make(for model: ContentViewModel) -> Self {
        Self(
            mergeDuplicates: { model.grid.keepNewestPerDuplicateGroup() },
            revealSelectionInFinder: {
                let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map(\.fileURL)
                PhotosFinderRevealAction.reveal(urls)
            },
            rotateSelectionLeft: { model.grid.rotateSelected(clockwise: false) },
            rotateSelectionRight: { model.grid.rotateSelected(clockwise: true) },
            markupSelection: { model.grid.showingMarkupSheet = true }
        )
    }
}
