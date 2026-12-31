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
            Label(Copy.Navigation.contextMenuOpen, systemImage: "arrow.up.forward.app")
        }

        Button { perform { actions.renamePhoto(photo) } } label: {
            Label(Copy.Navigation.renamePhotoTitle, systemImage: "pencil")
        }

        Menu {
            PhotoRatingMenuOptions(current: commonRating) { rating in
                perform { actions.setSelectionRating(rating) }
            }
        } label: {
            Label(Copy.Navigation.ratingCategory, systemImage: "star")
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
                    Label(Copy.Navigation.contextMenuRotateLeft, systemImage: "rotate.left")
                }
                Button { perform(actions.rotateSelectionRight) } label: {
                    Label(Copy.Navigation.contextMenuRotateRight, systemImage: "rotate.right")
                }
            } label: {
                Label(Copy.Navigation.contextMenuRotateSubmenu, systemImage: "rotate.right")
            }
        }

        Button { perform(actions.shareSelection) } label: {
            Label(Copy.Navigation.contextMenuShare, systemImage: "square.and.arrow.up")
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
            Label(Copy.Navigation.addToAlbum, systemImage: IconNames.joinAlbum)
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
            Label(Copy.Navigation.addTag, systemImage: "tag")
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
            Label(Copy.Detail.adjustCaptureDate, systemImage: "calendar.badge.clock")
        }
        if LibraryMediaKind.isRenderableInViewer(photo.fileURL) {
            Button { perform { actions.showInfo(photo) } } label: {
                Label(Copy.Navigation.contextMenuShowInfo, systemImage: "info.circle")
            }
        }
        Button { perform(actions.revealSelectionInFinder) } label: {
            Label(Copy.Navigation.revealInFinder, systemImage: "folder")
        }
        if actions.isPhotoUnavailable(photo) {
            Button { perform { actions.relinkPhoto(photo) } } label: {
                Label(Copy.Navigation.relinkOriginalPhoto, systemImage: "arrow.triangle.2.circlepath")
            }
        }

        Divider()

        Button(role: .destructive) { perform(actions.deleteSelection) } label: {
            Label(Copy.Navigation.delete, systemImage: "trash")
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
