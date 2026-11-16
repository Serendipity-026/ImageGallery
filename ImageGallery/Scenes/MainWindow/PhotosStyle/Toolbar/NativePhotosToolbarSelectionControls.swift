import SwiftUI

struct NativePhotosToolbarSelectionControls: View {
    let actions: NativePhotosToolbarActions
    let selectedCount: Int
    let isSelectionFavorited: Bool
    let isInDuplicatesMode: Bool
    let albums: [NativePhotoContextMenuAlbum]
    let tags: [NativePhotoContextMenuTag]

    private var isEnabled: Bool { selectedCount > 0 }
    private var isBatchInfoEnabled: Bool {
        BatchInfoPresentationPolicy.isAvailable(forSelectionCount: selectedCount)
    }

    /// The selection cluster stays mounted in every selection state. Native
    /// macOS toolbars keep their actions visible and disable them instead of
    /// unmounting, so the toolbar never reflows on the first click and the
    /// available actions stay discoverable while the selection is empty.
    var body: some View {
        PhotosToolbarCluster {
            Button(action: actions.favoriteSelection) {
                Label(
                    favoriteTitle,
                    systemImage: LibrarySelectionFavoritePresentation.iconName(
                        isFavorite: isSelectionFavorited
                    )
                )
                .photosToolbarSymbol()
            }
            .photosToolbarButtonControl(isActive: isEnabled && isSelectionFavorited)
            .photosToolbarClusterControl()
            .disabled(!isEnabled)
            .help(favoriteTitle)
            .accessibilityLabel(favoriteTitle)
            .accessibilityIdentifier("libraryToolbarFavorite")

            Button(action: actions.showSelectionInfo) {
                Label(Copy.contextMenuShowInfo, systemImage: "info.circle")
                    .photosToolbarSymbol()
            }
            .photosToolbarButtonControl()
            .photosToolbarClusterControl()
            .disabled(!isBatchInfoEnabled)
            .help(Copy.contextMenuShowInfo)
            .accessibilityLabel(Copy.contextMenuShowInfo)
            .accessibilityIdentifier("libraryToolbarSelectionInfo")

            Menu {
                selectionActions
                    .disabled(!isEnabled)
            } label: {
                Label(Copy.toolbarMoreLabel, systemImage: "ellipsis")
                    .photosToolbarSymbol()
            }
            .photosToolbarMenuControl()
            .photosToolbarClusterControl()
            .accessibilityIdentifier("libraryToolbarSelectionActions")
            .accessibilityLabel(isEnabled ? Copy.selectedCount(selectedCount) : Copy.toolbarMoreLabel)
            .help(isEnabled ? Copy.selectedCount(selectedCount) : Copy.toolbarSelectionRequired)
        }
    }

    @ViewBuilder
    private var selectionActions: some View {
        Button(action: actions.favoriteSelection) {
            Label(favoriteTitle, systemImage: LibrarySelectionFavoritePresentation.iconName(isFavorite: isSelectionFavorited))
        }
        Button(action: actions.shareSelection) {
            Label(Copy.toolbarShareLabel, systemImage: "square.and.arrow.up")
        }
        Button(action: actions.showSelectionInfo) {
            Label(Copy.contextMenuShowInfo, systemImage: "info.circle")
        }
        .disabled(!isBatchInfoEnabled)

        Divider()
        Menu(Copy.addToAlbum) {
            ForEach(albums, id: \.id) { album in
                Button {
                    actions.setSelectionAlbumMembership(album.id, album.membershipState.shouldContainAfterToggle)
                } label: {
                    Label(album.name, systemImage: album.membershipState == .all ? "checkmark" : album.iconName)
                }
            }
        }
        .disabled(albums.isEmpty)
        Menu(Copy.addTag) {
            ForEach(tags, id: \.id) { tag in
                Button {
                    actions.setSelectionTagMembership(tag.id, tag.membershipState.shouldContainAfterToggle)
                } label: {
                    Label(tag.name, systemImage: tag.membershipState == .all ? "checkmark" : "tag")
                }
            }
        }
        .disabled(tags.isEmpty)
        Menu(Copy.ratingCategory) {
            ForEach(0...5, id: \.self) { rating in
                Button(action: { actions.setSelectionRating(rating) }) {
                    Label(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating), systemImage: rating == 0 ? "star.slash" : "star")
                }
            }
        }

        Divider()
        Button(action: actions.rotateSelectionLeft) { Label(Copy.contextMenuRotateLeft, systemImage: "rotate.left") }
        Button(action: actions.rotateSelectionRight) { Label(Copy.contextMenuRotateRight, systemImage: "rotate.right") }
        Button(action: actions.revealSelectionInFinder) { Label(Copy.revealInFinder, systemImage: "folder") }
        Button(action: actions.markupSelection) { Label(Copy.toolbarMarkupLabel, systemImage: "pencil.tip.crop.circle") }
        if LibraryToolbarMoreActionAvailability.shouldShowMergeDuplicates(inDuplicatesMode: isInDuplicatesMode) {
            Button(action: actions.mergeDuplicates) { Label(Copy.toolbarMergeDuplicates, systemImage: "checkmark.circle") }
        }

        Divider()
        Button(role: .destructive, action: actions.deleteSelection) {
            Label(Copy.toolbarMoveToRecycleBin, systemImage: "trash")
        }
    }

    /// An empty selection must not report "favorited": `allSatisfy` is
    /// vacuously true for an empty collection, which would flip the heart to
    /// its cancel-favorite wording before anything is selected.
    private var favoriteTitle: String {
        Copy.favoriteActionTitle(isFavorite: isEnabled && isSelectionFavorited)
    }

}

nonisolated enum LibrarySelectionFavoritePresentation {
    static func iconName(isFavorite: Bool) -> String {
        isFavorite ? "heart.fill" : "heart"
    }
}

nonisolated enum BatchInfoPresentationPolicy {
    static func isAvailable(forSelectionCount count: Int) -> Bool {
        count > 1
    }
}

nonisolated enum LibraryToolbarMoreActionAvailability {
    static func shouldShowMergeDuplicates(inDuplicatesMode: Bool) -> Bool {
        inDuplicatesMode
    }
}
