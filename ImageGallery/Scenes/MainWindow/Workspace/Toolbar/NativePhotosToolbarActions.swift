import Foundation

struct NativePhotosToolbarActions {
    let createProject: (() -> Void)?
    let mergeDuplicates: () -> Void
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
            createProject: model.sidebarSelection == .recentlyDeleted ? nil : { model.grid.beginProjectCreation() },
            mergeDuplicates: { model.sidebarSelection = .duplicates },
            setSelectionRating: { model.grid.metadataEditor.batchSetRating($0) },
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
                _ = model.grid.metadataEditor.batchSetTagMembership(tag, shouldContain: shouldContain)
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
            rotateSelectionLeft: { model.grid.assetEditor.rotateSelected(clockwise: false) },
            rotateSelectionRight: { model.grid.assetEditor.rotateSelected(clockwise: true) },
            markupSelection: { model.grid.showingMarkupSheet = true },
            showSelectionInfo: showSelectionInfo
        )
    }
}
