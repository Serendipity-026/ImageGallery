import SwiftUI

struct NativePhotosToolbarSelectionControls: View {
    let actions: NativePhotosToolbarActions
    let selected: [Photo]
    private var selectedCount: Int { selected.count }
    let showingInfo: Bool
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
            Button(action: actions.showSelectionInfo) {
                Label(Copy.batchInfoTitle, systemImage: "info.circle")
                    .photosToolbarSymbol()
            }
            .photosToolbarButtonControl(isActive: showingInfo)
            .activeToolMark(showingInfo)
            .accessibilityAddTraits(showingInfo ? .isSelected : [])
            .disabled(!isBatchInfoEnabled)
            .help(isBatchInfoEnabled ? Copy.batchInfoShowHelp : Copy.batchInfoSelectionRequired)
            .accessibilityLabel(Copy.batchInfoTitle)
            .accessibilityIdentifier("libraryToolbarSelectionInfo")

            Menu {
                selectionActions
            } label: {
                Label(Copy.toolbarMoreLabel, systemImage: "ellipsis")
                    .photosToolbarSymbol()
            }
            .photosToolbarMenuControl()
            .disabled(!isEnabled)
            .accessibilityIdentifier("libraryToolbarSelectionActions")
            .accessibilityLabel(Copy.toolbarMoreLabel)
            .accessibilityValue(isEnabled ? Copy.selectedCount(selectedCount) : Copy.toolbarSelectionRequired)
            .help(isEnabled ? Copy.toolbarMoreLabel : Copy.toolbarSelectionRequired)
        }
    }

    @ViewBuilder
    private var selectionActions: some View {
        Button(action: actions.shareSelection) {
            Label(Copy.toolbarShareLabel, systemImage: "square.and.arrow.up")
        }

        Divider()
        if !albums.isEmpty {
            Menu(Copy.addToAlbum) {
                ForEach(albums, id: \.id) { album in
                    Button {
                        actions.setSelectionAlbumMembership(album.id, album.membershipState.shouldContainAfterToggle)
                    } label: {
                        Label(album.name, systemImage: album.membershipState == .all ? "checkmark" : album.iconName)
                    }
                }
                if let create = actions.createProject {
                    Divider()
                    Button(Copy.menuNewAlbum + "…", action: create)
                }
            }
        } else if let create = actions.createProject {
            Button(Copy.menuNewAlbum + "…", action: create)
        }
        if !tags.isEmpty {
            Menu(Copy.addTag) {
                ForEach(tags, id: \.id) { tag in
                    Button {
                        actions.setSelectionTagMembership(tag.id, tag.membershipState.shouldContainAfterToggle)
                    } label: {
                        Label(tag.name, systemImage: tag.membershipState == .all ? "checkmark" : "tag")
                    }
                }
            }
        }
        Menu(Copy.ratingCategory) {
            PhotoRatingMenuOptions(current: BatchRatingScope.commonRating(selected), onSet: actions.setSelectionRating)
        }

        Divider()
        if selected.contains(where: { LibraryMediaKind.candidate(for: $0.fileURL) == .image }) {
            Menu(Copy.viewerToolbarRotateLabel) {
                Button(action: actions.rotateSelectionLeft) { Label(Copy.contextMenuRotateLeft, systemImage: "rotate.left") }
                Button(action: actions.rotateSelectionRight) { Label(Copy.contextMenuRotateRight, systemImage: "rotate.right") }
            }
            if selectedCount == 1 {
                Button(action: actions.markupSelection) { Label(Copy.toolbarMarkupLabel, systemImage: "pencil.tip.crop.circle") }
            }
        }
        Button(action: actions.revealSelectionInFinder) { Label(Copy.revealInFinder, systemImage: "folder") }
        if LibraryToolbarMoreActionAvailability.shouldShowMergeDuplicates(inDuplicatesMode: isInDuplicatesMode) {
            Button(action: actions.mergeDuplicates) { Label(Copy.toolbarMergeDuplicates, systemImage: "checkmark.circle") }
        }

        Divider()
        Button(role: .destructive, action: actions.deleteSelection) {
            Label(Copy.toolbarMoveToRecycleBin, systemImage: "trash")
        }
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
