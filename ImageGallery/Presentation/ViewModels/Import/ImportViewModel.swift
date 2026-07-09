//
//  ImportViewModel.swift
//  ImageGallery
//
//  V6.28.1: Import 业务模型 (从 ContentViewModel 拆出)
//    Import 业务 — 启动导入 / 拖入导入 / 重复检测 / 批量导入 / 进度跟踪
//    持 Core back-ref (weak) 用于 modelContext + Grid.currentFolder
//    + enqueueToastHandler closure 注入 — Core toast queue 不重复实现
//
//  V6.121 阶段 (audit C11 续作 — ViewModel 收口 3 大块):
//    - V6.121.1: 抽业务 property (importProgress/importDuplicateCheck/pendingImportURLs/currentImportTask)
//      + 拖入业务 (supportedImageExtensions/handleDrop/expandFolders) → +Properties/+Drop.swift
//    - V6.121.2: 抽 3 段核心 import 业务 (启动导入 / 重复检测 / 实际导入) → +Core.swift
//    - V6.121.3: 主 file 收口 — 留顶部 back-ref + 5 个 MARK 占位 + init
//    主 file 369 -> 49 (-87%)
//    跨 4 file 分散职责 (+Properties / +Drop / +Core), 0 业务逻辑改动, 0 access control 调整
//
//  拆分依据 (memory V6.28 follow-up):
//    ContentViewModel V6.28 后 642 行 → 拆 ImportViewModel (~200 行)
//    Import 业务独立 .onChange 追踪 progress → 不污染 Core observation graph
//    测试隔离: ImportViewModel 单测更聚焦 (progress callback / duplicate check / handleDrop)
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel / GridViewModel)
//    - weak var core / weak var settings (避免 retain cycle)
//    - Grid.currentFolder 经 core?.grid.currentFolder 访问 (避免持 grid 引用导致 chain)
//    - enqueueToastHandler closure 注入 — Core 的 toast 系统不重复实现
//
//  不在 ImportViewModel (仍 ContentViewModel / GridViewModel):
//    - sidebarSelection / filterState / viewMode / window (Core)
//    - selection / visiblePhotos / batch ops / smartFolder (GridViewModel)
//    - toastQueue / undoManager / enqueueToast (Core services)
//
//  阶段历史:
//    - V6.28.1-1: skeleton + Import 业务抽取 ✓
//    - V6.28.1-2: caller files file-by-file 迁移 model.X → model.importVM.X
//    - V6.28.1-3: tests 迁移 + 验证 0 regression
//    - V6.163 (C21 follow-up): 5 个 import 散点改 present(_:)
//

import Foundation
import SwiftUI
import SwiftData

/// V6.28.1: Import 业务模型 — 启动 / 拖入 / 重复检测 / 批量导入 / 进度
@MainActor
@Observable
final class ImportViewModel {
    /// V6.28.1: Core back-ref (weak 避免 retain cycle)
    ///   用途: modelContext + enqueueToast + grid.currentFolder
    @ObservationIgnored weak var core: ContentViewModel?

    /// V6.39.1: UserSettings 引用 — startImport 读 defaultImportLocation
    /// V6.347 (D #6 follow-up): weak var → let, 跟 GridViewModel.settings 范式一致
    ///   之前 V6.28.1: weak var 假设 UserSettings 可能被释放 (防 retain cycle)
    ///   实际: ContentViewModel.settings 是 let strong (init 注入), UserSettings 永不被释放
    ///   weak var 导致: 7 处 caller 用 settings?.X optional chain (冗余防御)
    ///   V6.347 修: let 强引用 + init 阶段一次注入 (跟 GridViewModel.init 注入一致)
    ///   行为: 0 行为变化 (settings 实际永不为 nil, let 后 7 处 settings?.X 简化 settings.X)
    @ObservationIgnored let settings: UserSettings

    /// V6.28.1: toast callback — Core 的 enqueueToast (避免重复 toast queue 实现)
    /// V6.29.1: 加 undoAction 参数 (破坏性操作 Photos.app 撤销范式, 跟 GridViewModel 一致)
    @ObservationIgnored var enqueueToastHandler: (String, ToastView.ToastType, ToastInfo.Duration, _ undoAction: (() -> Void)?) -> Void = { _, _, _, _ in }

    // MARK: - Import 状态字段 (V6.169.1: 4 stored 从 +Properties.swift 搬回, Swift 禁止 extension stored)
    /// V3.6 导入进度 (V5.53 搬过来——startImport/importPhotos 都需要)
    var importProgress: ImportProgress? = nil
    var importDuplicateCheck: ImageImporter.DuplicateCheckResult? = nil
    var pendingImportURLs: [URL] = []
    var lastImportReport: ImportReport?
    // V6.96.10 (P0-3): 当前 import Task 引用 — cancelImport 用来中断跑了一半的导入
    //   之前 V6.28.1: Task 是 fire-and-forget,UI 无 cancel 入口
    //   改造: startImport/runImportWithDuplicateCheck 启动时存 Task,importPhotos 完成后清
    //   取消时 task.cancel() → importPhotos 内部 checkCancellation → 退出
    @ObservationIgnored var currentImportTask: Task<Void, Never>?  // V6.169.11: internal 跨 +Core 访问 (cancelImport 调)
    // MARK: - Init
    /// V6.347 (D #6 follow-up): init 接受 settings 参数 (跟 GridViewModel.init 注入一致)
    ///   之前 V6.28.1: init() {} 无参, settings 后置注入 (V6.39.1 加 self.importVM.settings = s)
    ///   V6.347 修正: init 段两段式不一致 (grid init 一次传 settings / importVM init + 后置)
    ///   行为: 0 行为变化 (settings 实际永不为 nil, init 阶段注入跟 .settings 字段一致)
    init(settings: UserSettings) {
        self.settings = settings
    }
    // MARK: - 启动导入 (在 +Core.swift)
    // MARK: - 重复检测 (在 +Core.swift)
    // MARK: - 实际导入 (在 +Core.swift)
    // MARK: - 拖入导入 (在 +Drop.swift)
}
