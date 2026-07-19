//
//  GridViewModel.swift
//  ImageGallery
//
//  Grid business model for selection, visible photos, single-photo actions,
//  batch operations, zoom, sorting, search, and immersive navigation.
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel)
//    - weak var core (避免 retain cycle — ContentViewModel 持 grid strong)
//    - settings/undoManager 由 init 注入 (同实例, Core + Grid 共享)
//    - enqueueToastHandler closure 注入 — Core 的 toast 系统不重复实现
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
/// 持 weak ref 回 ContentViewModel (Core) 用于跨域字段 (sidebarSelection/filterState)。
@MainActor
@Observable
final class GridViewModel {
    /// Core back-ref; weak 避免 ContentViewModel 和 GridViewModel 互相持有。
    @ObservationIgnored weak var core: ContentViewModel?

    /// Shared settings instance used by Core and Grid.
    @ObservationIgnored let settings: UserSettings

    /// Shared undo manager for reversible grid operations.
    @ObservationIgnored let undoManager: ImageGalleryUndoManager

    /// Window-scoped native layout state; intentionally not persisted or observed.
    @ObservationIgnored let nativeGridLayoutState = NativePhotoGridLayoutState()

    /// Toast callback injected by Core so Grid does not own a separate toast queue.
    @ObservationIgnored var enqueueToastHandler: (String, ToastView.ToastType, ToastInfo.Duration, _ undoAction: (() -> Void)?) -> Void = { _, _, _, _ in }

    // MARK: - Grid 业务字段

    /// 多选状态；派生 selectedPhotos / selectionCount。
    var selection = SelectionState()
    /// Library keyboard target, separate from persistent selection.
    var keyboardFocusedPhotoID: UUID? = nil
    /// 搜索框文本；toolbar 和过滤逻辑共同使用。
    var searchText = ""

    // MARK: - @Query 缓存

    @ObservationIgnored var allPhotos: [Photo] = []
    @ObservationIgnored var folders: [Folder] = []
    @ObservationIgnored var allTags: [Tag] = []
    /// ContentView .onChange(of: smartFolders) 推送；createSmartFolder 用 max+1 算 order。
    @ObservationIgnored var smartFoldersCache: [SmartFolder] = []

    // MARK: - Sidebar 派生 flag (读 core.sidebarSelection)


    // MARK: - Sheet / Dialog 状态

    /// 批量删除确认 dialog。
    var showingBatchDeleteConfirm = false
    /// 批量重命名 sheet。
    var showingBatchRenameSheet = false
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
    /// 新建文件夹 alert。
    var showingNewFolderAlert = false
    var newFolderName = ""
    var showingRenameFolderAlert = false
    var renameFolderName = ""
    var renameFolderID: UUID?
    /// Photos-style sidebar tag creation alert.
    var showingNewTagAlert = false
    var newTagName = ""
    var showingRenameTagAlert = false
    var renameTagName = ""
    var renameTagID: UUID?
    /// 沉浸式大图状态；UUID 可作为 NavigationStack path element。
    var immersivePhotoID: UUID? = nil
    /// 从 immersivePhotoID + visiblePhotos 派生当前沉浸式照片。
    var immersivePhoto: Photo? {
        guard let id = immersivePhotoID else { return nil }
        return visiblePhotos.first(where: { $0.id == id })
    }
    /// 当前沉浸式照片在 visiblePhotos 中的位置。
    var immersiveIndex: Int {
        guard let id = immersivePhotoID else { return 0 }
        return visiblePhotos.firstIndex(where: { $0.id == id }) ?? 0
    }
    /// 滚动锚点 photo ID，持久化到 settings。
    var scrollAnchorPhotoID: String? = nil {
        didSet { settings.scrollAnchorPhotoID = scrollAnchorPhotoID }
    }
    /// 搜索自动建议用的最近搜索词。
    var recentSearches: [String] = []
    /// selectedPhotosInVisible cache。
    @ObservationIgnored var cachedSelectedInVisible: [Photo] = []
    @ObservationIgnored var cachedSelectedInVisibleKey: Int = 0
    @ObservationIgnored var selectedInVisibleCacheValid: Bool = false
    /// libraryStats cache，避免 SidebarView body 重渲时重复计算。
    @ObservationIgnored var cachedLibraryStats: PhotoStatsSnapshot?
    @ObservationIgnored var libraryStatsCacheKey: Int = 0
    /// visiblePhotos cache。
    @ObservationIgnored var cachedVisiblePhotos: [Photo] = []
    @ObservationIgnored var cachedVisibleKey: Int = 0
    @ObservationIgnored var visibleCacheValid: Bool = false
    /// Changes only when the filtered/sorted grid snapshot is recomputed.
    /// The grid uses it to refresh its non-observable prefetch configuration.
    @ObservationIgnored var visiblePhotosRevision: UInt = 0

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
    @ObservationIgnored var cachedResolvedSingle: (photo: Photo, visibleIndex: Int)? = nil
    @ObservationIgnored var cachedResolvedSingleKey: Int = 0
    @ObservationIgnored var resolvedSingleCacheValid: Bool = false

    /// currentFolder cache，避免每次 SwiftData fetch。
    @ObservationIgnored var cachedCurrentFolder: Folder? = nil
    @ObservationIgnored var cachedFolderSelection: SidebarSelection? = nil  // sentinel: nil = 未 resolve

    /// currentTag cache，同 currentFolder 模式。
    @ObservationIgnored var cachedCurrentTag: Tag? = nil
    @ObservationIgnored var cachedTagSelection: SidebarSelection? = nil  // sentinel
    /// currentSmartFolder cache，同 currentFolder 模式。
    @ObservationIgnored var cachedCurrentSmartFolder: SmartFolder? = nil
    @ObservationIgnored var cachedSmartFolderSelection: SidebarSelection? = nil  // sentinel

    // MARK: - 选中派生


    // MARK: - 状态栏 / 详情面板数据


    // MARK: - Init

    /// GridViewModel init with shared settings and undo manager instances.
    init(settings: UserSettings, undoManager: ImageGalleryUndoManager) {
        self.settings = settings
        self.undoManager = undoManager
    }

}

// MARK: - Grid model change notification
extension Notification.Name {
    /// 删除、移动、评分等操作后发送，主网格监听并触发布局刷新。
    static let gridModelDidChange = Notification.Name("gridModelDidChange")
}
