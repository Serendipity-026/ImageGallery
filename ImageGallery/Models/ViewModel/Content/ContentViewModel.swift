//
//  ContentViewModel.swift
//  ImageGallery
//
//  V5.52: ContentView 的 @Observable 业务模型 (单一根)
//  V6.28: 大拆分 — Grid 业务迁 GridViewModel (memory P1 #30)
//    ContentViewModel 现在持 Core (settings / sidebarSelection / filterState / window / toastQueue / undoManager)
//    + Import 业务 (startImport / handleDrop / importPhotos)
//    + 子模型 GridViewModel (selection / searchText / visiblePhotos / batch ops / single-photo ops)
//
//  关键约束 (V5.52 起稳定):
//    - @MainActor + @Observable + final class (macOS 14+ 已是项目标准)
//    - modelContext init 注入 (不能 @Environment 因为非 View)
//    - @Query 不能进 class——由 view 通过 .onChange 推过来 (4 个 @ObservationIgnored 缓存全在 GridViewModel)
//    - 12 @AppStorage 不能进 class——由 view 推到 Settings 字段 (ContentViewModel + GridViewModel 共持 settings)
//    - ToolbarController.shared 12 个闭包原本 [self] capture struct value copy——现在 capture [model] (class stable ref)
//    - V6.28: Grid 业务 (selection/visiblePhotos/batch) 走 model.grid.X()——Core 业务仍 model.X()
//
//  V6.118 (R-8 follow-up): 抽 2 个 extension 到独立 file (跟 V6.28.1 GridViewModel+BatchOps/+BatchRename/+Operations 同 pattern)
//    - Toast 业务 4 func (enqueueToast / scheduleDismiss / scheduleDismissToast / showToast) -> ContentViewModel+Toast.swift
//    - SidebarSelection 序列化 2 func (serializeSelection / restoreSelection) -> ContentViewModel+Selection.swift
//  抽完后 ContentViewModel.swift 523 → ~395 行, Core 业务 (settings / sidebar / filter / import) 留在主 file
//  access control: 0 改 (extension 跟主 class 同 module 可见), 0 业务逻辑改动
//
//  拆分结构:
//    ContentViewModel (Core + Import) ~600 行
//      ├ settings / modelContext / sidebarSelection / filterState
//      ├ titlebarAccessory / toastQueue / toastTask / undoManager
//      ├ importProgress / importDuplicateCheck / pendingImportURLs
//      ├ viewMode / appearanceMode / accentColor / layoutMode (settings 镜像)
//      ├ sidebarColumnWidth / detailColumnWidth (settings 镜像)
//      ├ configureToolbar / checkStorage / createFolder / createSmartFolder
//      ├ toggleSortDirection / serializeSelection / restoreSelection
//      ├ enqueueToast / scheduleDismiss / scheduleDismissToast / showToast
//      ├ startImport / handleDropImport / runImportWithDuplicateCheck
//      ├ confirmSkipDuplicates / confirmImportAllDuplicates / cancelDuplicateImport / importPhotos
//      ├ supportedImageExtensions static / handleDrop / expandFolders static
//      └ grid: GridViewModel ← 子模型
//
//    GridViewModel (Grid 业务) ~900 行
//      ├ selection / searchText / sortOption / thumbnailSize
//      ├ showingBatchDeleteConfirm / showingBatchRenameSheet / sharingURLs
//      ├ lastShareRequestTime + shouldThrottleShareRequest
//      ├ showingNewSmartFolderSheet / pendingSmartFolderFilter / showingEmptyTrashConfirm
//      ├ showingNewFolderAlert / newFolderName / immersivePhoto / immersiveIndex / scrollAnchorPhotoID
//      ├ allPhotos / folders / allTags / smartFoldersCache (@Query 缓存)
//      ├ currentFolder / currentTag / currentSmartFolder / smartFolderFilter (sidebar 派生)
//      ├ filterUnfiled/Duplicates/Recent7Days/LargeFiles/InTrash/InDuplicates
//      ├ resolvedSingle / singleSelectedPhoto / currentIndex / canPrev / canNext / isMultiSelect
//      ├ trimmedSearch / visiblePhotos / totalSizeFormatted / selectedTotalSize
//      ├ trashedCount / trashedTotalSize / libraryStats / duplicateGroupCount/PurgeableCount/Size
//      ├ representativePhoto / currentViewTitle / currentViewSubtitle / searchFieldLeadingOffset
//      ├ batchDeleteTitle / duplicateDialogTitle
//      ├ copyToPasteboard / shareSelectedURLs / rotateSelected / speakSelection
//      ├ enterImmersive / enterImmersiveFromSelection / resetFilters / handleDelete / handleTap
//      ├ goPrev / goNext / zoomIn / zoomOut / resetThumbnailSize / showQuickLook
//      ├ clearSelectionOnFilterChange / deleteSinglePhoto
//      ├ batchDelete / batchMove / batchAddTag / batchRename / batchSetRating / batchExport
//      ├ performOnSelectedTrash / restoreSelectedFromTrash / permanentDeleteSelected
//      ├ emptyTrash / keepNewestPerDuplicateGroup
//

import Foundation
import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import os  // 启动清理 / Trash retention log (V6.22.5)

/// V6.28: ContentView 的业务模型 — Core + Import, Grid 拆到 GridViewModel
@MainActor
@Observable
final class ContentViewModel {
    /// V5.52-2: 13 keys UserDefaults 镜像 (V5.58-1 init 从 UserDefaults 读)
    /// V5.59-1: var → let + 接受外部注入 (默认 UserSettings() 兼容现有测试)
    ///   ImageGalleryApp.sharedSettings 传同一引用进来, ContentViewModel + GridViewModel 与 menu/SettingsView 共享
    let settings: UserSettings

    /// V5.52-3: modelContext 由 .task 注入
    /// V6.28: GridViewModel 经 core?.modelContext 读取 (避免双 .onChange 同步)
    @ObservationIgnored var modelContext: ModelContext? = nil

    // MARK: - V6.28: Grid 子模型

    /// V6.28: Grid 业务 — 选择 / 可见照片 / 单张操作 / 批量操作 / 缩放 / 排序
    ///   caller 走 model.grid.selection / model.grid.visiblePhotos / model.grid.handleDelete() 等
    let grid: GridViewModel

    // MARK: - Core 字段

    /// V5.59-2: init 时从 settings.sidebarSelection 反序列化
    var sidebarSelection: SidebarSelection? = nil
    // V6.96.17 (P0-2): sidebar 导航历史栈 — Photos 真版 back/forward button 范式
    //   backStack: 用户访问过的 selection, back 按钮 pop 它
    //   forwardStack: back 之后用户又访问的新 selection, forward 按钮 pop 它
    //   每次 sidebarSelection 变, push 旧值到 backStack, 清 forwardStack
    //   Photos 真版: 切 sidebar section (库/相册/标签) 时 back/forward 按钮 enabled/disabled
    //   我们: backStack 空时 back disabled, forwardStack 空时 forward disabled
    //   数据 0 改 — sidebarSelection 行为不变, 只是多 2 个栈记录历史
    @ObservationIgnored var backStack: [SidebarSelection?] = []
    @ObservationIgnored var forwardStack: [SidebarSelection?] = []
    // V6.96.17 (P0-2): goBack/goForward 进行中 flag — 抑制 onChange 推 history
    //   onSidebarSelectionChange 会 fire (sidebarSelection 是 @Observable)
    //   goBack/goForward 内部 sidebarSelection = xxx 也会 fire onChange
    //   不加 flag: 主动切 sidebar 推, back/forward 也推 — backStack 双向累加错乱
    //   加 flag: goBack/goForward 设 true, 内部改 sidebarSelection, onChange 见 true 不推
    //   行为: 主动切 sidebar 推 backStack + 清 forwardStack (V6.96.17 设计)
    //         back/forward 不推 (避免双向), goBack/goForward 内部手动维护 2 个栈
    @ObservationIgnored var isNavigating: Bool = false
    var filterState = FilterState()
    /// V6.28.1: importProgress 迁 ImportViewModel.importProgress
    var toastQueue: [ToastInfo] = []
    var toastTask: Task<Void, Never>? = nil
    var storageErrorMessage: String? = nil
    // V6.161 (C21 错误处理统一): fatal error alert 状态 — present(_:) .fatal severity 写入
    //   ContentView 顶层 .alert 接线留 V6.16x 后续段, 现阶段 nil 0 消费
    //   @ObservationIgnored — 单纯 Bool 状态, 走 .alert(isPresented:) 不需要 @Observable 广播
    var _fatalErrorBinding: FatalErrorBinding? = nil

    // P3-3 (dead field cleanup): 删 ContentViewModel.scrollAnchorPhotoID 字段
    //   V5.55-2 注释说 "绑 SwiftUI .scrollPosition(id:) 滚动时自动更新"
    //     ".onChange 同步到 settings.scrollAnchorPhotoID (持久化)" — 设计意图
    //   实际: 真实 writer/reader 走 model.grid.scrollAnchorPhotoID (GridViewModel)
    //     ContentView.swift:602: onScrollAnchorChange: { newID in model.grid.scrollAnchorPhotoID = newID }
    //   字段 0 writer, 0 reader — 注释设计意图未实现, GridViewModel 才是 active source
    //   删: var scrollAnchorPhotoID: String? = nil (ContentViewModel scope)
    //   保留: Settings.scrollAnchorPhotoID (Settings 直接被 GridViewModel 路径写入? 待 P3-4 确认)
    //   保留: GridViewModel.scrollAnchorPhotoID (active source, 写入 Settings)

    var undoManager = ImageGalleryUndoManager()

    /// V5.59-2: sidebarColumnWidth 改为 computed 绑 settings
    /// P3-16: 删 sidebarDragStartWidth — 死字段, V6.95.1 删主窗口 Detail 列后主窗口不再用临时态
    ///   P3-2 同步删 detailDragStartWidth, sidebarDragStartWidth 漏删
    ///   ContentView.swift:147 注释 V6.76 删 5 个 read-only proxy 计划, sidebarDragStartWidth 在列
    ///   0 reader (自身外 0 引用), V6.95.52 实施清理
    var sidebarColumnWidth: CGFloat {
        get { CGFloat(settings.sidebarColumnWidth) }
        set { settings.sidebarColumnWidth = Double(newValue) }
    }

    // MARK: - V6.28.1: Import 子模型

    /// V6.28.1: Import 业务 — 启动 / 拖入 / 重复检测 / 批量导入 / 进度
    ///   caller 走 model.importVM.startImport() / model.importVM.importProgress 等
    let importVM: ImportViewModel

    // P3-11 (dead code cleanup): 删 Window 子模型 windowVM
    //   V6.28.2 加 WindowViewModel (持 core weak + settings), 准备给 NSToolbar/Titlebar accessory 业务用
    //   V6.74.2 删 NSToolbar/TitlebarAccessoryController 整文件后, windowVM 0 业务 caller
    //     - core 字段 0 reader (仅 init 设过 self.windowVM.core = self)
    //     - settings 字段 0 reader (WindowViewModel 自己也不用)
    //     - 整个 class 0 业务方法 (V6.74.2 全删)
    //   删: var windowVM: WindowViewModel + init 创建代码 + MARK 注释
    //   删: Models/WindowViewModel.swift 整文件 (P3-11 同步删)
    //   保留: 测试 ContentViewModelSmokeTests.swift L58 注释 (V6.74.2 历史)

    // MARK: - Settings 镜像 wrapper

    // MARK: - 列宽约束

    // P3-9 (dead code cleanup): 删 5 个 width const (sidebarMinWidth/sidebarMaxWidth/
    //   detailMinWidth/detailMaxWidth/contentMinWidth)
    //   0 reader 跨全项目; V6.62 NavigationSplitView 改造后 MainSplitView 用 hardcoded 数字
    //   ContentView 5 个 const 同步删 (同 P3-9 commit)
    //   保留: MARK 注释 — V3.5.12 / V6.62 / V6.95.51 业务历史可见

    // MARK: - V5.53: Core + Import funcs

    /// 切换当前排序方向
    func toggleSortDirection() {
        grid.sortOption = grid.sortOption.toggledDirection
    }


    // MARK: - V6.28.1: 导入业务 (startImport/handleDropImport/importPhotos) 迁 ImportViewModel

    // MARK: - SidebarSelection 序列化 (V3.6 启动恢复)

    /// V6.29.1: 子模型 toast 桥接 setter — 拆出 init 中的 inline 闭包赋值, 避免
    ///   Swift type-checker 在 4-arg + Optional<() -> Void> 闭包推断 timeout
    ///   (V6.28 3-arg 版本 inline 没问题; 加 undoAction 后 inline 触发 "failed to produce diagnostic")
    func wireToastHandler(_ forward: @escaping (String, ToastView.ToastType, ToastInfo.Duration, (() -> Void)?) -> Void) {
        self.grid.enqueueToastHandler = forward
        self.importVM.enqueueToastHandler = forward
    }

    // MARK: - Init

    /// V5.52-1 起步: 无参 init——modelContext 由 .task 注入
    /// V5.59-1: 接受 settings 参数 (默认 nil, body 内 fallback 新实例——避免 default expr 不能调 @MainActor init)
    ///   ImageGalleryApp 传 sharedSettings 引用进来, 实现 ContentView/menu/SettingsView 共享
    /// V6.28: 创建 GridViewModel (共享 settings/undoManager) + 设 weak core back-ref
    /// V6.28.1: 创建 ImportViewModel + 设 weak core back-ref + wire toast callback
    /// P3-11: 删 WindowViewModel 创建 (整文件 dead, 0 业务 caller since V6.74.2)
    /// V6.29.1: wireToastHandler 拆出 — 避免 Swift type-checker 在 init 内 inline 闭包 timeout
    /// V6.288 (P0 真根因 fix): 加 modelContext: ModelContext? = nil 参数
    ///   之前 V5.52-2: modelContext 只能由 .task 块注入 (V5.52-3 改回 init, 但实际还是 .task 注入)
    ///   V6.287 用户 log: .task 根本没跑, 3s 后 modelContext 仍 nil
    ///     - 真根因: ContentView+ContentBody+Helpers.swift onAppearTask 内的 .task 修饰符
    ///       在 view hierarchy 首次 attach 时 (NSOpenPanel.runModal() 后) 不触发
    ///     - .task 依赖 view attach 完整, 但 modal 阻塞 main runloop 后 view 重 attach 时
    ///       SwiftUI 可能不重新触发 .task (或者触发但 .task id 跟之前一致, 跳过)
    ///   修法: ContentView.init 接受 modelContext 参数, ContentViewModel.init 同步接受
    ///     - init 阶段直接注入 self.modelContext, 不依赖任何 view 渲染
    ///     - .task 仍保留 onAppearTask 注入 (双保险 + grid.allPhotos 等 @Query cache 注入仍需)
    ///     - 0 业务逻辑改动, 0 调用方失败 (modelContext 默认值 nil, 现有 caller 兼容)
    ///   行为变化: 之前 ContentViewModel.modelContext = nil (等 .task)
    ///     现在 ContentViewModel.modelContext = real ModelContext (init 阶段就有)
    ///   兼容: .task 内的 model.modelContext = modelContext 仍是 idempotent (同一个 ModelContext)
    init(settings: UserSettings? = nil, modelContext: ModelContext? = nil) {
        let s = settings ?? UserSettings()
        let um = ImageGalleryUndoManager()
        self.settings = s
        self.undoManager = um
        // V6.288: modelContext init 阶段直接注入 — 不等 .task
        //   @ObservationIgnored stored property, init 设值 OK
        self.modelContext = modelContext
        // GridViewModel 共享 settings + undoManager (同实例)——用本地 um 而非 self.undoManager
        // 避免 init order trap (self.grid 赋值时 self 未完整初始化)
        self.grid = GridViewModel(settings: s, undoManager: um)
        // V6.28.1: ImportViewModel — 单独 init, 后 wire (同 GridViewModel pattern)
        self.importVM = ImportViewModel()
        // weak back-ref (避免 retain cycle — ContentViewModel 持 grid/importVM strong, 它们持 core weak)
        self.grid.core = self
        self.importVM.core = self
        // V6.39.1: importVM.settings 注入 — startImport 读 defaultImportLocation
        self.importVM.settings = s
        // wire toast callback (子模型的 toast 走 Core 的 enqueueToast)
        // V6.29.1: 加 undoAction 参数; 拆出 wireToastHandler 方法避免 init 内 inline 闭包 type-check timeout
        self.wireToastHandler { [weak self] message, type, duration, undoAction in
            guard let self else { return }
            self.enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
        }
    }
}
