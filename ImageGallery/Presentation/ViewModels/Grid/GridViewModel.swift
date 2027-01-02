//
//  GridViewModel.swift
//  ImageGallery
//
//  Grid business model for selection, visible photos, single-photo actions,
//  batch operations, zoom, sorting, search, and immersive navigation.
//
//  Key constraints:
//    - @MainActor + @Observable + final class (same pattern as ContentViewModel)
//    - Dependencies expose only the cross-domain capabilities grid work needs
//    - settings and undoManager are injected in init (shared with Core)
//    - Toasts leave through Dependencies.Actions; no private feedback channel
//    - Toolbar closures route through model.grid.X() (ContentViewModel pattern)
//
//  Not owned by GridViewModel (stays in ContentViewModel):
//    - sidebarSelection / filterState (Core — which scope is shown)
//    - viewMode / layoutMode / appearanceMode / accentColor (Core — settings mirrors)
//    - configureToolbar / checkStorage / createFolder / serializeSelection (Core — window + lifecycle)
//    - Import flows startImport / handleDrop / importPhotos (Import)
//

import Foundation
import SwiftUI

/// Grid business model — selection, visible photos, batch operations, and single-item operations.
@MainActor
@Observable
final class GridViewModel {
    /// Narrow collaboration boundary supplied by the owning window model.
    @ObservationIgnored var dependencies: Dependencies

    /// Shared settings instance used by Core and Grid.
    @ObservationIgnored let settings: UserSettings

    /// Shared undo manager for reversible grid operations.
    @ObservationIgnored let undoManager: ImageGalleryUndoManager

    /// Window-scoped native layout state; intentionally not persisted or observed.
    @ObservationIgnored let nativeGridLayoutState = NativePhotoGridLayoutState()
    @ObservationIgnored let rotationCoordinator = PhotoRotationCoordinator()

    // MARK: - Collaborators

    /// Batch export progress and background copy task.
    @ObservationIgnored let exportSession = GridExportSession()
    /// Debounced query that drives visible-photo derivation.
    @ObservationIgnored let searchPresenter = GridSearchPresentationCoordinator()
    /// Reused speech synthesizer for the Speak Selection command.
    @ObservationIgnored let speechAnnouncer = GridSpeechAnnouncer()
    /// Per-photo thumbnail reload tokens.
    @ObservationIgnored let thumbnailRefreshTracker = GridThumbnailRefreshTracker()
    /// Debounced scroll anchor publication; created in init with the settings sink.
    @ObservationIgnored let scrollAnchorTracker: GridScrollAnchorTracker

    /// Column count actually rendered by the AppKit grid. The flow layout is
    /// the only source of truth, and it already publishes the resolved count
    /// to the shared layout state — so window-level keyboard navigation can
    /// move by a full row without duplicating the column arithmetic. Falls
    /// back to one column before the first layout pass resolves.
    var gridColumnCount: Int { max(1, nativeGridLayoutState.columnCount ?? 1) }

    // MARK: - Grid business fields

    /// Multi-selection state; derives selectedPhotos and selectionCount.
    var selection = SelectionState() {
        didSet {
            // The active selection is the user's current browsing context.
            // Keep one stable anchor for every presentation (grid, list,
            // and Viewer), including a multi-selection whose anchor
            // is the last clicked photo. Clearing a selection intentionally
            // preserves the last anchor so a filter change does not erase the
            // window's return position.
            if let anchorID = selection.singleSelectedID ?? selection.lastSelectedID {
                scrollAnchorPhotoID = anchorID.uuidString
            }
        }
    }
    /// Library keyboard target, separate from persistent selection.
    var keyboardFocusedPhotoID: UUID? = nil
    /// Search field text; shared by the toolbar and the filtering logic.
    ///
    /// Input is always displayed immediately, but results replace the list after a short pause. This lets a
    /// large library keep the previous thumbnails while typing continuously, without relayout or a brief empty canvas on every keystroke.
    var searchText = "" {
        didSet {
            scheduleSearchPresentation()
        }
    }

    // MARK: - @Query cache

    @ObservationIgnored var allPhotos: [Photo] = []
    @ObservationIgnored let removalTombstones = PhotoRemovalTombstones()
    @ObservationIgnored var folders: [Folder] = []
    @ObservationIgnored var allTags: [Tag] = []
    @ObservationIgnored var metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:]
    @ObservationIgnored var metadataSearchTextByPhotoID: [UUID: String] = [:]
    @ObservationIgnored let photoCache = GridPhotoCache()
    @ObservationIgnored let selectionCache = GridSelectionCache()
    @ObservationIgnored let sidebarEntityCache = GridSidebarEntityCache()
    @ObservationIgnored let albumIndex = GridAlbumIndex()
    @ObservationIgnored let collectionOverviewIndex = GridCollectionOverviewIndex()

    // MARK: - Sidebar derived flags

    // MARK: - Sheet / Dialog state

    /// Batch delete confirmation dialog.
    var showingBatchDeleteConfirm = false
    /// Batch rename sheet.
    var showingBatchRenameSheet = false
    var showingCaptureDateEditor = false
    var captureDateDraft = Date()
    /// Markup (PencilKit annotation) sheet.
    var showingMarkupSheet = false
    /// nil = picker hidden; non-nil = sheet presented with NSSharingServicePicker.
    var sharingURLs: [URL]?
    /// Share request throttle timestamp.
    @ObservationIgnored var lastShareRequestTime: Date?
    /// Smart folder creation sheet.
    var showingNewSmartFolderSheet = false
    /// Captures the current filter when the sheet opens so toolbar filter edits made afterward do not affect the preview.
    var pendingSmartFolderFilter: FilterState? = nil
    /// Empty Trash confirmation dialog.
    var showingEmptyTrashConfirm = false
    /// Permanent deletion is irreversible, including when it originates from
    /// the Viewer. Keep its confirmation separate from the reversible
    /// move-to-trash confirmation.
    var showingPermanentDeleteConfirm = false
    /// Photo IDs currently being permanently deleted. This keeps an async
    /// purge from being launched twice while its file transaction is staged.
    @ObservationIgnored var permanentDeletionInFlightIDs: Set<UUID> = []
    var duplicateCleanupInFlight = false
    /// New folder alert.
    var showingNewFolderAlert = false
    var newFolderName = ""
    var newFolderParentID: UUID? = nil
    var showingRenameFolderAlert = false
    var renameFolderName = ""
    var renameFolderID: UUID?
    /// Photos-style sidebar tag creation alert.
    var showingNewTagAlert = false
    var newTagName = ""
    var showingRenameTagAlert = false
    var renameTagName = ""
    var renameTagID: UUID?
    /// Smart-folder rename alert, mirroring the native album/tag rename flow.
    var showingRenameSmartFolderAlert = false
    var renameSmartFolderName = ""
    var renameSmartFolderID: UUID?
    /// Immersive photo state; the UUID works as a NavigationStack path element.
    @ObservationIgnored var viewerReturnSelection: SelectionState?
    var immersivePhotoID: UUID? = nil {
        didSet {
            if immersivePhotoID == nil {
                viewerReturnSelection = nil
                photoCache.viewerSequence = nil
            }
        }
    }
    /// The sequence currently used by Viewer navigation follows the visible
    /// collection order, so browsing remains consistent across grid and list.
    /// Web links open externally. Images, audio, video and documents share navigation.
    var immersivePhotos: [Photo] {
        let visible = visiblePhotos
        if let sequence = photoCache.viewerSequence { return sequence }
        let sequence = Self.viewerSequence(from: visible)
        if immersivePhotoID != nil { photoCache.viewerSequence = sequence }
        return sequence
    }

    // Reading a SwiftData URL can create temporary Foundation objects. Drain
    // them in batches before the viewer starts decoding its first preview.
    static func viewerSequence(from visible: [Photo]) -> [Photo] {
        var links = IndexSet()
        for start in stride(from: 0, to: visible.count, by: 512) {
            autoreleasepool {
                for index in start..<min(start + 512, visible.count)
                where !LibraryMediaKind.isRenderableInViewer(visible[index].fileURL) {
                    links.insert(index)
                }
            }
        }
        guard !links.isEmpty else { return visible }
        var sequence = visible
        sequence.remove(atOffsets: links)
        return sequence
    }

    /// Derives the current immersive photo from immersivePhotoID and the current viewer order.
    var immersivePhoto: Photo? {
        guard let id = immersivePhotoID else { return nil }
        return visiblePhotos.first { $0.id == id && LibraryMediaKind.isRenderableInViewer($0.fileURL) }
    }
    /// Position of the current immersive photo within the current viewer order.
    var immersiveIndex: Int {
        guard let id = immersivePhotoID else { return 0 }
        return immersivePhotos.firstIndex(where: { $0.id == id }) ?? 0
    }

    /// Recent search terms used for search suggestions.
    var recentSearches: [String] = []
    /// Monotonically increases whenever photo metadata that affects filtering,
    /// sorting, selection, or sidebar statistics changes.  SwiftData model
    /// instances have reference identity, so an array equality check alone
    /// cannot reliably detect an in-place metadata edit.
    var photoDataRevision: UInt = 0

    // MARK: - Selection derivation

    // MARK: - Status bar / detail panel data

    // MARK: - Init

    /// GridViewModel init with shared settings and undo manager instances.
    init(
        settings: UserSettings,
        undoManager: ImageGalleryUndoManager,
        dependencies: Dependencies = .disconnected
    ) {
        self.settings = settings
        self.undoManager = undoManager
        self.dependencies = dependencies
        self.scrollAnchorTracker = GridScrollAnchorTracker { value in
            settings.scrollAnchorPhotoID = value
        }
    }

    func metadata(for photo: Photo) -> PhotoMetadataSnapshot? {
        metadataByPhotoID[photo.id]
    }

    func captureDate(for photo: Photo) -> Date {
        metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
    }

}
