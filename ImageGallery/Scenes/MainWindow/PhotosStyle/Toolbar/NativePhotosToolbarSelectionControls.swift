import SwiftUI

struct NativePhotosToolbarSelectionControls: ToolbarContent {
    let actions: NativePhotosToolbarActions
    let selectedCount: Int
    let isSelectionFavorited: Bool
    let isInDuplicatesMode: Bool

    private var isEnabled: Bool { selectedCount > 0 }
    private var isBatchInfoEnabled: Bool {
        BatchInfoPresentationPolicy.isAvailable(forSelectionCount: selectedCount)
    }
    private var unavailableHelp: String { Copy.toolbarSelectionRequired }

    var body: some ToolbarContent {
        PhotosToolbarGroupItem(id: "library.selection.primary") {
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
                .photosToolbarButtonControl(isActive: isSelectionFavorited)
                .photosToolbarClusterControl()
                .accessibilityIdentifier("libraryToolbarFavorite")
                .accessibilityLabel(favoriteTitle)
                .help(isEnabled ? favoriteHelp : unavailableHelp)

                Button(action: actions.shareSelection) {
                    Label(Copy.toolbarShareLabel, systemImage: "square.and.arrow.up")
                        .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.share)
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .accessibilityIdentifier("libraryToolbarShare")
                .accessibilityLabel(Copy.toolbarShareLabel)
                .help(isEnabled ? Copy.toolbarShareHelp : unavailableHelp)

                Button(action: actions.showSelectionInfo) {
                    Label(Copy.contextMenuShowInfo, systemImage: "info.circle")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .accessibilityIdentifier("libraryToolbarInfo")
                .help(isBatchInfoEnabled ? Copy.batchInfoShowHelp : Copy.batchInfoSelectionRequired)
                .disabled(!isBatchInfoEnabled)

                Menu {
                    Menu(Copy.ratingCategory) {
                        ForEach(0...5, id: \.self) { rating in
                            Button(action: { actions.setSelectionRating(rating) }) {
                                Label(
                                    rating == 0 ? Copy.detailNoRating : Copy.ratingStars(rating),
                                    systemImage: rating == 0 ? "star.slash" : "star"
                                )
                            }
                        }
                    }
                    Divider()
                    Button(action: actions.rotateSelectionLeft) {
                        Label(Copy.contextMenuRotateLeft, systemImage: "rotate.left")
                    }
                    Button(action: actions.rotateSelectionRight) {
                        Label(Copy.contextMenuRotateRight, systemImage: "rotate.right")
                    }
                    Divider()
                    Button(action: actions.revealSelectionInFinder) {
                        Label(Copy.revealInFinder, systemImage: "folder")
                    }
                    Button(action: actions.markupSelection) {
                        Label(Copy.toolbarMarkupLabel, systemImage: "pencil.tip.crop.circle")
                    }
                    if LibraryToolbarMoreActionAvailability.shouldShowMergeDuplicates(
                        inDuplicatesMode: isInDuplicatesMode
                    ) {
                        Divider()
                        Button(action: actions.mergeDuplicates) {
                            Label(Copy.toolbarMergeDuplicates, systemImage: "checkmark.circle")
                        }
                    }
                } label: {
                    Label(Copy.toolbarMoreLabel, systemImage: "ellipsis")
                        .photosToolbarSymbol()
                }
                .photosToolbarMenuControl()
                .photosToolbarClusterControl()
                .accessibilityIdentifier("libraryToolbarMore")
                .help(isEnabled ? Copy.toolbarMoreHelp : unavailableHelp)
            }
            .disabled(!isEnabled)
        }

        if #available(macOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(id: "library.deleteSeparator", placement: .primaryAction) {
                Color.clear
                    .frame(width: Spacing.sm, height: 1)
                    .accessibilityHidden(true)
            }
        }

        PhotosToolbarGroupItem(id: "library.selection.delete") {
            PhotosToolbarCluster {
                Button(role: .destructive, action: actions.deleteSelection) {
                    Label(Copy.toolbarMoveToRecycleBin, systemImage: "trash")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .accessibilityIdentifier("libraryToolbarDelete")
                .accessibilityLabel(Copy.toolbarMoveToRecycleBin)
                .help(isEnabled ? Copy.toolbarMoveSelectionToRecycleBinHelp : unavailableHelp)
                .disabled(!isEnabled)
            }
        }
    }

    private var favoriteTitle: String {
        Copy.favoriteActionTitle(isFavorite: isSelectionFavorited)
    }

    private var favoriteHelp: String {
        isSelectionFavorited ? Copy.contextMenuUnfavorite : Copy.toolbarFavoriteHelp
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
