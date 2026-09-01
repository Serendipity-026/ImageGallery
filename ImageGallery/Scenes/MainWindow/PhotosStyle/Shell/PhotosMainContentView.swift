import SwiftUI

struct PhotosMainContentView: View {
    @Bindable var model: ContentViewModel
    let mode: MainWindowMode
    let gridLayoutState: NativePhotoGridLayoutState
    @Binding var isDropTargeted: Bool

    @Binding var photoDetailCommands: PhotoDetailCommandTokens
    @Binding var isViewerInspectorPresented: Bool
    let onDrop: ([NSItemProvider]) -> Bool
    let onPhotoDoubleTap: (Photo) -> Void

    @SceneStorage("triageWorkspace.baselineCount") private var triageBaselineCount = 0
    @SceneStorage("triageWorkspace.resumePhotoID") private var triageResumePhotoID: String?

    var body: some View {
        let isViewerPresented = mode.contentMode == .viewer
        VStack(spacing: 0) {
            if !isViewerPresented {
                contextualWorkspaceBars
            }

            ZStack {
                // Keep the native collection/list instance mounted while Viewer is
                // presented. Recreating NSCollectionView on dismissal first drew
                // its default offset and then scrolled the selected item into view,
                // which caused both the flash and the apparent thumbnail jump.
                contentModeView
                    .allowsHitTesting(!isViewerPresented)
                    .accessibilityHidden(isViewerPresented)

                if isLibraryEmptyStatePresented {
                    libraryEmptyState
                        .zIndex(1)
                }

                if isViewerPresented {
                    immersivePhotoStack
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Surface.viewerCanvas)
                        .zIndex(1)
                }
            }
        }
        .background {
            if isViewerPresented {
                Surface.viewerCanvas
            }
        }
        .onAppear(perform: synchronizeTriageSession)
        .onChange(of: model.sidebarSelection) { _, _ in
            synchronizeTriageSession()
        }
        .onChange(of: model.grid.visiblePhotos.count) { _, _ in
            synchronizeTriageSession()
        }
    }

    private var immersivePhotoStack: some View {
        ImmersivePhotoStackWrapper(
            immersiveBinding: Binding(get: { model.grid.immersivePhotoID }, set: { model.grid.immersivePhotoID = $0 }),
            snapshot: model.grid.visiblePhotos,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            albumNamesByPhotoID: model.grid.albumNamesByPhotoID,
            albums: model.grid.folders,
            albumIDsByPhotoID: model.grid.albumIDsByPhotoID,
            tags: model.grid.allTags,
            commandTokens: photoDetailCommands,
            isInspectorPresented: $isViewerInspectorPresented,
            onDismiss: { model.grid.exitImmersive() },
            onPrevious: { model.grid.goPrev() },
            onNext: { model.grid.goNext() },
            onDelete: { photo in
                model.immersiveDelete(photo: photo)
                model.grid.exitImmersive()
            },
            onError: { message in model.showToast(message, type: .error) },
            onFavorite: { photo in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchToggleFavorite()
            },
            onRating: { photo, rating in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                model.grid.batchSetRating(rating)
            },
            onUpdateNote: { photo, note in
                model.grid.updateNote(for: photo, to: note)
            },
            onUpdateCaptureDate: { photo, date in
                model.grid.updateCaptureDate(for: photo, to: date)
            },
            onSetTagMembership: { photo, tag, shouldContain in
                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                _ = model.grid.batchSetTagMembership(tag, shouldContain: shouldContain)
            },
            onSetAlbumMembership: { photo, album, shouldContain in
                model.grid.setAlbumMembership(for: [photo], album: album, shouldBelong: shouldContain)
            }
        )
    }

    @ViewBuilder
    private var contentModeView: some View {
        if model.grid.filterDuplicates {
            DuplicateReviewView(model: model)
        } else {
            switch model.viewMode {
            case .grid:
                gridView
            case .list:
                listOrTimelineView(kind: .list)
            case .timeline:
                listOrTimelineView(kind: .timeline)
            @unknown default:
                gridView
            }
        }
    }

    @ViewBuilder
    private var contextualWorkspaceBars: some View {
        if model.sidebarSelection == .unfiled {
            let remaining = model.grid.visiblePhotos.count
            let total = max(triageBaselineCount, remaining)
            TriageWorkspaceHeader(
                completed: max(0, total - remaining),
                total: total,
                remaining: remaining,
                onContinue: continueTriageSession
            )
        }

        if model.filterState.isActive {
            ActiveFiltersBar(
                filterState: Binding(
                    get: { model.filterState },
                    set: { model.setFilterState($0) }
                ),
                folders: model.grid.folders,
                tags: model.grid.allTags
            )
        }

    }

    private var gridView: some View {
        let photos = model.grid.visiblePhotos
        let toolbarActions = NativePhotosToolbarActions.make(for: model)
        return ZStack {
            NativePhotosCollectionGrid(
                    layoutState: gridLayoutState,
                    photos: photos,
                    selection: Binding(
                        get: { model.grid.selection },
                        set: {
                            model.grid.keyboardFocusedPhotoID = nil
                            model.grid.selection = $0
                        }
                    ),
                    thumbnailSize: model.grid.thumbnailSize,
                    spacing: model.settings.thumbnailSpacing,
                    cornerRadius: model.settings.thumbnailCornerRadius,
                    showFilename: model.settings.showFilename,
                    showRatingBadge: model.settings.showFavoriteBadge,
                    thumbnailCacheQuality: ThumbnailCacheQuality(rawValue: model.settings.thumbnailCacheQuality) ?? .defaultValue,
                    thumbnailRefreshTokens: model.grid.thumbnailRefreshTokens,
                    thumbnailRefreshRevision: model.grid.thumbnailRefreshRevision,
                    visiblePhotosRevision: model.grid.visiblePhotosRevision,
                    unavailablePhotoIDs: model.unavailablePhotoIDs,
                    keyboardFocusedPhotoID: model.grid.keyboardFocusedPhotoID,
                    scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
                    onKeyboardFocusChange: { model.grid.keyboardFocusedPhotoID = $0 },
                    isDropTargeted: $isDropTargeted,
                    onDrop: onDrop,
                    onDoubleTap: { photo in
                        if model.sidebarSelection == .unfiled {
                            triageResumePhotoID = photo.id.uuidString
                        }
                        onPhotoDoubleTap(photo)
                    },
                    contextMenuActions: NativePhotoContextMenuActions(
                        albums: model.grid.folders.map { album in
                            let selected = model.grid.selectedPhotosInVisible
                            let memberCount = selected.lazy.filter {
                                model.grid.albumIDsByPhotoID[$0.id]?.contains(album.id) == true
                            }.count
                            let state: NativePhotoContextMenuAlbum.MembershipState =
                                memberCount == 0 ? .none : (memberCount == selected.count ? .all : .some)
                            return NativePhotoContextMenuAlbum(
                                id: album.id,
                                name: album.name,
                                iconName: album.icon,
                                membershipState: state
                            )
                        },
                        prepareSelection: { photo in
                            if !model.grid.selection.selectedIDs.contains(photo.id) {
                                model.grid.selection = model.grid.selection.selectingSingle(photo.id)
                            }
                        },
                        isSelectionFavorited: {
                            let selected = model.grid.selectedPhotosInVisible
                            return !selected.isEmpty && selected.allSatisfy(\.isFavoriteComputed)
                        },
                        commonSelectionRating: {
                            let ratings = Set(model.grid.selectedPhotosInVisible.map(\.rating))
                            return ratings.count == 1 ? ratings.first : nil
                        },
                        favoriteSelection: toolbarActions.favoriteSelection,
                        setSelectionRating: toolbarActions.setSelectionRating,
                        rotateSelectionLeft: toolbarActions.rotateSelectionLeft,
                        rotateSelectionRight: toolbarActions.rotateSelectionRight,
                        shareSelection: toolbarActions.shareSelection,
                        setSelectionAlbumMembership: { folderID, shouldBelong in
                            guard let folder = model.grid.folders.first(where: { $0.id == folderID }) else {
                                return
                            }
                            if shouldBelong {
                                model.grid.batchAdd(to: folder)
                            } else {
                                model.grid.batchRemove(from: folder)
                            }
                        },
                        adjustCaptureDate: {
                            model.grid.presentCaptureDateEditor()
                        },
                        showInfo: { photo in
                            if model.grid.selectedPhotosInVisible.count > 1 {
                                photoDetailCommands.openBatchInspector += 1
                            } else {
                                model.grid.enterImmersive(photo)
                                photoDetailCommands.toggleInspector += 1
                            }
                        },
                        revealSelectionInFinder: toolbarActions.revealSelectionInFinder,
                        deleteSelection: toolbarActions.deleteSelection
                    ),
                    onRelink: { photo in
                        model.relinkUnavailablePhoto(photo)
                    }
            )

        }
    }

    private var isLibraryEmptyStatePresented: Bool {
        !model.grid.filterDuplicates
            && !isViewerPresented
            && model.grid.visiblePhotos.isEmpty
    }

    private var isViewerPresented: Bool {
        mode.contentMode == .viewer
    }

    private var libraryEmptyState: some View {
        let presentation = LibraryEmptyStateResolver.resolve(
            isRecycleBin: mode == .recycleBin,
            searchText: model.grid.searchText,
            hasActiveFilters: model.filterState.isActive,
            sidebarSelection: model.sidebarSelection,
            folderName: model.grid.currentFolder?.name,
            tagName: model.grid.currentTag?.name,
            trashRetentionDays: model.settings.trashRetentionDays
        )
        return EmptyStateView(
            icon: presentation.icon,
            title: presentation.title,
            subtitle: presentation.subtitle,
            style: .neutral,
            primaryAction: emptyStateAction(for: presentation.action),
            useNativeStyle: true
        )
        .accessibilityIdentifier("libraryEmptyState")
    }

    private func emptyStateAction(for action: LibraryEmptyStateAction?) -> EmptyStateView.Action? {
        guard let action else { return nil }
        switch action {
        case .importPhotos:
            return .init(label: Copy.importAction, systemImage: IconNames.squareAndArrowDown) {
                model.importVM.startImport()
            }
        case .clearSearch:
            return .init(label: Copy.clearSearch, systemImage: IconNames.xmarkCircle) {
                model.grid.searchText = ""
            }
        case .clearFilters:
            return .init(label: Copy.activeFiltersClear, systemImage: IconNames.xmarkCircle) {
                model.setFilterState(.empty)
            }
        case .showAll:
            return .init(label: Copy.viewAll, systemImage: IconNames.photoOnRectangleAngled) {
                model.grid.resetFilters()
            }
        }
    }

    private func listOrTimelineView(kind: PhotoListOrTimelineKind) -> some View {
        PhotoListOrTimelinePane(
            selection: Binding(get: { model.grid.selection }, set: { model.grid.selection = $0 }),
            searchText: model.grid.searchText,
            photos: model.grid.visiblePhotos,
            metadataByPhotoID: model.grid.metadataByPhotoID,
            kind: kind,
            scrollAnchorPhotoID: model.grid.scrollAnchorPhotoID,
            onTap: { model.grid.handleTap($0) },
            onDoubleTap: { photo in
                if model.sidebarSelection == .unfiled {
                    triageResumePhotoID = photo.id.uuidString
                }
                onPhotoDoubleTap(photo)
            }
        )
    }

    private func synchronizeTriageSession() {
        guard model.sidebarSelection == .unfiled else { return }
        let remaining = model.grid.visiblePhotos.count
        if triageBaselineCount == 0 || remaining > triageBaselineCount {
            triageBaselineCount = remaining
        }
        if let resumeID = triageResumePhotoID.flatMap(UUID.init(uuidString:)),
           model.grid.visiblePhotos.contains(where: { $0.id == resumeID }) {
            return
        }
        triageResumePhotoID = model.grid.visiblePhotos.first?.id.uuidString
    }

    private func continueTriageSession() {
        let photos = model.grid.visiblePhotos
        guard !photos.isEmpty else { return }
        let selectedID = model.grid.selection.selectedIDs.first
        let resumeID = triageResumePhotoID.flatMap(UUID.init(uuidString:))
        let photo = photos.first(where: { $0.id == selectedID })
            ?? photos.first(where: { $0.id == resumeID })
            ?? photos.first
        guard let photo else { return }
        triageResumePhotoID = photo.id.uuidString
        model.grid.enterImmersive(photo)
    }
}
