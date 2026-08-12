import Foundation

struct NativePhotosToolbarActions {
    let mergeDuplicates: () -> Void
    let favoriteSelection: () -> Void
    let setSelectionRating: (Int) -> Void
    let shareSelection: () -> Void
    let deleteSelection: () -> Void
    let revealSelectionInFinder: () -> Void
    let rotateSelectionLeft: () -> Void
    let rotateSelectionRight: () -> Void
    let markupSelection: () -> Void
    let showSelectionInfo: () -> Void
}

extension NativePhotosToolbarActions {
    @MainActor
    static func make(
        for model: ContentViewModel,
        showSelectionInfo: @escaping () -> Void = {}
    ) -> Self {
        Self(
            mergeDuplicates: { model.sidebarSelection = .duplicates },
            favoriteSelection: {
                let photos = model.grid.selectedPhotosInVisible
                let allFavorited = !photos.isEmpty && photos.allSatisfy(\.isFavoriteComputed)
                model.grid.batchSetRating(allFavorited ? 0 : 5)
            },
            setSelectionRating: { model.grid.batchSetRating($0) },
            shareSelection: {
                guard !model.grid.shouldThrottleShareRequest() else { return }
                let urls = model.grid.shareSelectedURLs()
                guard !urls.isEmpty else { return }
                model.grid.sharingURLs = urls
            },
            deleteSelection: { model.grid.handleDelete() },
            revealSelectionInFinder: {
                let urls = model.grid.selection.selectedPhotos(in: model.grid.visiblePhotos).map(\.fileURL)
                PhotosFinderRevealAction.reveal(urls)
            },
            rotateSelectionLeft: { model.grid.rotateSelected(clockwise: false) },
            rotateSelectionRight: { model.grid.rotateSelected(clockwise: true) },
            markupSelection: { model.grid.showingMarkupSheet = true },
            showSelectionInfo: showSelectionInfo
        )
    }
}
