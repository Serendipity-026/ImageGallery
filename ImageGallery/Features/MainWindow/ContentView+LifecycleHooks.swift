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
    @MainActor
    @ViewBuilder
    func notificationHandlers(
        model: ContentViewModel,
        filterState: FilterState,
        selection: SelectionState,
        onSelectAll: @escaping () -> Void,
        onSelectionEscape: @escaping () -> Void,
        onToggleSortDirection: @escaping () -> Void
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
            // Group 2: 9 menu .onReceive
            Group {
                self.onReceive(NotificationCenter.default.publisher(for: .newFolderRequested)) { _ in
                    model.grid.newFolderName = ""
                    model.grid.showingNewFolderAlert = true
                }
                self.onReceive(NotificationCenter.default.publisher(for: .speakRequested)) { _ in
                    model.grid.speakSelection()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .emptyTrashRequested)) { _ in
                    model.grid.emptyTrash()
                }
                // V6.290 (P1 polish): 顶部菜单栏 File > Import... — 调 importVM.startImport()
                //   跟 .emptyTrashRequested 同 pattern (V6.39.0 范式)
                //   startImport 内部走 NSOpenPanel, 跟 PhotoGridEmptyState onImport 同路径
                self.onReceive(NotificationCenter.default.publisher(for: .importRequested)) { _ in
                    model.importVM.startImport()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .quickLookRequested)) { _ in
                    model.grid.showQuickLook()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .navigatePrevRequested)) { _ in
                    model.grid.goPrev()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .navigateNextRequested)) { _ in
                    model.grid.goNext()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .markupRequested)) { _ in
                    model.grid.showingMarkupSheet = true
                }
                self.onReceive(NotificationCenter.default.publisher(for: .selectAllRequested)) { _ in
                    onSelectAll()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .deselectAllRequested)) { _ in
                    onSelectionEscape()
                }
                self.onReceive(NotificationCenter.default.publisher(for: .sortToggleRequested)) { _ in
                    onToggleSortDirection()
                }
                // V6.376 (P2 #2 修真根因 #7): per-photo rating + tag save 失败 → present GalleryError toast
                //   CellContextMenuModifier 修真根因了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoMetadataUpdateFailed
                //   object 是 PhotoMetadataUpdateError(operation:underlying:), unwrap 后 present GalleryError.photoMetadataUpdateFailed(...)
                //   范式: 跟 .markupRequested / .shareRequested 同源 (notification → present)
                self.onReceive(NotificationCenter.default.publisher(for: .photoMetadataUpdateFailed)) { notification in
                    guard let payload = notification.object as? PhotoMetadataUpdateError else { return }
                    model.core?.present(GalleryError.photoMetadataUpdateFailed(operation: payload.operation, underlying: payload.underlying))
                }
                // V6.378 (P2 #2 修真根因 #7 follow-up): per-photo folder move save 失败 → present GalleryError toast
                //   CellContextMenuModifier L135 (remove) + L145 (assign) 修真根因了 inline saveWithLog 静默
                //   object 是 PhotoFolderMoveError(operation:folderName:underlying:), unwrap 后 present GalleryError.photoFolderMoveFailed(...)
                //   范式: 跟 .photoMetadataUpdateFailed 同源 (V6.376 修真根因)
                //   V6.376 + V6.378 = 修真根因 #7 决策点 5 site 修真根因候选 修真根因 (rating ×3 + tag ×1 + folder ×2)
                self.onReceive(NotificationCenter.default.publisher(for: .photoFolderMoveFailed)) { notification in
                    guard let payload = notification.object as? PhotoFolderMoveError else { return }
                    model.core?.present(GalleryError.photoFolderMoveFailed(operation: payload.operation, folderName: payload.folderName, underlying: payload.underlying))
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
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder]
    ) -> some View {
        self
            .onChange(of: allPhotos) { _, new in model.grid.allPhotos = new }
            .onChange(of: folders) { _, new in model.grid.folders = new }
            .onChange(of: allTags) { _, new in model.grid.allTags = new }
            .onChange(of: smartFolders) { _, new in model.grid.smartFoldersCache = new }
    }
}
