import SwiftUI

struct ViewerToolbarActions {
    let dismiss: () -> Void
    let share: () -> Void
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
    let rating: Int
    let isInspectorPresented: Bool
    let isFilmstripVisible: Bool
    let mediaKind: LibraryMediaKind?
}

/// Viewer-specific window toolbar. Its controls target PhotoDetailView through
/// the same command tokens used by menu and focused-command routing.
struct ViewerToolbar: CustomizableToolbarContent {
    let actions: ViewerToolbarActions
    let context: ViewerToolbarContext
    let isEnabled: Bool
    let albums: [Folder]
    let isTriageSession: Bool
    /// Current viewer zoom (1×–8×), mirrored from PhotoDetailViewModel.
    var zoomScale: Double = 1
    var onZoomScaleChange: (Double) -> Void = { _ in }

    /// Keyboard focus for the whole zoom cluster. Mouse dragging never turns
    /// this on; arrow keys or Tab do, so the ring can wrap −, slider and ＋.
    @State private var zoomKeyboardFocusVisible = false
    var body: some CustomizableToolbarContent {
        PhotosToolbarGroupItem(id: "viewer.back", placement: .navigation) {
            PhotosToolbarCluster {
                Button(action: actions.dismiss) {
                    Label(Copy.Accessibility.viewerToolbarBackLabel, systemImage: "chevron.backward")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .help(Copy.Accessibility.viewerToolbarBackLabel)
                .accessibilityIdentifier("viewerToolbarBack")
            }
        }

        if context.mediaKind == .image {
        PhotosToolbarGroupItem(id: "viewer.zoom") {
            PhotosToolbarCluster {
                Button(action: actions.zoomOut) {
                    Label(Copy.Accessibility.zoomPopoverZoomOut, systemImage: "minus")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .help(Copy.Accessibility.zoomPopoverZoomOut)
                .accessibilityLabel(Copy.Accessibility.zoomPopoverZoomOut)
                .accessibilityIdentifier("viewerToolbarZoomOut")
                .disabled(zoomScale <= Double(ZoomController.minScale))

                ChromeSlider(
                    value: Binding(get: { zoomScale }, set: { onZoomScaleChange($0) }),
                    range: Double(ZoomController.minScale)...Double(ZoomController.maxScale),
                    step: 0.05,
                    width: ToolbarIconStyle.zoomSliderWidth,
                    accessibilityLabel: Copy.Accessibility.zoomPopoverTitle,
                    accessibilityValue: "\(Int((zoomScale * 100).rounded()))%",
                    accessibilityIdentifier: "viewerToolbarZoomSlider",
                    help: Copy.Accessibility.toolbarZoomHelp,
                    keyboardFocus: $zoomKeyboardFocusVisible
                )
                .disabled(!isEnabled)

                Button(action: actions.zoomIn) {
                    Label(Copy.Accessibility.zoomPopoverZoomIn, systemImage: "plus")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .help(Copy.Accessibility.zoomPopoverZoomIn)
                .accessibilityLabel(Copy.Accessibility.zoomPopoverZoomIn)
                .accessibilityIdentifier("viewerToolbarZoomIn")
                .disabled(zoomScale >= Double(ZoomController.maxScale))
            }
            .overlay {
                if zoomKeyboardFocusVisible {
                    // The ring belongs to the whole zoom cluster: mouse drags
                    // hide it, keyboard focus reveals it around −, slider, ＋.
                    RoundedRectangle(cornerRadius: Radius.sm + Spacing.xs)
                        .stroke(InkPalette.link, lineWidth: 2)
                        .padding(-Spacing.xs)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .help(Copy.Accessibility.toolbarZoomHelp)
            .disabled(!isEnabled)
            .onDisappear { zoomKeyboardFocusVisible = false }
        }
        }

        PhotosToolbarGroupItem(id: "viewer.primaryActions") {
            PhotosToolbarCluster {
                Button(action: actions.share) {
                    Label(Copy.Accessibility.toolbarShareLabel, systemImage: "square.and.arrow.up")
                        .photosToolbarSymbol(opticalScale: ToolbarIconStyle.OpticalScale.share)
                }
                .photosToolbarButtonControl()
                .help(Copy.Accessibility.toolbarShareHelp)
                .accessibilityIdentifier("viewerToolbarShare")

            }
            .disabled(!isEnabled)
        }

        PhotosToolbarGroupItem(id: "viewer.inspector") {
            PhotosToolbarCluster {
                Button(action: actions.toggleInspector) {
                    Label(Copy.Accessibility.toolbarInspectorLabel, systemImage: IconNames.infoCircle)
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl(isActive: context.isInspectorPresented)
                .activeToolMark(context.isInspectorPresented)
                .accessibilityAddTraits(context.isInspectorPresented ? .isSelected : [])
                .help(Copy.Accessibility.toolbarInspectorHelpPhoto)
                .accessibilityValue(
                    context.isInspectorPresented ? Copy.Accessibility.a11yViewerInspectorShown : Copy.Accessibility.a11yViewerInspectorHidden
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
                if context.mediaKind == .image {
                    Menu(Copy.Accessibility.viewerToolbarRotateLabel) {
                        Button(action: actions.rotateLeft) {
                            Label(Copy.Accessibility.toolbarRotateLeftLabel, systemImage: "rotate.left")
                        }
                        Button(action: actions.rotateRight) {
                            Label(Copy.Accessibility.toolbarRotateRightLabel, systemImage: "rotate.right")
                        }
                    }
                    Divider()
                    Button(action: actions.toggleSlideshow) {
                        Label(Copy.Navigation.viewerToggleSlideshow, systemImage: "play.rectangle")
                    }
                    Divider()
                }
                if PhotoViewerFilmstripAvailability.isEnabled {
                    Button(action: actions.toggleFilmstrip) {
                        Label(
                            context.isFilmstripVisible ? Copy.Accessibility.viewerFilmstripHide : Copy.Accessibility.viewerFilmstripShow,
                            systemImage: "rectangle.bottomthird.inset.filled"
                        )
                    }
                    Divider()
                }
                if context.mediaKind == .image {
                    Menu(Copy.Accessibility.zoomPopoverTitle) {
                        Button(action: actions.resetZoom) {
                            Label(Copy.Accessibility.zoomPopoverFit, systemImage: IconNames.fitWindow)
                        }
                        Button(action: actions.actualSize) {
                            Label(Copy.Accessibility.zoomPopoverActualSize, systemImage: "1.magnifyingglass")
                        }
                    }
                    .accessibilityIdentifier("viewerImageZoomMenu")
                }
                Menu(Copy.Navigation.ratingCategory) {
                    PhotoRatingMenuOptions(current: context.rating, onSet: actions.setRating)
                }
                if isTriageSession, !albums.isEmpty {
                    Menu(Copy.Navigation.triageAddToAlbumAndContinue) {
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
                    Label(Copy.Accessibility.toolbarRevealInFinderLabel, systemImage: IconNames.folder)
                }
                } label: {
                    Label(Copy.Accessibility.toolbarMoreLabel, systemImage: "ellipsis")
                        .photosToolbarSymbol()
                }
                .photosToolbarMenuControl()
                .help(Copy.Accessibility.toolbarMoreLabel)
                .accessibilityIdentifier("viewerToolbarMore")
                .disabled(!isEnabled)
            }
        }
    }

}
