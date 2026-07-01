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

    /// V3.6.13: viewMode 包装 (从 viewModeRaw 字符串解析)
    var viewMode: ViewMode {
        get { ViewMode(rawValue: settings.viewModeRaw) ?? .grid }
        set {
            settings.viewModeRaw = newValue.rawValue
            // V6.22.6 (Bug 1): 反向同步 layoutMode — 修 "工具栏模式跟实际视图不同步" bug
            switch newValue {
            case .list:     self.layoutMode = .list
            case .grid:     self.layoutMode = .squareFit
            case .timeline: break  // timeline 不动 layoutMode
            }
        }
    }

    /// V3.6.22: 外观模式
    var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: settings.appearanceMode) ?? .system
    }

    /// V4.13.0: 强调色 (从 accentColorID 解析)
    var accentColor: AccentColor {
        AccentColor(rawValue: settings.accentColorID) ?? .system
    }

    /// V5.17: 缩略图布局模式 (从 storedLayoutModeRaw 解析)
    var layoutMode: ThumbnailLayoutMode {
        get { ThumbnailLayoutMode(rawValue: settings.thumbnailLayoutMode) ?? .defaultValue }
        set { settings.thumbnailLayoutMode = newValue.rawValue }
    }

    // MARK: - 列宽约束

    // P3-9 (dead code cleanup): 删 5 个 width const (sidebarMinWidth/sidebarMaxWidth/
    //   detailMinWidth/detailMaxWidth/contentMinWidth)
    //   0 reader 跨全项目; V6.62 NavigationSplitView 改造后 MainSplitView 用 hardcoded 数字
    //   ContentView 5 个 const 同步删 (同 P3-9 commit)
    //   保留: MARK 注释 — V3.5.12 / V6.62 / V6.95.51 业务历史可见

    // MARK: - V5.53: Core + Import funcs

    /// V4.11.0: 检查 Application Support/ImageGallery/Photos/ 目录可写性
    func checkStorage() {
        if PhotoStorage.shared.verifyStorage() {
            storageErrorMessage = nil
        } else {
            storageErrorMessage = Copy.storageError
        }
    }

    /// V6.95.53 (V-7.5 扩展): 消费 URL scheme pending photo ID
    ///   - 来源: ImageGalleryApp.handleOpenURL 解析 imagegallery://open?photoId=UUID 后写入 UserDefaults "V6.95.53.pendingPhotoId"
    ///   - 时机: ContentView onAppear (contentBodyModifiers 启动钩子) — 此时 modelContext + grid.visiblePhotos 已就绪
    ///   - 行为:
    ///     1. 读 UserDefaults key
    ///     2. 在 grid.visiblePhotos 找匹配 UUID
    ///     3. 找到 -> grid.selection = .selectingSingle(photo.id) (跟 goPrev/goNext / QuickLook 同 selection 真相源)
    ///     4. 找不到 -> log warning + toast 提示 (避免静默失败)
    ///     5. 总是删 key (one-shot: 每个 URL scheme 调用最多消费一次)
    ///   - UX: 找不到时弹 toast "未找到照片" (跟 macOS 真版 Photos "Open URL" 失败行为对齐)
    ///   - 跨重启: key 持久化, 用户 app 关闭再开 imagegallery://open?photoId=X 仍生效
    ///   - 风险 0: 读 + 删 UserDefaults, 跟其他 .pendingXxx key 同 pattern
    func consumePendingPhotoId() {
        let key = "V6.95.53.pendingPhotoId"
        guard let raw = UserDefaults.standard.string(forKey: key),
              let photoId = UUID(uuidString: raw) else {
            // key 不存在 / 格式非法 -> no-op (避免 stale key 干扰后续启动)
            if UserDefaults.standard.string(forKey: key) != nil {
                UserDefaults.standard.removeObject(forKey: key)
            }
            return
        }
        // 找到 photo (在当前 visible 视图内 — Library/Folder/Tag/Smart Folder/Duplicates 等)
        if let photo = grid.visiblePhotos.first(where: { $0.id == photoId }) {
            grid.selection = grid.selection.selectingSingle(photo.id)
            Logger.app.info("V6.95.53: consumed pendingPhotoId \(photoId, privacy: .public) — selected")
        } else {
            // photo 不在当前视图 (被 filter 隐藏 / 已删 / 回收站)
            // 不切 sidebar (避免改用户当前 filter), 弹 toast 提示
            enqueueToast(Copy.pendingPhotoNotFound, type: .warning)
            Logger.app.warning("V6.95.53: pendingPhotoId \(photoId, privacy: .public) not in visiblePhotos — toast")
        }
        // one-shot: 无论成功失败都删 key — 避免下次启动重复消费
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// ⌘N 触发的创建文件夹
    func createFolderFromAlert() {
        let trimmed = grid.newFolderName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return }
        let folder = Folder(name: trimmed)
        modelContext.insert(folder)
        modelContext.saveWithLog()
        // V6.08: 存 UUID 而非 @Model 引用
        sidebarSelection = .folder(folder.id)
    }

    /// V6.95.53 (V-8 P2): AppleScript "create folder" — 跳过 alert, 直接用传入 name
    ///   跟 createFolderFromAlert 同样 pattern (insert + save + auto-select)
    ///   区别: 不读 grid.newFolderName (UI 状态), 用 explicit parameter
    ///   失败: 空 name / modelContext nil → return false (AppleScript 端会判定)
    ///   返回: true (成功) / false (失败)
    @discardableResult
    func createFolderFromName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return false }
        let folder = Folder(name: trimmed)
        modelContext.insert(folder)
        modelContext.saveWithLog()
        // 跟 createFolderFromAlert 一样, auto-select 新 folder
        sidebarSelection = .folder(folder.id)
        Logger.app.info("V6.95.53: createFolderFromName \(trimmed, privacy: .public) — success")
        return true
    }

    /// P4.1.1: 创建智能文件夹 — V1 简化: 不走 undo (跟 Folder create 一致)
    ///   auto-select 跟 Photos.app Smart Album 范式一致
    func createSmartFolder(name: String, iconName: String, filterState: FilterState) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let modelContext else { return }
        let nextOrder = (grid.smartFoldersCache.map(\.order).max() ?? -1) + 1
        let sf = SmartFolder(
            name: trimmed,
            iconName: iconName,
            filterState: filterState,
            order: nextOrder
        )
        modelContext.insert(sf)
        modelContext.saveWithLog()
        // P4.1.1: auto-select 刚创建的 smart folder
        sidebarSelection = .smartFolder(sf.id)
    }

    /// V6.96.17 (P0-2): sidebar 导航 back — Photos 真版 toolbar back button 范式
    ///   backStack pop 一个 → sidebarSelection = 它
    ///   之前 sidebarSelection 推入 forwardStack (用户可以 forward 回到刚 back 的)
    ///   行为 0 改 — 只动 2 个栈, sidebarSelection 走同 setter
    func goBack() {
        guard let prev = backStack.popLast() else { return }
        if let current = sidebarSelection {
            forwardStack.append(current)
        }
        isNavigating = true
        sidebarSelection = prev
        isNavigating = false
    }

    /// V6.96.17 (P0-2): sidebar 导航 forward — Photos 真版 toolbar forward button 范式
    ///   forwardStack pop 一个 → sidebarSelection = 它
    ///   之前 sidebarSelection 推入 backStack
    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = sidebarSelection {
            backStack.append(current)
        }
        isNavigating = true
        sidebarSelection = next
        isNavigating = false
    }

    /// V6.96.17 (P0-2): 记录 sidebar 访问历史 — ContentView 调
    ///   每次用户主动切 sidebar section, push 旧值到 backStack, 清 forwardStack
    ///   主动切: back/forward button 不算 (它们直接 pop 不 push)
    ///   Photos 真版: 切 sidebar section push 到 history, back 按钮能回退
    func pushSidebarHistory(_ oldSelection: SidebarSelection?) {
        // backStack 不爆栈 — 最多 50 个 (够日常用, 防止 memory)
        if backStack.count >= 50 { backStack.removeFirst() }
        backStack.append(oldSelection)
        forwardStack.removeAll()
    }

    /// 切换当前排序方向
    func toggleSortDirection() {
        grid.sortOption = grid.sortOption.toggledDirection
    }

    /// V5.13: Toast 队列
    /// V6.29.1: 加 undoAction 参数 — 破坏性操作可撤回 (Photos.app 范式)
    ///   undoAction 同时 push 到 ImageGalleryUndoManager (⌘Z 也能撤销同一操作)
    func enqueueToast(
        _ message: String,
        type: ToastView.ToastType = .info,
        duration: ToastInfo.Duration = .normal,
        undoAction: (() -> Void)? = nil
    ) {
        let info = ToastInfo(message: message, type: type, duration: duration, undoAction: undoAction)
        // V6.95.37 (comprehensive audit K.1.1): 总是替换队首 + 重新 schedule
        //   之前: if count == 1 schedule (count==2 不 schedule, 新 toast 排队等旧 dismiss)
        //   用户感知: 第 2/N 个 toast 入队后不立即显示, 旧 toast 剩余 duration 才轮到
        //   修复: 总是 removeFirst 替换队首 + append 新 toast + scheduleDismiss
        //   - 新 toast 立即显示 (queue.first 立即是 info)
        //   - 旧 toast 被替换 (Photos 真版行为, 跟系统 Notification 一致)
        //   - scheduleDismiss 内部 toastTask?.cancel() 覆盖旧 task
        if !toastQueue.isEmpty {
            toastQueue.removeFirst()
        }
        toastQueue.append(info)
        scheduleDismiss(after: info.duration.seconds)
    }

    /// V5.13: dismiss task 单点维护
    func scheduleDismiss(after seconds: TimeInterval) {
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, !toastQueue.isEmpty else { return }
            toastQueue.removeFirst()
            if let next = toastQueue.first {
                scheduleDismiss(after: next.duration.seconds)
            }
        }
    }

    /// V6.21.1 (Phase 1.2 UX polish): 用户主动 dismiss toast (close button)
    func scheduleDismissToast() {
        toastTask?.cancel()
        toastTask = nil
        guard !toastQueue.isEmpty else { return }
        toastQueue.removeFirst()
        if let next = toastQueue.first {
            scheduleDismiss(after: next.duration.seconds)
        }
    }

    /// 兼容旧 showToast 调用
    /// V6.29.1: 支持 undoAction (透传给 enqueueToast)
    func showToast(
        _ message: String,
        type: ToastView.ToastType = .info,
        duration: ToastInfo.Duration = .normal,
        undoAction: (() -> Void)? = nil
    ) {
        enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
    }

    // V6.95.1: 沉浸式视图内删除当前 photo
    //   跟 grid.deleteSinglePhoto 区别:
    //     - 走当前 immersive photo (currentIndex snapshot), 不是 grid selection
    //     - 不依赖 singleSelectedPhoto 状态 (immersive view 期间 grid selection 可能清空)
    //   行为: RecycleBinService.recycle (跟主流程一致) + 显示 toast + 同步 push undo
    //   删完不自动 dismiss (用户可能想继续翻看剩余照片), 改 currentIndex 由 ImmersivePhotoView 自己处理
    func immersiveDelete(photo: Photo) {
        // V6.95.1: 走 RecycleBinService.recycle — 返回 Void, saveWithLog 失败通过 service.onError 上抛
        //   之前误以为 recycle 返回 Bool (像 performOnSelectedTrash), 实际签名是 Void
        //   错误已通过 onError: { msg in showToast(msg, type: .error) } 走 toast 通道, 此处不需再 guard
        guard let modelContext else { return }
        // V6.95.1: RecycleBinService.onError 是 (Error) -> Void, 跟 showToast(_ message: String) 不匹配
        //   走 String(describing:) 转换 — 简单粗暴但够用, 错误信息来自 SwiftData save 失败的 description
        let service = RecycleBinService(
            storage: .shared,
            modelContext: modelContext,
            onError: { [weak self] err in self?.showToast(String(describing: err), type: .error) }
        )
        service.recycle(photo)
        let capturedPhoto = photo
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            guard let modelContext = self.modelContext else { return }
            RecycleBinService(storage: .shared, modelContext: modelContext).restore(capturedPhoto)
        }
        undoManager.registerUndoOnly(description: Copy.undoDeleteOne, undo: undo)
        // V6.95.1: 显式参数标签 — enqueueToast 4 个参数全部命名, 避免类型推断歧义
        //   .info / .normal 是不同 enum case 但都在 model namespace 下, 位置参数推断有时失败
        enqueueToast(
            Copy.movedToRecycleBin(1, retentionDays: settings.trashRetentionDays),
            type: .info,
            duration: .normal,
            undoAction: undo
        )
    }

    /// ─── 启动时清理过期回收站项（V3.6 NEW）───
    func purgeExpiredTrashOnStartup() {
        let days = TrashRetentionDays(rawValue: settings.trashRetentionDays) ?? .defaultValue
        guard let modelContext else { return }
        let service = RecycleBinService(storage: .shared, modelContext: modelContext)
        service.purgeExpired(retentionDays: days.rawValue)
    }

    // MARK: - V6.28.1: 导入业务 (startImport/handleDropImport/importPhotos) 迁 ImportViewModel

    // MARK: - SidebarSelection 序列化 (V3.6 启动恢复)

    /// 序列化 SidebarSelection
    func serializeSelection(_ selection: SidebarSelection?) -> String {
        guard let selection = selection else { return "all" }
        switch selection {
        case .all: return "all"
        case .unfiled: return "unfiled"
        case .duplicates: return "duplicates"
        case .recent7Days: return "recent7Days"
        case .largeFiles: return "largeFiles"
        // V6.08: UUID 字符串 (之前 .folder(Folder) 序列化为 f.id.uuidString)
        case .folder(let id): return "folder:\(id.uuidString)"
        case .tag(let id): return "tag:\(id.uuidString)"
        case .recentlyDeleted: return "recentlyDeleted"
        // P4.1: 智能文件夹 UUID 字符串 (跟 folder/tag 一样模式, "smartFolder:" 前缀)
        case .smartFolder(let id): return "smartFolder:\(id.uuidString)"
        }
    }

    /// 恢复 SidebarSelection
    func restoreSelection(_ key: String) -> SidebarSelection? {
        guard let modelContext else { return nil }
        switch key {
        case "all": return .all
        case "unfiled": return .unfiled
        case "duplicates": return .duplicates
        case "recent7Days": return .recent7Days
        case "largeFiles": return .largeFiles
        case "recentlyDeleted": return .recentlyDeleted
        default:
            if key.hasPrefix("folder:") {
                let uuidStr = String(key.dropFirst(7))
                if let uuid = UUID(uuidString: uuidStr) {
                    // V6.08: 存 UUID 而非 @Model 引用——folder 不存在时 sidebarSelection 失效
                    return .folder(uuid)
                }
            }
            if key.hasPrefix("tag:") {
                let uuidStr = String(key.dropFirst(4))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .tag(uuid)
                }
            }
            // P4.1: 智能文件夹恢复 (跟 folder/tag 同样 UUID 模式)
            if key.hasPrefix("smartFolder:") {
                let uuidStr = String(key.dropFirst(12))
                if let uuid = UUID(uuidString: uuidStr) {
                    return .smartFolder(uuid)
                }
            }
            return .all
        }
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
    /// P3-11: 删 WindowViewModel 创建 (整文件 dead, 0 业务 caller since V6.74.2)
    /// V6.29.1: wireToastHandler 拆出 — 避免 Swift type-checker 在 init 内 inline 闭包 timeout
    init(settings: UserSettings? = nil) {
        let s = settings ?? UserSettings()
        let um = ImageGalleryUndoManager()
        self.settings = s
        self.undoManager = um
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
