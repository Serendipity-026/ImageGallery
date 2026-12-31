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
                Label(Copy.Library.batchInfoTitle, systemImage: "info.circle")
                    .photosToolbarSymbol()
            }
            .photosToolbarButtonControl(isActive: showingInfo)
            .activeToolMark(showingInfo)
            .accessibilityAddTraits(showingInfo ? .isSelected : [])
            .disabled(!isBatchInfoEnabled)
            .help(isBatchInfoEnabled ? Copy.Library.batchInfoShowHelp : Copy.Library.batchInfoSelectionRequired)
            .accessibilityLabel(Copy.Library.batchInfoTitle)
            .accessibilityIdentifier("libraryToolbarSelectionInfo")

            Menu {
                selectionActions
            } label: {
                Label(Copy.Accessibility.toolbarMoreLabel, systemImage: "ellipsis")
                    .photosToolbarSymbol()
            }
            .photosToolbarMenuControl()
            .disabled(!isEnabled)
            .accessibilityIdentifier("libraryToolbarSelectionActions")
            .accessibilityLabel(Copy.Accessibility.toolbarMoreLabel)
            .accessibilityValue(isEnabled ? Copy.Panel.selectedCount(selectedCount) : Copy.Accessibility.toolbarSelectionRequired)
            .help(isEnabled ? Copy.Accessibility.toolbarMoreLabel : Copy.Accessibility.toolbarSelectionRequired)
        }
    }

    @ViewBuilder
    private var selectionActions: some View {
        Button(action: actions.shareSelection) {
            Label(Copy.Accessibility.toolbarShareLabel, systemImage: "square.and.arrow.up")
        }

        Divider()
        if !albums.isEmpty {
            Menu(Copy.Navigation.addToAlbum) {
                ForEach(albums, id: \.id) { album in
                    Button {
                        actions.setSelectionAlbumMembership(album.id, album.membershipState.shouldContainAfterToggle)
                    } label: {
                        Label(album.name, systemImage: album.membershipState == .all ? "checkmark" : album.iconName)
                    }
                }
                if let create = actions.createProject {
                    Divider()
                    Button(Copy.Navigation.menuNewAlbum + "…", action: create)
                }
            }
        } else if let create = actions.createProject {
            Button(Copy.Navigation.menuNewAlbum + "…", action: create)
        }
        if !tags.isEmpty {
            Menu(Copy.Navigation.addTag) {
                ForEach(tags, id: \.id) { tag in
                    Button {
                        actions.setSelectionTagMembership(tag.id, tag.membershipState.shouldContainAfterToggle)
                    } label: {
                        Label(tag.name, systemImage: tag.membershipState == .all ? "checkmark" : "tag")
                    }
                }
            }
        }
        Menu(Copy.Navigation.ratingCategory) {
            PhotoRatingMenuOptions(current: BatchRatingScope.commonRating(selected), onSet: actions.setSelectionRating)
        }

        Divider()
        if selected.contains(where: { LibraryMediaKind.candidate(for: $0.fileURL) == .image }) {
            Menu(Copy.Accessibility.viewerToolbarRotateLabel) {
                Button(action: actions.rotateSelectionLeft) { Label(Copy.Navigation.contextMenuRotateLeft, systemImage: "rotate.left") }
                Button(action: actions.rotateSelectionRight) { Label(Copy.Navigation.contextMenuRotateRight, systemImage: "rotate.right") }
            }
            if selectedCount == 1 {
                Button(action: actions.markupSelection) { Label(Copy.Accessibility.toolbarMarkupLabel, systemImage: "pencil.tip.crop.circle") }
            }
        }
        Button(action: actions.revealSelectionInFinder) { Label(Copy.Navigation.revealInFinder, systemImage: "folder") }
        if LibraryToolbarMoreActionAvailability.shouldShowMergeDuplicates(inDuplicatesMode: isInDuplicatesMode) {
            Button(action: actions.mergeDuplicates) { Label(Copy.Accessibility.toolbarMergeDuplicates, systemImage: "checkmark.circle") }
        }

        Divider()
        Button(role: .destructive, action: actions.deleteSelection) {
            Label(Copy.Accessibility.toolbarMoveToRecycleBin, systemImage: "trash")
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
