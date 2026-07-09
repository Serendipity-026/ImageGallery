//
//  ContentView+LifecycleHooks.swift
//  ImageGallery
//
//  V6.123.1: 抽 3 个 View modifier 工具到独立 file
//    - appLifecycleHooks: P3-9 (V3.6.13 + V5.59-2) onAppear + sidebarSelection/viewModeRaw .onChange
//    - notificationHandlers: V6.95.53.21 (P5+1 hotfix #21) 14 .onReceive + 1 .onChange, 3 Group 分组
//    - modelStateSync: V6.95.53.20 (P5+1 hotfix #20) 4 .onChange (allPhotos/folders/allTags/smartFolders) cache 推送
//    跟 V6.119-122 (ContentViewModel/GridViewModel/ImportViewModel/Settings) 同范式
//    跨 file extension 共享 private 成员 (Swift 5.10+ 允许)
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file + extension):
//    - SidebarSelection / Photo / Folder / Tag / SmartFolder (Models)
//    - ContentViewModel.sidebarSelection / model.grid.allPhotos/folders/allTags/smartFoldersCache
//    - NotificationCenter (AppKit) — AppleScript 5 个 .onReceive
//    - UserSettings (主 file back-ref, 不用直接访问)
//    - Logger.app (os.log)
//    - Copy.undo (i18n)
//    - 30 callback 通过 BodyActions struct 注入 (ContentView+BodyActions.swift)
//

import Foundation
import SwiftUI
import SwiftData
import os  // V6.95.53 (V-8 P1): Logger.app for AppleScript 通知 log

// V6.458.6 (P4 fix, 2026-07-06): 修 ContentView+LifecycleHooks.swift:203 static stored property 错
//   之前 V6.458.5: postGridChanged 的 debounceTask 是 extension View 的 static var stored
//     Swift 禁止 protocol extension 写 static stored property
//     报错: "Static stored properties not supported in protocol extensions"
//   修法: 把 debounceTask 移到 file-level private enum
//     - file-level enum (不是 protocol extension) 允许 static stored property
//     - postGridChanged() (extension View static func) 引用 GridDebounceStorage.task
//     - syncGridCache() 统一 @Query snapshot → model.grid cache + debounced refresh
//   行为 0 改: 100ms debounce 行为完全一致, 副作用、范式、注释全部保留
//   范式: 跟 V6.95.53 share request debounce (用 file-level LockBox) 一致
// V6.166.18 (P0 fix, 2026-07-06): 改用 @MainActor final class 替代 enum 静态属性
//   之前 V6.458.5 用 enum + static var, Swift 6 strict mode + Xcode 26.6 报
//     "Static stored properties not supported in protocol extensions" (实际是 enum 上的 static 被误报)
//   修法: @MainActor final class + private init, 用 class 实例的 static var — 范式: 跟 V6.95.53 ShareRequestLockBox 一致
@MainActor
private final class GridDebounceStorage {
    static var shared = GridDebounceStorage()
    var task: Task<Void, Never>?
    private init() {}
}

extension View {
    // P3-9 (dead parameter cleanup): 删 thumbnailSize + sortOption 2 个未用参数
    //   V3.6.13 viewModeRaw 改 computed property 后, thumbnailSize/sortOption 不再需要
    //     .onChange 手动同步 (computed property 自动响应 AppStorage)
    //   V5.59-2 改 settings 集成 + V5.52-4 搬到 model.grid, 这 2 个参数彻底无 reader
    //   删: 2 个参数 + caller 端对应传参 (ContentView+Lifecycle.swift:109/111)
    //   保留: 注释 (V3.6.13 / V5.59-2 业务背景) + 实际使用的 sidebarSelection/viewModeRaw/onAppear/onSidebarSelectionChange
    func appLifecycleHooks(
        sidebarSelection: SidebarSelection?,
        viewModeRaw: String,
        onAppear: @escaping () -> Void,
        onSidebarSelectionChange: @escaping (SidebarSelection?) -> Void
    ) -> some View {
        self
            .onAppear { onAppear() }
            // V3.6.13: viewModeRaw 通过 computed property 自动响应 AppStorage 变化
            .onChange(of: viewModeRaw) { _, _ in }
            .onChange(of: sidebarSelection) { _, new in onSidebarSelectionChange(new) }
    }

    /// V6.95.53.21 (P5+1 hotfix #21): 拆 14 .onReceive + 1 .onChange 到 notificationHandlers helper
    ///   修 ContentView+Lifecycle.swift:293:20 "unable to type-check" 错 (hotfix #20 撤銷拆解後 L293 錯回來)
    ///   根因: 14 .onReceive + 1 .onChange 全部 inline 在 contentBodyModifiers body, 加上前面 9 個 helper + .task
    ///     + 4 .onChange, 總計 30+ chained modifier, type-checker 推斷整個函數 body 超時
    ///   修: 拆到 notificationHandlers helper (跟 hotfix #12 同模式), 內部 15 個 closure modifier 拆 3 個
    ///     Group { } + self. 前綴降 type-check 推斷複雜度 (避免 hotfix #17 報 L194 opaque return 錯)
    ///   不拆 modelStateSync (hotfix #20 失敗的拆解), 保持 .onChange inline 在 contentBodyModifiers body
    ///   不使用 logAppleScript static func (hotfix #17 刪除時破壞引用), AppleScript 5 個 .onReceive 內
    ///     Logger.app.info/error 字符串插值 inline (closure 內, OSLogMessage interpolation 直接處理)
    ///   行為 0 改: notification 觸發邏輯 + log 輸出完全一致
    // V6.166.34.7: 加 @discardableResult — helper 返回 ModifiedContent chain (中间产物), Swift 6 strict mode 允许 discard
    @MainActor
    @discardableResult
    @ViewBuilder
    func notificationHandlers(
        model: ContentViewModel,
        filterState: FilterState,
        selection: SelectionState,
        onSelectionEscape: @escaping () -> Void
    ) -> some View {
        self
            // Group 1: 5 AppleScript .onReceive (含 Logger.app.info/error OSLogMessage interpolation)
            Group {
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptImportRequested)) { notification in
                    if let urls = notification.userInfo?["urls"] as? [URL], !urls.isEmpty {
                        model.importVM.runImportWithDuplicateCheck(urls: urls)
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptSearchRequested)) { notification in
                    if let query = notification.userInfo?["query"] as? String {
                        model.grid.searchText = query
                        Logger.app.info("V6.95.53: searchText \(query, privacy: .public)")
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptCreateFolderRequested)) { notification in
                    if let name = notification.userInfo?["name"] as? String {
                        let success = model.createFolderFromName(name)
                        if !success {
                            Logger.app.error("V6.95.53: createFolderFromName 失败 \(name, privacy: .public)")
                        }
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptAddTagRequested)) { notification in
                    if let name = notification.userInfo?["name"] as? String {
                        let count = model.grid.batchAddTag(name)
                        Logger.app.info("V6.95.53: batchAddTag \(name, privacy: .public) -> \(count) 张")
                    }
                }
                self.onReceive(NotificationCenter.default.publisher(for: .appleScriptSetRatingRequested)) { notification in
                    if let rating = notification.userInfo?["rating"] as? Int {
                        model.grid.batchSetRating(rating)
                    }
                }
            }
            // Group 2: lower-level save failure notifications
            Group {
                self.onReceive(NotificationCenter.default.publisher(for: .photoMetadataUpdateFailed)) { notification in
                    guard let payload = notification.object as? PhotoMetadataUpdateError else { return }
                    model.present(GalleryError.photoMetadataUpdateFailed(operation: payload.operation, underlying: payload.underlying))
                }
                // V6.378 (P2 #2 修复 #7 follow-up): per-photo folder move save 失败 → present GalleryError toast
                //   CellContextMenuModifier L135 (remove) + L145 (assign) 修正了 inline saveWithLog 静默
                //   object 是 PhotoFolderMoveError(operation:folderName:underlying:), unwrap 后 present GalleryError.photoFolderMoveFailed(...)
                //   范式: 跟 .photoMetadataUpdateFailed 同源 (V6.376 修正)
                //   V6.376 + V6.378 = 修正 #7 决策点 5 site 修复候选 (rating ×3 + tag ×1 + folder ×2)
                self.onReceive(NotificationCenter.default.publisher(for: .photoFolderMoveFailed)) { notification in
                    guard let payload = notification.object as? PhotoFolderMoveError else { return }
                    model.present(GalleryError.photoFolderMoveFailed(operation: payload.operation, folderName: payload.folderName, underlying: payload.underlying))
                }
            }
            // Group 3: 1 .onChange(of: filterState)
            Group {
                // access-scan: ignore closure_self_capture SwiftUI View struct idiomatic — onChange 协议闭包要求 some View 返回, 隐式 self 捕获, View struct 短生命周期无 retain cycle 风险
                self.onChange(of: filterState) { _, newState in
                    if !selection.isEmpty {
                        onSelectionEscape()
                    }
                }
            }
    }


    /// V6.95.53.20 (P5+1 hotfix #20): 拆 4 個 .onChange (allPhotos/folders/allTags/smartFolders) 到 modelStateSync helper
    ///   修 ContentView+Lifecycle.swift:195:10 "opaque return no statements" 错 (hotfix #18 修不徹底)
    ///   根因: 之前 hotfix #13-#19 多次拆解, 最終 hotfix #18 拆了 .task + 4 .onChange 到 modelStateSync, 但 hotfix #19
    ///     撤銷 + 加 logAppleScript 時破壞了結構, hotfix #20 重新做 modelStateSync 拆解
    ///   修: modelStateSync(model:allPhotos:folders:allTags:smartFolders:) -> some View 包裝 4 個 .onChange
    ///     contentBodyModifiers body 從 30+ chained modifier → 26 chained modifier (拆出 4 個 .onChange)
    ///   行為 0 改: onChange cache 推送邏輯完全一致
    // V6.424 (bug fix, 2026-07-05): 4 个 onChange 推送后 post gridModelDidChange
    //   根因: V6.423 同步推 model.grid.allPhotos 修了 .task 不跑的问题
    //     但 model.grid.{allPhotos,folders,allTags,smartFoldersCache} 全是 @ObservationIgnored (V6.28 范式)
    //     @ObservationIgnored 字段变化不触发 SwiftUI observation — PhotoGridView 通过 @Bindable 拿不到
    //     旧链: 写操作 (delete/move) → batchOps post .gridModelDidChange → PhotoGridView.onReceive → recomputePhotos
    //          但 @Query 首次 fetch 完成 → modelStateSync.onChange 推 cache → 没有 post → PhotoGridView 永远不知道
    //          后果: 重启后 PhotoGridView.photos 永远 [] → 误显示"还没有图片"空状态
    //   修法: modelStateSync 推 cache 后 post .gridModelDidChange
    //     PhotoGridView 已有 .onReceive(.gridModelDidChange) 链, 直接复用
    //     0 新增 modifier, 0 调用方改动
    //   副效益: smartFolders 等其他 @ObservationIgnored 字段变化也能触发 PhotoGridView 刷新 (之前漏)
    // V6.424.1 (bug fix, 2026-07-05): 抽 postGridChanged() helper 修 type-check timeout
    //   之前 V6.424: 4 个 .onChange 各拆 5 行 (push + post) + chained → Xcode 26.6 strict 报
    //     "compiler is unable to type-check this expression in reasonable time"
    //   修法: 抽 1 个 static helper (postGridChanged) 放 modelStateSync 上方, 4 个 onChange 回到单行
    //   跟 V6.95.53.20 / V6.95.53.21 (P5+1 hotfix) 范式一致: 拆 helper 降 type-check 复杂度
    // V6.458.5 (P2 fix, 2026-07-06): postGridChanged 加 100ms debounce
    //   之前: 每次 .onChange 立即 post, 用户狂点 sidebar +/- 创建/删除 smart folder 会
    //         在 1s 内触发 10+ 次 post → PhotoGridView recomputePhotos 跑 10+ 次, 浪费 CPU
    //   修法: debounce 100ms — 100ms 内的多次 post 合并成 1 次
    //     范式: 跟 V6.20.3 import throttle / V6.95.53 share request debounce 0.3s 一致
    //   副作用: 用户感知 100ms 延迟 (PhotoGridView 刷新稍晚 100ms) — 可忽略
    //   实现: 用全局静态 Task, 每次 postGridChanged 取消旧 task + 启新 task
    //         注意: postGridChanged 跟 modelStateSync 都是 static, 全局状态安全
    @MainActor
    static func postGridChanged() {
        GridDebounceStorage.shared.task?.cancel()
        // access-scan: ignore task_stored_without_weak_self scanner false positive: postGridChanged 是 static func, no self; closure body 引用 GridDebounceStorage.shared (singleton) + NotificationCenter.default (singleton), 0 self capture, retain cycle 风险 = 0. [weak self] 在 static func 不能用.
        GridDebounceStorage.shared.task = Task { @MainActor in
            // 100ms debounce — Photos 真版 startup 100ms 内多 photo 加载合并 1 次刷新
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        }
    }

    @MainActor
    static func syncGridCache(
        model: ContentViewModel,
        allPhotos: [Photo]? = nil,
        folders: [Folder]? = nil,
        allTags: [Tag]? = nil,
        smartFolders: [SmartFolder]? = nil
    ) {
        if let allPhotos {
            model.grid.allPhotos = allPhotos
        }
        if let folders {
            model.grid.folders = folders
        }
        if let allTags {
            model.grid.allTags = allTags
        }
        if let smartFolders {
            model.grid.smartFoldersCache = smartFolders
        }
        Self.postGridChanged()
    }

    @discardableResult
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder]
    ) -> some View {
        self
            // @Query snapshot changes sync into model.grid through one cache helper.
            // The helper owns the debounced grid refresh signal.
            .onChange(of: allPhotos) { _, new in
                Self.syncGridCache(model: model, allPhotos: new)
            }
            .onChange(of: folders) { _, new in
                Self.syncGridCache(model: model, folders: new)
            }
            .onChange(of: allTags) { _, new in
                Self.syncGridCache(model: model, allTags: new)
            }
            .onChange(of: smartFolders) { _, new in
                Self.syncGridCache(model: model, smartFolders: new)
            }
    }
}
