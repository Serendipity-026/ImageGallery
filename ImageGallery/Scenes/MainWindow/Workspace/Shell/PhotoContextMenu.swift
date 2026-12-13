import SwiftUI

/// The shared contextual organization menu used by every browsing layout.
/// Keeping its actions in one SwiftUI surface prevents list and grid from
/// slowly losing capabilities that already exist in the native grid.
struct PhotoContextMenu: View {
    let photo: Photo
    let actions: NativePhotoContextMenuActions
    let onOpen: (Photo) -> Void

    var body: some View {
        Button {
            perform { onOpen(photo) }
        } label: {
            Label(Copy.contextMenuOpen, systemImage: "arrow.up.forward.app")
        }

        Button { perform { actions.renamePhoto(photo) } } label: {
            Label(Copy.renamePhotoTitle, systemImage: "pencil")
        }

        Menu {
            ForEach(0...5, id: \.self) { rating in
                Button {
                    perform { actions.setSelectionRating(rating) }
                } label: {
                    if commonRating == rating {
                        Label(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating), systemImage: "checkmark")
                    } else {
                        Label(rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating), systemImage: rating == 0 ? "star.slash" : "star")
                    }
                }
            }
        } label: {
            Label(Copy.ratingCategory, systemImage: "star")
        }

        Menu {
            PhotoColorLabelMenuOptions(selection: commonColorLabel) { value in
                perform { actions.setSelectionColorLabel(value) }
            }
        } label: {
            Label(String(localized: "colorLabel", defaultValue: "色标"), systemImage: "square.fill")
        }

        Divider()

        if LibraryMediaKind.candidate(for: photo.fileURL) == .image {
            Menu {
                Button { perform(actions.rotateSelectionLeft) } label: {
                    Label(Copy.contextMenuRotateLeft, systemImage: "rotate.left")
                }
                Button { perform(actions.rotateSelectionRight) } label: {
                    Label(Copy.contextMenuRotateRight, systemImage: "rotate.right")
                }
            } label: {
                Label(Copy.contextMenuRotateSubmenu, systemImage: "rotate.right")
            }
        }

        Button { perform(actions.shareSelection) } label: {
            Label(Copy.contextMenuShare, systemImage: "square.and.arrow.up")
        }

        Menu {
            ForEach(actions.albums, id: \.id) { album in
                Button {
                    perform {
                        actions.setSelectionAlbumMembership(
                            album.id,
                            PhotoContextMenuMembershipPolicy.desiredMembership(
                                isCurrentSelection: isCurrentSelection,
                                selectionState: album.membershipState,
                                photoContains: actions.photoIsInAlbum(photo, album.id)
                            )
                        )
                    }
                } label: {
                    membershipLabel(album.name, symbol: album.iconName, state: albumState(album))
                }
            }
        } label: {
            Label(Copy.addToAlbum, systemImage: "rectangle.stack.badge.plus")
        }

        Menu {
            ForEach(actions.tags, id: \.id) { tag in
                Button {
                    perform {
                        actions.setSelectionTagMembership(
                            tag.id,
                            PhotoContextMenuMembershipPolicy.desiredMembership(
                                isCurrentSelection: isCurrentSelection,
                                selectionState: tag.membershipState,
                                photoContains: actions.photoHasTag(photo, tag.id)
                            )
                        )
                    }
                } label: {
                    membershipLabel(tag.name, symbol: "tag", state: tagState(tag))
                }
            }
        } label: {
            Label(Copy.addTag, systemImage: "tag")
        }

        if actions.canSetSelectionAsAlbumCover() {
            Button {
                perform { actions.setSelectionAsAlbumCover(photo) }
            } label: {
                Label(String(localized: "albumSetCustomCover", defaultValue: "设为项目封面"), systemImage: "photo.on.rectangle.angled")
            }
        }

        Divider()

        Button { perform(actions.adjustCaptureDate) } label: {
            Label(Copy.adjustCaptureDate, systemImage: "calendar.badge.clock")
        }
        if LibraryMediaKind.candidate(for: photo.fileURL) == .image {
            Button { perform { actions.showInfo(photo) } } label: {
                Label(Copy.contextMenuShowInfo, systemImage: "info.circle")
            }
        }
        Button { perform(actions.revealSelectionInFinder) } label: {
            Label(Copy.revealInFinder, systemImage: "folder")
        }
        if actions.isPhotoUnavailable(photo) {
            Button { perform { actions.relinkPhoto(photo) } } label: {
                Label(Copy.relinkOriginalPhoto, systemImage: "arrow.triangle.2.circlepath")
            }
        }

        Divider()

        Button(role: .destructive) { perform(actions.deleteSelection) } label: {
            Label(Copy.delete, systemImage: "trash")
        }
    }

    private var isCurrentSelection: Bool { actions.selectionContainsPhoto(photo) }

    private var commonRating: Int? {
        isCurrentSelection ? actions.commonSelectionRating() : photo.rating
    }

    private var commonColorLabel: PhotoSelectionColorLabel {
        isCurrentSelection ? actions.commonSelectionColorLabel() : .shared(photo.colorLabel)
    }

    private func albumState(_ album: NativePhotoContextMenuAlbum) -> PhotoSelectionMembershipState {
        isCurrentSelection ? album.membershipState : (actions.photoIsInAlbum(photo, album.id) ? .all : .none)
    }

    private func tagState(_ tag: NativePhotoContextMenuTag) -> PhotoSelectionMembershipState {
        isCurrentSelection ? tag.membershipState : (actions.photoHasTag(photo, tag.id) ? .all : .none)
    }

    @ViewBuilder
    private func membershipLabel(
        _ title: String,
        symbol: String,
        state: PhotoSelectionMembershipState
    ) -> some View {
        switch state {
        case .all:
            Label(title, systemImage: "checkmark")
        case .some:
            Label(title, systemImage: "minus")
        case .none:
            Label(title, systemImage: symbol)
        }
    }

    private func perform(_ action: () -> Void) {
        actions.prepareSelection(photo)
        action()
    }
}

nonisolated enum PhotoContextMenuMembershipPolicy {
    static func desiredMembership(
        isCurrentSelection: Bool,
        selectionState: PhotoSelectionMembershipState,
        photoContains: Bool
    ) -> Bool {
        isCurrentSelection ? selectionState != .all : !photoContains
    }
}
