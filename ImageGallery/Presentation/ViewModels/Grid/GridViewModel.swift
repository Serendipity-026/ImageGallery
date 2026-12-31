//
//  GridViewModel.swift
//  ImageGallery
//
//  Grid business model for selection, visible photos, single-photo actions,
//  batch operations, zoom, sorting, search, and immersive navigation.
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel)
//    - Dependencies 只暴露网格业务所需的跨域能力
//    - settings/undoManager 由 init 注入 (同实例, Core + Grid 共享)
//    - Toast 通过 Dependencies.Actions 输出，不维护独立反馈通道
//    - toolbar 闭包走 model.grid.X() (跟 ContentViewModel 同 pattern)
//
//  不在 GridViewModel (留在 ContentViewModel):
//    - sidebarSelection / filterState (Core — 决定"显示什么 scope")
//    - viewMode / layoutMode / appearanceMode / accentColor (Core — settings 镜像)
//    - configureToolbar / checkStorage / createFolder / serializeSelection (Core — window + lifecycle)
//    - 导入业务 startImport / handleDrop / importPhotos (Import)
//

import Foundation
import SwiftUI
import SwiftData
import AVFoundation
import os
import ImageIO
import UniformTypeIdentifiers  // copyToPasteboard NSPasteboard UTI

/// Grid 业务模型 — 选择、可见照片、批量操作和单张操作。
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
    @ObservationIgnored var searchPresentationTask: Task<Void, Never>?
    @ObservationIgnored let rotationCoordinator = PhotoRotationCoordinator()

    /// Column count actually rendered by the AppKit grid. The flow layout is
    /// the only source of truth, and it already publishes the resolved count
    /// to the shared layout state — so window-level keyboard navigation can
    /// move by a full row without duplicating the column arithmetic. Falls
    /// back to one column before the first layout pass resolves.
    var gridColumnCount: Int { max(1, nativeGridLayoutState.columnCount ?? 1) }

    // MARK: - Grid 业务字段

    /// 多选状态；派生 selectedPhotos / selectionCount。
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
    /// 批量导出进行中的进度；非 nil 时主窗口展示导出进度 banner。
    var exportProgress: ExportProgress? = nil
    /// 当前导出任务；用于取消，不参与观察。
    @ObservationIgnored var exportTask: Task<Void, Never>? = nil
    /// Library keyboard target, separate from persistent selection.
    var keyboardFocusedPhotoID: UUID? = nil
    /// 搜索框文本；toolbar 和过滤逻辑共同使用。
    ///
    /// 输入本身始终即时显示，但结果会在短暂停顿后再替换。这样大图库连续
    /// 输入时可以保留上一组缩略图，避免每次按键都让画布重新排版或短暂清空。
    var searchText = "" {
        didSet {
            scheduleSearchPresentation()
        }
    }

    /// 当前真正用于派生照片列表的查询。它有意落后于输入框中的文本。
    var presentedSearchText = ""

    // MARK: - @Query 缓存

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

    var albumMemberships: [PhotoAlbumMembershipSnapshot] {
        get { albumIndex.memberships }
        set { albumIndex.memberships = newValue }
    }
    var albumIDsByPhotoID: [UUID: Set<UUID>] {
        get { albumIndex.albumIDsByPhotoID }
        set { albumIndex.albumIDsByPhotoID = newValue }
    }
    var photoIDsByAlbumID: [UUID: Set<UUID>] {
        get { albumIndex.photoIDsByAlbumID }
        set { albumIndex.photoIDsByAlbumID = newValue }
    }
    var albumNamesByPhotoID: [UUID: [String]] {
        get { albumIndex.albumNamesByPhotoID }
        set { albumIndex.albumNamesByPhotoID = newValue }
    }
    var smartFoldersCache: [SmartFolder] {
        get { sidebarEntityCache.smartFolders }
        set { sidebarEntityCache.smartFolders = newValue }
    }

    // MARK: - Sidebar 派生 flag


    // MARK: - Sheet / Dialog 状态

    /// 批量删除确认 dialog。
    var showingBatchDeleteConfirm = false
    /// 批量重命名 sheet。
    var showingBatchRenameSheet = false
    var showingCaptureDateEditor = false
    var captureDateDraft = Date()
    /// Markup (PencilKit 标注) sheet。
    var showingMarkupSheet = false
    /// nil = picker hidden, 非空 = sheet 显示并弹 NSSharingServicePicker。
    var sharingURLs: [URL]?
    /// Share request throttle timestamp.
    @ObservationIgnored var lastShareRequestTime: Date?
    /// Stable AVSpeechSynthesizer instance reused across speak() calls.
    @ObservationIgnored let speechSynthesizer = AVSpeechSynthesizer()
    /// 智能文件夹创建 sheet。
    var showingNewSmartFolderSheet = false
    /// sheet 打开时快照当前 filter，避免打开后 toolbar filter 改动干扰预览。
    var pendingSmartFolderFilter: FilterState? = nil
    /// 清空回收站确认 dialog。
    var showingEmptyTrashConfirm = false
    /// Permanent deletion is irreversible, including when it originates from
    /// the Viewer. Keep its confirmation separate from the reversible
    /// move-to-trash confirmation.
    var showingPermanentDeleteConfirm = false
    /// Photo IDs currently being permanently deleted. This keeps an async
    /// purge from being launched twice while its file transaction is staged.
    @ObservationIgnored var permanentDeletionInFlightIDs: Set<UUID> = []
    var duplicateCleanupInFlight = false
    /// 新建文件夹 alert。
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
    /// 沉浸式大图状态；UUID 可作为 NavigationStack path element。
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

    /// 从 immersivePhotoID + 当前查看器顺序派生当前沉浸式照片。
    var immersivePhoto: Photo? {
        guard let id = immersivePhotoID else { return nil }
        return visiblePhotos.first { $0.id == id && LibraryMediaKind.isRenderableInViewer($0.fileURL) }
    }
    /// 当前沉浸式照片在当前查看器顺序中的位置。
    var immersiveIndex: Int {
        guard let id = immersivePhotoID else { return 0 }
        return immersivePhotos.firstIndex(where: { $0.id == id }) ?? 0
    }
    // Keep the live position available to navigation immediately. Only the
    // published value invalidates SwiftUI and writes window restoration state.
    @ObservationIgnored private(set) var pendingGridAnchor: String?
    @ObservationIgnored private var anchorPublication: Task<Void, Never>?
    private(set) var publishedScrollAnchor: String?
    var scrollAnchorPhotoID: String? {
        get {
            let published = publishedScrollAnchor
            return pendingGridAnchor ?? published
        }
        set {
            anchorPublication?.cancel()
            anchorPublication = nil
            pendingGridAnchor = nil
            publishedScrollAnchor = newValue
            settings.scrollAnchorPhotoID = newValue
        }
    }

    func recordGridScroll(_ id: UUID) {
        pendingGridAnchor = id.uuidString
        guard anchorPublication == nil else { return }
        anchorPublication = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            self?.publishGridScroll()
        }
    }

    func publishGridScroll() {
        guard let pendingGridAnchor else { return }
        scrollAnchorPhotoID = pendingGridAnchor
    }

    /// 搜索自动建议用的最近搜索词。
    var recentSearches: [String] = []
    /// selectedPhotosInVisible cache。
    var cachedSelectedInVisible: [Photo] {
        get { selectionCache.selectedInVisible }
        set { selectionCache.selectedInVisible = newValue }
    }
    var cachedSelectedInVisibleKey: Int {
        get { selectionCache.selectedInVisibleKey }
        set { selectionCache.selectedInVisibleKey = newValue }
    }
    var selectedInVisibleCacheValid: Bool {
        get { selectionCache.isSelectedInVisibleValid }
        set { selectionCache.isSelectedInVisibleValid = newValue }
    }
    /// libraryStats cache，避免 SidebarView body 重渲时重复计算。
    var cachedLibraryStats: PhotoStatsSnapshot? {
        get { photoCache.libraryStats }
        set { photoCache.libraryStats = newValue }
    }
    var libraryStatsCacheKey: Int {
        get { photoCache.libraryStatsKey }
        set { photoCache.libraryStatsKey = newValue }
    }
    /// Duplicate-review cache. Its lifetime follows `photoDataRevision`, so
    /// file changes, imports, restores, and metadata updates all refresh it
    /// through the existing invalidation path.
    var cachedDuplicateGroups: [[Photo]] {
        get { photoCache.duplicateGroups }
        set { photoCache.duplicateGroups = newValue }
    }
    var duplicateGroupsCacheKey: Int {
        get { photoCache.duplicateGroupsKey }
        set { photoCache.duplicateGroupsKey = newValue }
    }
    var duplicateGroupsCacheValid: Bool {
        get { photoCache.isDuplicateGroupsValid }
        set { photoCache.isDuplicateGroupsValid = newValue }
    }
    /// visiblePhotos cache。
    var cachedVisiblePhotos: [Photo] {
        get { photoCache.visiblePhotos }
        set { photoCache.visiblePhotos = newValue }
    }
    var cachedVisibleKey: Int {
        get { photoCache.visibleKey }
        set { photoCache.visibleKey = newValue }
    }
    var visibleCacheValid: Bool {
        get { photoCache.isVisibleValid }
        set { photoCache.isVisibleValid = newValue }
    }
    /// Changes only when the filtered/sorted grid snapshot is recomputed.
    /// The grid uses it to refresh its non-observable prefetch configuration.
    var visiblePhotosRevision: UInt {
        get { photoCache.visibleRevision }
        set { photoCache.visibleRevision = newValue }
    }

    /// Monotonically increases whenever photo metadata that affects filtering,
    /// sorting, selection, or sidebar statistics changes.  SwiftData model
    /// instances have reference identity, so an array equality check alone
    /// cannot reliably detect an in-place metadata edit.
    var photoDataRevision: UInt = 0

    /// Per-photo reload tokens keep a rotation from restarting thumbnail tasks
    /// for every visible cell while still replacing the edited image promptly.
    var thumbnailRefreshTokens: [UUID: UInt] = [:]
    /// A compact observable revision for container update identities. The
    /// per-photo dictionary remains the leaf-cell reload key.
    var thumbnailRefreshRevision: UInt = 0

    /// resolvedSingle cache；singleSelectedPhoto/currentIndex/canPrev/canNext 使用。
    var cachedResolvedSingle: (photo: Photo, visibleIndex: Int)? {
        get { selectionCache.resolvedSingle }
        set { selectionCache.resolvedSingle = newValue }
    }
    var cachedResolvedSingleKey: Int {
        get { selectionCache.resolvedSingleKey }
        set { selectionCache.resolvedSingleKey = newValue }
    }
    var resolvedSingleCacheValid: Bool {
        get { selectionCache.isResolvedSingleValid }
        set { selectionCache.isResolvedSingleValid = newValue }
    }

    /// currentFolder cache，避免每次 SwiftData fetch。
    var cachedCurrentFolder: Folder? {
        get { sidebarEntityCache.currentFolder }
        set { sidebarEntityCache.currentFolder = newValue }
    }
    var cachedFolderSelection: SidebarSelection? {
        get { sidebarEntityCache.folderSelection }
        set { sidebarEntityCache.folderSelection = newValue }
    }

    /// currentTag cache，同 currentFolder 模式。
    var cachedCurrentTag: Tag? {
        get { sidebarEntityCache.currentTag }
        set { sidebarEntityCache.currentTag = newValue }
    }
    var cachedTagSelection: SidebarSelection? {
        get { sidebarEntityCache.tagSelection }
        set { sidebarEntityCache.tagSelection = newValue }
    }
    /// currentSmartFolder cache，同 currentFolder 模式。
    var cachedCurrentSmartFolder: SmartFolder? {
        get { sidebarEntityCache.currentSmartFolder }
        set { sidebarEntityCache.currentSmartFolder = newValue }
    }
    var cachedSmartFolderSelection: SidebarSelection? {
        get { sidebarEntityCache.smartFolderSelection }
        set { sidebarEntityCache.smartFolderSelection = newValue }
    }

    // MARK: - 选中派生


    // MARK: - 状态栏 / 详情面板数据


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
    }

    func metadata(for photo: Photo) -> PhotoMetadataSnapshot? {
        metadataByPhotoID[photo.id]
    }

    func captureDate(for photo: Photo) -> Date {
        metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
    }

}
