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
    ///   用法: core?.sidebarSelection = .all (resetFilters)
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

    // MARK: - Grid 业务字段


    // MARK: - V5.52-7: @Query 缓存 (view 通过 .onChange 推过来)

    @ObservationIgnored var allPhotos: [Photo] = []
    @ObservationIgnored var folders: [Folder] = []
    @ObservationIgnored var allTags: [Tag] = []
    /// P4.1.1: smartFolders cache — 跟 allPhotos/folders/allTags 同 pattern
    ///   ContentView .onChange(of: smartFolders) 推送; createSmartFolder 用 max+1 算 order
    @ObservationIgnored var smartFoldersCache: [SmartFolder] = []

    // MARK: - Sidebar 派生 flag (读 core.sidebarSelection)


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

