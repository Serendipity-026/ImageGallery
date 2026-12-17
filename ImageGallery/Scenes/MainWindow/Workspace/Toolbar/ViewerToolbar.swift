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
    /// Documents render in an embedded Quick Look preview: zoom and rotation
    /// have no meaning and their groups are hidden.
    let isDocument: Bool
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
    @State private var lastPointerZoomInteraction = Date.distantPast
    @State private var ringHideTask: Task<Void, Never>?

    var body: some CustomizableToolbarContent {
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

        if !context.isDocument {
        PhotosToolbarGroupItem(id: "viewer.zoom") {
            PhotosToolbarCluster {
                Button(action: actions.zoomOut) {
                    Label(Copy.zoomPopoverZoomOut, systemImage: "minus")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.zoomPopoverZoomOut)
                .accessibilityLabel(Copy.zoomPopoverZoomOut)
                .accessibilityIdentifier("viewerToolbarZoomOut")
                .disabled(zoomScale <= Double(ZoomController.minScale))

                ChromeSlider(
                    value: zoomScale,
                    range: Double(ZoomController.minScale)...Double(ZoomController.maxScale),
                    step: 0.05,
                    width: ToolbarIconStyle.zoomSliderWidth,
                    accessibilityLabel: Copy.zoomPopoverTitle,
                    accessibilityValue: "\(Int((zoomScale * 100).rounded()))%",
                    accessibilityIdentifier: "viewerToolbarZoomSlider",
                    help: Copy.toolbarZoomHelp,
                    drawsFocusRing: false,
                    keyboardFocus: $zoomKeyboardFocusVisible
                ) {
                    lastPointerZoomInteraction = Date()
                    zoomKeyboardFocusVisible = false
                    onZoomScaleChange($0)
                }
                .disabled(!isEnabled)

                Button(action: actions.zoomIn) {
                    Label(Copy.zoomPopoverZoomIn, systemImage: "plus")
                        .photosToolbarSymbol()
                }
                .photosToolbarButtonControl()
                .photosToolbarClusterControl()
                .help(Copy.zoomPopoverZoomIn)
                .accessibilityLabel(Copy.zoomPopoverZoomIn)
                .accessibilityIdentifier("viewerToolbarZoomIn")
                .disabled(zoomScale >= Double(ZoomController.maxScale))
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        // Any pointer press inside the cluster suppresses the
                        // keyboard ring, including clicks on − and ＋.
                        lastPointerZoomInteraction = Date()
                        zoomKeyboardFocusVisible = false
                    }
            )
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
            .help(Copy.toolbarZoomHelp)
            .disabled(!isEnabled)
            .onChange(of: zoomScale) { _, _ in
                // A pointer drag owns its own feedback and never shows the
                // cluster ring. Menu/keyboard zoom does, briefly.
                guard Date().timeIntervalSince(lastPointerZoomInteraction) > 0.25 else { return }
                zoomKeyboardFocusVisible = true
                ringHideTask?.cancel()
                ringHideTask = Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    guard !Task.isCancelled else { return }
                    zoomKeyboardFocusVisible = false
                }
            }
            .onDisappear {
                ringHideTask?.cancel()
                ringHideTask = nil
            }
        }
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
                if !context.isDocument {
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
                        Label(Copy.viewerToggleSlideshow, systemImage: "play.rectangle")
                    }
                    Divider()
                }
                if PhotoViewerFilmstripAvailability.isEnabled {
                    Button(action: actions.toggleFilmstrip) {
                        Label(
                            context.isFilmstripVisible ? Copy.viewerFilmstripHide : Copy.viewerFilmstripShow,
                            systemImage: "rectangle.bottomthird.inset.filled"
                        )
                    }
                    Divider()
                }
                if !context.isDocument {
                    Menu(Copy.zoomPopoverTitle) {
                        Button(action: actions.resetZoom) {
                            Label(Copy.zoomPopoverFit, systemImage: "arrow.down.right.and.arrow.up.left")
                        }
                        Button(action: actions.actualSize) {
                            Label(Copy.zoomPopoverActualSize, systemImage: "1.magnifyingglass")
                        }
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
