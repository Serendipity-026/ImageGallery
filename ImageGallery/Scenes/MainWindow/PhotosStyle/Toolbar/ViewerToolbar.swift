import SwiftUI

struct ViewerToolbarActions {
    let dismiss: () -> Void
    let share: () -> Void
    let favorite: () -> Void
    let rotateLeft: () -> Void
    let rotateRight: () -> Void
    let setRating: (Int) -> Void
    let revealInFinder: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void
    let resetZoom: () -> Void
    let actualSize: () -> Void
    let toggleInspector: () -> Void
    let toggleSlideshow: () -> Void
    let toggleFilmstrip: () -> Void
    let addToAlbum: (Folder) -> Void

    static func make(
        commandTokens: Binding<PhotoDetailCommandTokens>,
        dismiss: @escaping () -> Void,
        share: @escaping () -> Void,
        rotateLeft: @escaping () -> Void,
        rotateRight: @escaping () -> Void,
        addToAlbum: @escaping (Folder) -> Void = { _ in }
    ) -> Self {
        Self(
            dismiss: dismiss,
            share: share,
            favorite: { commandTokens.wrappedValue.favorite += 1 },
            rotateLeft: rotateLeft,
            rotateRight: rotateRight,
            setRating: { rating in
                commandTokens.wrappedValue.ratingValue = rating
                commandTokens.wrappedValue.rating += 1
            },
            revealInFinder: { commandTokens.wrappedValue.revealInFinder += 1 },
            zoomIn: { commandTokens.wrappedValue.zoomIn += 1 },
            zoomOut: { commandTokens.wrappedValue.zoomOut += 1 },
            resetZoom: { commandTokens.wrappedValue.resetZoom += 1 },
            actualSize: { commandTokens.wrappedValue.actualSize += 1 },
            toggleInspector: { commandTokens.wrappedValue.toggleInspector += 1 },
            toggleSlideshow: { commandTokens.wrappedValue.toggleSlideshow += 1 },
            toggleFilmstrip: { commandTokens.wrappedValue.toggleFilmstrip += 1 },
            addToAlbum: addToAlbum
        )
    }
}

struct ViewerToolbarContext: Equatable {
    let isFavorite: Bool
    let rating: Int
    let isInspectorPresented: Bool
    let isFilmstripVisible: Bool
}

/// Viewer-specific window toolbar. Its controls target PhotoDetailView through
/// the same command tokens used by menu and focused-command routing.
struct ViewerToolbar: ToolbarContent {
    let actions: ViewerToolbarActions
    let context: ViewerToolbarContext
    let isEnabled: Bool
    let albums: [Folder]
    let isTriageSession: Bool

    var body: some ToolbarContent {
        PhotosToolbarGroupItem(id: "viewer.back", placement: .navigation) {
            PhotosToolbarCluster {
                Button(action: actions.dismiss) {
                    Label(Copy.viewerToolbarBackLabel, systemImage: "chevron.backward")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.viewerToolbarBackLabel)
                .accessibilityIdentifier("viewerToolbarBack")
            }
        }

        PhotosToolbarGroupItem(id: "viewer.zoom") {
            PhotosToolbarCluster {
                Button(action: actions.zoomOut) {
                    Label(Copy.zoomPopoverZoomOut, systemImage: IconNames.minusMagnifyingglass)
                        .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.magnifyingGlass)
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.zoomPopoverZoomOut)
                .accessibilityLabel(Copy.zoomPopoverZoomOut)
                .accessibilityIdentifier("viewerToolbarZoomOut")

                Button(action: actions.zoomIn) {
                    Label(Copy.zoomPopoverZoomIn, systemImage: IconNames.plusMagnifyingglass)
                        .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.magnifyingGlass)
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.zoomPopoverZoomIn)
                .accessibilityLabel(Copy.zoomPopoverZoomIn)
                .accessibilityIdentifier("viewerToolbarZoomIn")
            }
            .help(Copy.toolbarZoomHelp)
            .disabled(!isEnabled)
        }

        PhotosToolbarGroupItem(id: "viewer.primaryActions") {
            PhotosToolbarCluster {
                Button(action: actions.share) {
                    Label(Copy.toolbarShareLabel, systemImage: "square.and.arrow.up")
                        .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.share)
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.toolbarShareHelp)
                .accessibilityIdentifier("viewerToolbarShare")

                Button(action: actions.favorite) {
                    Label(
                        Copy.favoriteActionTitle(isFavorite: context.isFavorite),
                        systemImage: context.isFavorite ? "heart.fill" : IconNames.heart
                    )
                    .photosToolbarSymbol()
                }
                .photosToolbarButtonControl(isActive: context.isFavorite)
                .photosToolbarClusterControl()
                .help(context.isFavorite ? Copy.contextMenuUnfavorite : Copy.toolbarFavoriteHelp)
                .accessibilityValue(context.isFavorite ? Copy.a11yPhotoFavorite : Copy.a11yPhotoNotFavorite)
                .accessibilityIdentifier("viewerToolbarFavorite")
            }
            .disabled(!isEnabled)
        }

        PhotosToolbarGroupItem(id: "viewer.inspector") {
            PhotosToolbarCluster {
                Button(action: actions.toggleInspector) {
                    Label(Copy.toolbarInspectorLabel, systemImage: IconNames.infoCircle)
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl(isActive: context.isInspectorPresented)
                .photosToolbarClusterControl()
                .help(Copy.toolbarInspectorHelpPhoto)
                .accessibilityValue(
                    context.isInspectorPresented ? Copy.a11yViewerInspectorShown : Copy.a11yViewerInspectorHidden
                )
                .accessibilityIdentifier("viewerToolbarInspector")
                .disabled(!isEnabled)
            }
        }

        PhotosToolbarGroupItem(id: "viewer.more") {
            PhotosToolbarCluster {
                Menu {
                // Rotation is an edit command rather than a navigation or
                // browsing control. Keep it available without permanently
                // claiming a toolbar slot needed by the Viewer essentials.
                Menu(Copy.viewerToolbarRotateLabel) {
                    Button(action: actions.rotateLeft) {
                        Label(Copy.toolbarRotateLeftLabel, systemImage: "rotate.left")
                    }
                    Button(action: actions.rotateRight) {
                        Label(Copy.toolbarRotateRightLabel, systemImage: "rotate.right")
                    }
                }
                Divider()
                Button(action: actions.toggleSlideshow) {
                    Label(String(localized: "viewerToggleSlideshow", defaultValue: "开始或停止幻灯片"), systemImage: "play.rectangle")
                }
                Divider()
                Button(action: actions.toggleFilmstrip) {
                    Label(
                        context.isFilmstripVisible ? Copy.viewerFilmstripHide : Copy.viewerFilmstripShow,
                        systemImage: "rectangle.bottomthird.inset.filled"
                    )
                }
                Divider()
                Menu(Copy.zoomPopoverTitle) {
                    Button(action: actions.resetZoom) {
                        Label(Copy.zoomPopoverFit, systemImage: "arrow.down.right.and.arrow.up.left")
                    }
                    Button(action: actions.actualSize) {
                        Label(Copy.zoomPopoverActualSize, systemImage: "1.magnifyingglass")
                    }
                }
                Menu(Copy.ratingCategory) {
                    ForEach(1...5, id: \.self) { value in
                        Button {
                            actions.setRating(value)
                        } label: {
                            if value == context.rating {
                                Label(Copy.ratingStars(value), systemImage: "checkmark")
                            } else {
                                Text(Copy.ratingStars(value))
                            }
                        }
                    }
                    Divider()
                    Button {
                        actions.setRating(0)
                    } label: {
                        if context.rating == 0 {
                            Label(Copy.toolbarRatingClear, systemImage: "checkmark")
                        } else {
                            Text(Copy.toolbarRatingClear)
                        }
                    }
                }
                if isTriageSession, !albums.isEmpty {
                    Menu(Copy.triageAddToAlbumAndContinue) {
                        ForEach(albums) { album in
                            Button {
                                actions.addToAlbum(album)
                            } label: {
                                Label(album.name, systemImage: album.icon)
                            }
                        }
                    }
                    .accessibilityIdentifier("viewerToolbarTriageAddToAlbum")
                }
                Button(action: actions.revealInFinder) {
                    Label(Copy.toolbarRevealInFinderLabel, systemImage: IconNames.folder)
                }
                } label: {
                    Label(Copy.toolbarMoreLabel, systemImage: "ellipsis")
                        .photosToolbarSymbol()
                }
                .photosToolbarMenuControl()
                .photosToolbarClusterControl()
                .help(Copy.toolbarMoreLabel)
                .accessibilityIdentifier("viewerToolbarMore")
                .disabled(!isEnabled)
            }
        }
    }

}
