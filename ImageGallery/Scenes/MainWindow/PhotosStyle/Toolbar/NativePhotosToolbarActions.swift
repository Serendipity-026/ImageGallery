import Foundation

struct NativePhotosToolbarActions {
    let mergeDuplicates: () -> Void
    let favoriteSelection: () -> Void
    let setSelectionRating: (Int) -> Void
    let setSelectionAlbumMembership: (UUID, Bool) -> Void
    let setSelectionTagMembership: (UUID, Bool) -> Void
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
                model.grid.batchToggleFavorite()
            },
            setSelectionRating: { model.grid.batchSetRating($0) },
            setSelectionAlbumMembership: { folderID, shouldBelong in
                guard let folder = model.grid.folders.first(where: { $0.id == folderID }) else { return }
                if shouldBelong {
                    model.grid.batchAdd(to: folder)
                } else {
                    model.grid.batchRemove(from: folder)
                }
            },
            setSelectionTagMembership: { tagID, shouldContain in
                guard let tag = model.grid.allTags.first(where: { $0.id == tagID }) else { return }
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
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
