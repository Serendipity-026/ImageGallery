//
//  GridViewModel.swift
//  ImageGallery
//
//  V6.28 NEW: 从 ContentViewModel 拆出的 Grid 业务模型
//    Grid 业务 — 选择 / 可见照片 / 单张操作 / 批量操作 / 缩放 / 排序 / 搜索 / 沉浸式
//    持 Core back-ref (weak) + 共享 settings/undoManager + toast callback
//
//  拆分依据 (memory P1 #30):
//    ContentViewModel 1456 行 → 拆 Core (~500) + Import (~250) + Grid (~900)
//    GridViewModel 单独 .onChange 追踪 photo/folder/tag/smartFolder → 不污染 Core observation graph
//    batch ops (delete/move/rename/rating/export) 集中一处 → 测试覆盖更聚焦
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel)
//    - weak var core (避免 retain cycle — ContentViewModel 持 grid strong)
//    - settings/undoManager 由 init 注入 (同实例,Core + Grid 共享)
//    - enqueueToastHandler closure 注入 — Core 的 toast 系统不重复实现
//    - toolbar 闭包走 model.grid.X() (跟 ContentViewModel 同 pattern)
//
//  不在 GridViewModel (留在 ContentViewModel):
//    - sidebarSelection / filterState (Core — 决定"显示什么 scope")
//    - viewMode / layoutMode / appearanceMode / accentColor (Core — settings 镜像)
//    - configureToolbar / checkStorage / createFolder / serializeSelection (Core — window + lifecycle)
//    - 导入业务 startImport / handleDrop / importPhotos (Import — 单独 phase 2 拆 ImportViewModel)
//
//  阶段:
//    - V6.28-1: skeleton + Grid 业务抽取 ✓
//    - V6.28-2: caller files file-by-file 迁移 model.X → model.grid.X
//    - V6.28-3: tests 迁移 + 验证 0 regression
//

import Foundation
import SwiftUI
import SwiftData
import AVFoundation  // speakSelection() AVSpeechSynthesizer
import os  // batch rename catch 加 Logger.imageIO (V6.22.5)
import ImageIO  // rotateSelected EXIF read/write (V6.22.1)
import UniformTypeIdentifiers  // copyToPasteboard NSPasteboard UTI

/// V6.28: Grid 业务模型 — 选择 / 可见照片 / 批量操作 / 单张操作
/// 持 weak ref 回 ContentViewModel (Core) 用于跨域字段 (sidebarSelection/filterState)
@MainActor
@Observable
final class GridViewModel {
    /// V6.28: Core back-ref (weak 避免 retain cycle — ContentViewModel 持 grid strong)
    /// V6.349: 写 — core?.setSidebarSelection(.all) 替代 core?.sidebarSelection = .all
    /// V6.351: 读 — core?.currentSidebarSelection 替代 core?.sidebarSelection
    @ObservationIgnored weak var core: ContentViewModel?

    /// V6.28: shared settings (Core 同实例, init 注入)
    ///   sortOption / thumbnailSize / accentColor 等 settings-bound computed 都从这里读
    @ObservationIgnored let settings: UserSettings

    /// V6.28: shared undoManager (Core 同实例, init 注入)
    ///   batchMove / batchRename 等可撤销操作走 core.undoManager
    @ObservationIgnored let undoManager: ImageGalleryUndoManager

    /// V6.28: toast callback — Core 的 enqueueToast (避免重复 toast queue 实现)
    /// V6.29.1: 加 undoAction 参数 (破坏性操作 Photos.app 撤销范式)
    ///   Swift 限制: 函数/闭包类型不能有 argument labels, 用 `_ undoAction:` 标记 (跟函数参数一样)
    @ObservationIgnored var enqueueToastHandler: (String, ToastView.ToastType, ToastInfo.Duration, _ undoAction: (() -> Void)?) -> Void = { _, _, _, _ in }

    // MARK: - Grid 业务字段 (V6.169: 13 stored property 从 +Properties.swift 搬回主 file, Swift 禁止 extension stored property)
    /// V6.28: 多选状态 — selection ids 集合, 派生 selectedPhotos / selectionCount
    var selection = SelectionState()
    /// V6.28: 搜索框文本 — toolbar ⌘F 写入, 跟 allPhotos 配合过滤
    var searchText = ""

    // MARK: - V5.52-7: @Query 缓存 (view 通过 .onChange 推过来)

    @ObservationIgnored var allPhotos: [Photo] = []
    @ObservationIgnored var folders: [Folder] = []
    @ObservationIgnored var allTags: [Tag] = []
    /// P4.1.1: smartFolders cache — 跟 allPhotos/folders/allTags 同 pattern
    ///   ContentView .onChange(of: smartFolders) 推送; createSmartFolder 用 max+1 算 order
    @ObservationIgnored var smartFoldersCache: [SmartFolder] = []

    // MARK: - Sidebar 派生 flag (读 core.sidebarSelection)


    // MARK: - Sheet / Dialog 状态 (V6.169: 8 stored property 从 +Properties.swift 搬回)
    /// P3-1 (V6.94): 批量删除确认 dialog — sidebar 0 选中时隐藏, 选中后 toolbar ⌫ 触发
    var showingBatchDeleteConfirm = false
    /// P4.2: 批量重命名 sheet — mini toolbar "重命名" 按钮 / File 菜单 ⌘⇧R 触发
    var showingBatchRenameSheet = false
    /// V6.94.1: Markup (PencilKit 标注) sheet — Edit menu ⌘M / context menu "标注..." 触发
    ///   弹 MarkupSheet (PKCanvasView + 工具栏), 保存时 → MarkupService.applyMarkup
    ///   P0 #3 Markup feature
    var showingMarkupSheet = false
    /// V6.19.0 (P0 #1): 分享 picker — File 菜单 ⌘⇧S / NSSharingServicePicker host
    ///   nil = picker hidden, 非空 = sheet 显示并弹 NSSharingServicePicker (AirDrop/Messages/Mail)
    var sharingURLs: [URL]?
    // V6.20.3 (code audit fix #15): share request throttle — 0.3s 内重复 ⌘⇧S 忽略
    @ObservationIgnored var lastShareRequestTime: Date?  // V6.169.13: internal — +Properties.swift shouldThrottleShareRequest 跨 file 访问
    /// V6.20.2 (code audit fix #4): stable AVSpeechSynthesizer instance — 跨多次 speak() 复用
    @ObservationIgnored let speechSynthesizer = AVSpeechSynthesizer()
    /// P4.1.1: 智能文件夹创建 sheet — sidebar Library section header "+" 触发
    var showingNewSmartFolderSheet = false
    /// P4.1.1: sheet 打开时快照当前 filter — 避免 sheet 打开后用户改 toolbar filter 干扰预览
    var pendingSmartFolderFilter: FilterState? = nil
    /// V6.95.0: 清空回收站确认 dialog — sidebar Trash 右键 / Settings 清空
    var showingEmptyTrashConfirm = false
    /// V6.95.0: 新建文件夹 alert — toolbar "+" 按钮触发 (Sidebar 段)
    var showingNewFolderAlert = false
    var newFolderName = ""
    /// V6.13: 沉浸式大图状态 — toolbar "放大" 按钮 / 双击 cell 触发
    /// V6.459.4 (P4 fix, 2026-07-06) 完整方案 C: 改为存 UUID (Hashable), NavigationStack path 用
    ///   之前: var immersivePhoto: Photo? = nil — Photo 是 SwiftData @Model class, 不直接 Hashable
    ///   现在: var immersivePhotoID: UUID? = nil — UUID Hashable, 可作 NavigationPath element
    ///         配合 NavigationStack(path: ...) + .navigationDestination(for: Photo.self 或 UUID.self)
    ///         Photos 真版 (macOS Sonoma+) 范式: detail column push/pop 管理沉浸态
    ///   兼容: immersivePhoto 字段保留作为 computed (返 visiblePhotos 里 first match by id)
    ///          现有 caller (ContentView, MainLayoutView) 仍能用 immersivePhoto, 渐近迁移
    ///   修法范围: 0 caller 改动 — immersivePhoto 仍可读, 但写入路径已迁移到 enterImmersiveID() / exitImmersive()
    var immersivePhotoID: UUID? = nil
    /// V6.13: 沉浸式大图状态 (Photo 实例) — toolbar "放大" 按钮 / 双击 cell 触发
    /// V6.459.4: 改为 computed 派生 (源 = immersivePhotoID + visiblePhotos)
    ///   之前 stored: bindable 路径读写的真相源
    ///   现在 computed: 单一真相源是 immersivePhotoID (UUID)
    ///          caller 仍可读 immersivePhoto 拿 Photo 实例 (向后兼容 V6.13 ~ V6.459.3)
    ///          但不要再写 immersivePhoto = X — 写会被 computed 推导覆盖, silent fail
    ///   修法: enterImmersive / enterImmersiveFromSelection 改写 immersivePhotoID
    var immersivePhoto: Photo? {
        guard let id = immersivePhotoID else { return nil }
        return visiblePhotos.first(where: { $0.id == id })
    }
    /// V6.13: 沉浸式大图索引 (visiblePhotos 中的位置) — chrome 翻页用
    /// V6.459.4: 同样改为 computed (源 = immersivePhotoID + visiblePhotos)
    var immersiveIndex: Int {
        guard let id = immersivePhotoID else { return 0 }
        return visiblePhotos.firstIndex(where: { $0.id == id }) ?? 0
    }
    /// V6.16 (P0 #2): 滚动锚点 photo ID — date group / smart folder 切换时保留位置
    /// V6.319 (Picker/state 同步): 加 didSet 同步到 settings.scrollAnchorPhotoID (UserDefaults 持久化)
    ///   之前 V5.61-1 设计意图: ".scrollPosition(id:) onChange 写回 model.grid (UserDefaults 持久化)"
    ///   实际: var scrollAnchorPhotoID: String? = nil 无 didSet, 只写内存 (GridViewModel), 不写 UserDefaults
    ///   后果: 重启 app 滚动位置丢失, P3-3 ContentViewModel 注释标记 "待 P3-4 确认" 至今未修
    ///   修: didSet 同步到 settings.scrollAnchorPhotoID (didSet 内部写 UserDefaults, 双层)
    ///   0 业务逻辑改动, 0 API 改动 (caller 仍 model.grid.scrollAnchorPhotoID = X 即可)
    var scrollAnchorPhotoID: String? = nil {
        didSet { settings.scrollAnchorPhotoID = scrollAnchorPhotoID }
    }
    /// V6.62: 搜索自动建议 — 最近搜索词 (搜索框 .searchSuggestions 用)
    ///   V6.74.4: 加 recordRecentSearch() 真正接入 — 由 ContentView .onSubmit(of: .search) 触发
    var recentSearches: [String] = []
    // V6.169.8: 3 stored cache 字段从 +Stats.swift 搬回主 file (Swift 禁止 extension stored)
    /// V6.38.1 (P0 perf): selectedPhotosInVisible cache — 12 处 caller O(1) 命中
    @ObservationIgnored var cachedSelectedInVisible: [Photo] = []  // V6.169.9: internal 跨 +Stats 访问
    @ObservationIgnored var cachedSelectedInVisibleKey: Int = 0  // V6.169.9: internal 跨 +Stats 访问
    @ObservationIgnored var selectedInVisibleCacheValid: Bool = false  // V6.169.9: internal 跨 +Stats 访问
    // V6.169.10: 2 stored libraryStats cache 字段从 +Stats.swift 搬回主 file (Swift 禁止 extension stored)
    /// V6.20.0 (code audit fix #6): libraryStats 缓存 — PhotoStatsSnapshot.compute 每次 body 重渲都重算
    ///   @Query allPhotos 任何 SwiftData write 触发 SidebarView body 重渲染, 加 cache O(1)
    @ObservationIgnored var cachedLibraryStats: PhotoStatsSnapshot?
    @ObservationIgnored var libraryStatsCacheKey: Int = 0
    // V6.169.11: 2 stored visible cache 字段从 +Visible.swift 搬回主 file (Swift 禁止 extension stored)
    /// V6.96.3: visiblePhotos cache — 11 处 caller O(1) 命中 (跟 selectedPhotosInVisible 同 pattern)
    @ObservationIgnored var cachedVisiblePhotos: [Photo] = []
    @ObservationIgnored var cachedVisibleKey: Int = 0
    // V6.169.16: visibleCacheValid stored 从 +Visible.swift 搬回主 file (V6.169.11 漏搬 3rd stored, 并 Swift 禁止 extension stored property)
    @ObservationIgnored var visibleCacheValid: Bool = false  // 跨 +Selection / +Stats / +Visible 访问

    // V6.169.16: 3 stored resolvedSingle cache 从 +Selection.swift 搬回主 file (Swift 禁止 extension stored property)
    /// V3.6.52 + V6.38.2: resolvedSingle cache — singleSelectedPhoto/currentIndex/canPrev/canNext O(1) 命中
    @ObservationIgnored var cachedResolvedSingle: (photo: Photo, visibleIndex: Int)? = nil
    @ObservationIgnored var cachedResolvedSingleKey: Int = 0
    @ObservationIgnored var resolvedSingleCacheValid: Bool = false

    // V6.169.16: 2 stored currentFolder cache 从 +Sidebar.swift 搬回主 file (Swift 禁止 extension stored property)
    /// V6.08 + V6.38.0: currentFolder cache — 避免每次 SwiftData fetch
    @ObservationIgnored var cachedCurrentFolder: Folder? = nil
    @ObservationIgnored var cachedFolderSelection: SidebarSelection? = nil  // sentinel: nil = 未 resolve

    // V6.169.17: 4 stored 从 +Sidebar.swift 搬回主 file (Swift 禁止 extension stored property, V6.120.2 抽 +Sidebar 时漏修)
    /// V6.08 + V6.38.0: currentTag cache — 同 currentFolder 模式
    @ObservationIgnored var cachedCurrentTag: Tag? = nil
    @ObservationIgnored var cachedTagSelection: SidebarSelection? = nil  // sentinel
    /// P4.1.1 + V6.38.0: currentSmartFolder cache — 同 currentFolder 模式
    @ObservationIgnored var cachedCurrentSmartFolder: SmartFolder? = nil
    @ObservationIgnored var cachedSmartFolderSelection: SidebarSelection? = nil  // sentinel

    // MARK: - 选中派生


    // MARK: - 状态栏 / 详情面板数据


    // MARK: - Init

    /// V6.28: GridViewModel init — Core (ContentViewModel) 反向注入 weak ref
    ///   settings/undoManager 共享实例 (Core 同对象)
    init(settings: UserSettings, undoManager: ImageGalleryUndoManager) {
        self.settings = settings
        self.undoManager = undoManager
    }

}

// MARK: - Grid model change notification
extension Notification.Name {
    /// V6.XX: 发送时机: 删除/移动/评分等操作后 — PhotoGridView 通过 .onReceive 监听并触发布局刷新
    static let gridModelDidChange = Notification.Name("gridModelDidChange")
}

