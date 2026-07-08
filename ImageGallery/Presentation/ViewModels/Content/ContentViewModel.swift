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
//  V6.343 (D #4 follow-up): 字段重排 4 段分组 — 子模型 / 共享数据 / Core UI 状态 / 错误处理
//    跟 V6.338 (P3 死注释清理) + V6.341 (错误处理统一收口) 同 D 方向 polish 范式
//    0 字段增删, 0 access control 改, 0 init 逻辑改 — 纯字段声明顺序重排
//    主 file 195 → 242 行 (净 +47 行: V6.343 顶部 doc 加 35 行 + MARK 注释占位 4 段 + 字段重排 0 行变更)
//
//  V6.347 (D #6 follow-up): init 段 importVM 1 段式注入 — 修正 (V6.28.1 拆分后两段式遗留)
//    之前 V6.28.1: ImportViewModel.init() {} 无参, settings 后置注入 (V6.39.1 加 self.importVM.settings = s)
//    V6.347 修: ImportViewModel.init(settings:) 接受参数, 1 段式 init (跟 GridViewModel.init 范式一致)
//    行为: 0 行为变化 (settings 实际永不为 nil, let 强引用替代 weak var 简化 7 处 settings?.X 调用)
//    影响: ImportViewModel.swift + ImportViewModel+Core.swift + ContentViewModel.swift 3 file 改, 47 行调整
//
//  V6.349 (D 候选 1-2 修正 follow-up): 子模型写封装 setter (47 处 core?.X 修正 #1)
//    之前 V6.28 拆分后, Grid 子模型调 core?.sidebarSelection = .all / core?.filterState = .empty 直写
//      Core 字段 (V6.28 design 强耦合, 2 处写 + 19 处读, 跨 4 file 47 处总 core?.X)
//    V6.349 修 #1 (写路径封装): 加 2 个 setter (setSidebarSelection / setFilterState)
//      Grid 调 core?.setSidebarSelection(.all) 走 Core 封装
//      0 行为变化 (setter 直接赋值, 等价直写, 但加封装层为未来字段改时不用改 caller)
//      候选 #1-2 读路径封装 (currentSidebarSelection / currentFilterState computed bridge)
//        留 V6.34x+ 后续 (19 处读跨 4 file 风险大, 分批改)
//
//  拆分结构 (V6.343 字段 4 段分组, V6.28 子模型拆分范式延续):
//    ContentViewModel 主 file 字段 (242 行, 含 class 自身 50 行 + 4 段分组 90 行 + 顶部 doc 80 行 + 8 个 extension 分支 22 行):
//      ├ [1] 子模型 (V6.28 + V6.28.1)
//      │   ├ grid: GridViewModel     ← Grid 业务 (selection/visiblePhotos/batch)
//      │   └ importVM: ImportViewModel ← Import 业务 (startImport/drop/progress)
//      ├ [2] 共享数据 (V5.52-2 起步)
//      │   ├ settings: UserSettings  ← 13 keys @AppStorage 镜像 (跨子模型共享)
//      │   ├ modelContext: ModelContext? ← @ObservationIgnored init 注入 (V6.288 P0 fix)
//      │   └ undoManager: ImageGalleryUndoManager ← 跨子模型共享 (grid + importVM + core 都能用)
//      ├ [3] Core UI 状态 (V5.59-2 + V6.96.17 起步)
//      │   ├ sidebarSelection: SidebarSelection? ← sidebar 当前选中
//      │   ├ backStack / forwardStack / isNavigating ← sidebar 导航历史栈 (V6.96.17 P0-2)
//      │   ├ filterState: FilterState ← grid filter 状态 (grid 派生, Core 持所有权)
//      │   └ sidebarColumnWidth: CGFloat ← computed 绑 settings (V5.59-2)
//      └ [4] 错误处理 (V5.13 + V6.161 + V6.162)
//          ├ toastQueue: [ToastInfo] / toastTask: Task? ← toast 队列 + dismiss task (V5.13)
//          ├ storageErrorMessage: String? ← persistent banner (V6.95.38 接线)
//          └ _fatalErrorBinding: FatalErrorBinding? ← fatal alert 状态 (V6.161, V6.341 修正)
//
//  settings 镜像 wrapper (viewMode / appearanceMode / accentColor / layoutMode):
//    → ContentViewModel+Properties.swift (V6.119.3 抽, 0 在主 file)
//  settings 镜像 computed wrapper (sidebarColumnWidth):
//    → 主 file 第 [3] 段 (V5.59-2 起步, 1 个 var 留主 file)
//  错误处理 func (present / dismissFatalError / fatalErrorBinding):
//    → ContentViewModel+Error.swift (V6.118 抽, V6.341 修正)
//  Toast func (enqueueToast / scheduleDismiss / showToast):
//    → ContentViewModel+Toast.swift (V6.118 抽, 4 func)
//  SidebarSelection 序列化 (serializeSelection / restoreSelection):
//    → ContentViewModel+Selection.swift (V6.118 抽, 2 func)
//  Sidebar 导航 (goBack / goForward / pushSidebarHistory):
//    → ContentViewModel+Navigation.swift (V6.119.1 抽, 3 func)
//  文件夹创建 (createFolder / createSmartFolder / smartFolder filter apply):
//    → ContentViewModel+Folder.swift (V6.119.3 抽, 3 func)
//  回收站 (immersiveDelete / purgeExpiredTrashOnStartup):
//    → ContentViewModel+Recycle.swift (V6.119.3 抽, 2 func)
//  启动检查 (checkStorage / consumePendingPhotoId / checkLegacyMigrationFailed):
//    → ContentViewModel+Startup.swift (V6.119.3 抽, 3 func)
//  Import 业务 (startImport / handleDropImport / importPhotos):
//    → ImportViewModel (V6.28.1 整体迁, 0 在 ContentViewModel 主 file)
//  旧已删字段 (V6.343 doc 不再列, git blame 可追溯):
//    - titlebarAccessory (V6.95.1 删 NSToolbar/TitlebarAccessoryController 整文件)
//    - importProgress / importDuplicateCheck / pendingImportURLs (V6.28.1 迁 ImportViewModel)
//    - viewMode / appearanceMode / accentColor / layoutMode (V6.119.3 抽 +Properties.swift)
//    - detailColumnWidth (P3-9 删 5 个 width const 之一)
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
//      ├ goPrev / goNext / zoomIn / zoomOut / resetThumbnailSize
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
    // MARK: - [1] 子模型 (V6.28 + V6.28.1)

    /// V6.28: Grid 业务 — 选择 / 可见照片 / 单张操作 / 批量操作 / 缩放 / 排序
    ///   caller 走 model.grid.selection / model.grid.visiblePhotos / model.grid.handleDelete() 等
    let grid: GridViewModel

    /// V6.28.1: Import 业务 — 启动 / 拖入 / 重复检测 / 批量导入 / 进度
    ///   caller 走 model.importVM.startImport() / model.importVM.importProgress 等
    let importVM: ImportViewModel

    // MARK: - [2] 共享数据 (V5.52-2 起步, 跨子模型共享)

    /// V5.52-2: 13 keys UserDefaults 镜像 (V5.58-1 init 从 UserDefaults 读)
    /// V5.59-1: var → let + 接受外部注入 (默认 UserSettings() 兼容现有测试)
    ///   ImageGalleryApp.sharedSettings 传同一引用进来, ContentViewModel + GridViewModel 与 menu/SettingsView 共享
    let settings: UserSettings

    /// V5.52-3: modelContext 由 .task 注入
    /// V6.28: GridViewModel 经 core?.modelContext 读取 (避免双 .onChange 同步)
    /// V6.288 (P0 真根因 fix): init 阶段直接注入 — 之前 .task 依赖 view attach, NSOpenPanel.runModal() 后不触发
    @ObservationIgnored var modelContext: ModelContext? = nil

    /// 跨子模型共享 undo manager (grid + importVM + core 都能用)
    /// V6.185.2 (P1 polish): undoManager 字段保持 var, ImageGalleryUndoManager 内部 [weak self] 防 retain
    var undoManager = ImageGalleryUndoManager()

    // MARK: - [3] Core UI 状态 (V5.59-2 + V6.96.17 起步)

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

    /// V5.59-2: sidebarColumnWidth 改为 computed 绑 settings
    var sidebarColumnWidth: CGFloat {
        get { CGFloat(settings.sidebarColumnWidth) }
        set { settings.sidebarColumnWidth = Double(newValue) }
    }

    /// V6.166.8: detailColumnWidth 改为 computed 绑 settings — 跟 sidebarColumnWidth 范式一致
    ///   测试 ContentViewModelStateTests 期望 model.detailColumnWidth 可读写
    ///   单一真相源 = settings.detailColumnWidth (UserDefaults 持久化)
    var detailColumnWidth: CGFloat {
        get { CGFloat(settings.detailColumnWidth) }
        set { settings.detailColumnWidth = Double(newValue) }
    }

    // MARK: - V6.349 (D 候选 1-2 修正 follow-up): 子模型写封装 setter
    //   跟 V5.59-2 sidebarColumnWidth computed 范式一致 (Core 字段写走 Core setter, 不暴露字段直写)
    //   之前 V6.28 拆分后, Grid 子模型调 core?.sidebarSelection = .all / core?.filterState = .empty 直写
    //     Core 字段 (V6.28 design 强耦合, 2 处写 + 17 处读)
    //   V6.349 修: 加 2 个 setter, Grid 调 core?.setSidebarSelection(.all) 走封装
    //   V6.351 修: 加 2 个 computed bridge, Grid 调 core?.currentSidebarSelection / core?.currentFilterState 走封装
    //     17 处读全迁移 (8 Sidebar + 1 Navigation + 4 Visible query + 4 Visible hash)
    //   0 行为变化 (setter/computed 直接赋值/return, 等价直写直读, 加封装层为未来 SidebarSelection/FilterState
    //     改时不用改所有 caller, 只改 setter/computed 内部)

    /// V6.349: 子模型写封装 — Grid 调 core?.setSidebarSelection(.all) 替代 core?.sidebarSelection = .all
    ///   行为: 直接赋值 (等价), 0 业务行为变化
    func setSidebarSelection(_ selection: SidebarSelection?) {
        sidebarSelection = selection
    }

    /// V6.349: 子模型写封装 — Grid 调 core?.setFilterState(.empty) 替代 core?.filterState = .empty
    ///   行为: 直接赋值 (等价), 0 业务行为变化
    func setFilterState(_ state: FilterState) {
        filterState = state
    }

    // MARK: - V6.351 (D 候选 1-2 修正 follow-up — 读路径封装): 子模型读封装 computed bridge
    //   跟 V5.59-2 sidebarColumnWidth computed 范式一致 (Core 字段读走 Core computed, 不暴露字段直读)
    //   之前 V6.349 只封了 2 写路径 (setSidebarSelection / setFilterState), 17 处读仍直访 core?.sidebarSelection / core?.filterState
    //   V6.351 修: 加 2 个 computed bridge, caller 调 core?.currentSidebarSelection / core?.currentFilterState 走封装
    //   0 行为变化 (computed 直接 return 字段值, 等价直读, caller 原有 ?? .defaultValue fallback 保留)
    //   价值: 一致性 (读写都走封装) + future-proof (未来 SidebarSelection/FilterState 改时不用改所有 caller, 只改 computed 内部)

    /// V6.351: 子模型读封装 — Grid 调 core?.currentSidebarSelection 替代 core?.sidebarSelection
    ///   行为: 直接 return sidebarSelection 字段值 (等价), 0 业务行为变化
    var currentSidebarSelection: SidebarSelection? {
        sidebarSelection
    }

    /// V6.351: 子模型读封装 — Grid 调 core?.currentFilterState.folders 替代 core?.filterState.folders
    ///   行为: 直接 return filterState 字段值 (等价), 0 业务行为变化
    var currentFilterState: FilterState {
        filterState
    }

    // MARK: - [4] 错误处理 (V5.13 + V6.161 + V6.162 + V6.95.38)

    /// V5.13: Toast 队列
    /// V6.29.1: 加 undoAction 参数 — 破坏性操作可撤回 (Photos.app 范式)
    ///   实际 func 走 ContentViewModel+Toast.swift, 主 file 仅持字段
    /// V6.95.37: 总是替换队首 + 重新 schedule (per-photo toast 爆斗 → 1 次汇总)
    var toastQueue: [ToastInfo] = []
    var toastTask: Task<Void, Never>? = nil
    /// V6.95.38: 持久化 banner — ContentView 顶层 wire 到 MainLayoutView → StorageErrorBanner
    ///   banner 不自动消失, 含 retry + dismiss 按钮
    var storageErrorMessage: String? = nil
    /// V6.161 (C21 错误处理统一): fatal error alert 状态 — present(_:) .fatal severity 写入
    ///   ContentView+FatalAlert.swift fatalErrorAlert(model:) 监听 (V6.162 接线)
    ///   V6.341 修正: 之前 V6.161 stub 退化为 toast, V6.341 真正写 fatalErrorBinding
    ///   @ObservationIgnored — 单纯 binding 状态, 走 .alert(isPresented:) 不需要 @Observable 广播
    var _fatalErrorBinding: FatalErrorBinding? = nil

    // MARK: - V5.53: Core + Import funcs

    /// 切换当前排序方向
    func toggleSortDirection() {
        grid.sortOption = grid.sortOption.toggledDirection
    }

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
        // V6.347 (D #6 follow-up): init 一次传入 settings (跟 GridViewModel.init 范式一致)
        //   之前 V6.39.1: importVM() {} 无参 + self.importVM.settings = s 后置注入 (两段式)
        //   修法: ImportViewModel.init(settings: UserSettings) 接受 settings, 1 段式 init
        //   0 行为变化 (settings 实际永不为 nil, init 阶段注入跟 .settings 字段一致)
        self.importVM = ImportViewModel(settings: s)
        // weak back-ref (避免 retain cycle — ContentViewModel 持 grid/importVM strong, 它们持 core weak)
        self.grid.core = self
        self.importVM.core = self
        // wire toast callback (子模型的 toast 走 Core 的 enqueueToast)
        // V6.29.1: 加 undoAction 参数; 拆出 wireToastHandler 方法避免 init 内 inline 闭包 type-check timeout
        self.wireToastHandler { [weak self] message, type, duration, undoAction in
            guard let self else { return }
            self.enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
        }
    }
}
