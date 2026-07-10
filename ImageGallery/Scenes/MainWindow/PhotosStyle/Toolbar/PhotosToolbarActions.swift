import Foundation

struct PhotosToolbarActions {
    let submitSearch: (String) -> Void
    let mergeDuplicates: () -> Void
    let revealSelectionInFinder: () -> Void
    let rotateSelectionLeft: () -> Void
    let rotateSelectionRight: () -> Void
    let markupSelection: () -> Void
}

extension PhotosToolbarActions {
    @MainActor
    static func make(for model: ContentViewModel) -> Self {
        Self(
            submitSearch: { model.grid.recordRecentSearch($0) },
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
