//
//  ImportViewModel.swift
//  ImageGallery
//
//  V6.28.1 NEW: 从 ContentViewModel 拆出的 Import 业务模型
//    Import 业务 — 启动导入 / 拖入导入 / 重复检测 / 批量导入 / 进度跟踪
//    持 Core back-ref (weak) 用于 modelContext + Grid.currentFolder
//    + enqueueToastHandler closure 注入 — Core toast queue 不重复实现
//
//  拆分依据 (memory V6.28 follow-up):
//    ContentViewModel V6.28 后 642 行 → 拆 ImportViewModel (~200 行)
//    Import 业务独立 .onChange 追踪 progress → 不污染 Core observation graph
//    测试隔离: ImportViewModel 单测更聚焦 (progress callback / duplicate check / handleDrop)
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel / GridViewModel)
//    - weak var core (避免 retain cycle — ContentViewModel 持 importVM strong, importVM 持 core weak)
//    - Grid.currentFolder 经 core?.grid.currentFolder 访问 (避免持 grid 引用导致 chain)
//    - enqueueToastHandler closure 注入 — Core 的 toast 系统不重复实现
//
//  不在 ImportViewModel (仍 ContentViewModel):
//    - sidebarSelection / filterState / viewMode / window (Core)
//    - selection / visiblePhotos / batch ops / smartFolder (GridViewModel)
//    - toastQueue / undoManager / enqueueToast (Core services)
//
//  阶段:
//    - V6.28.1-1: skeleton + Import 业务抽取 ✓
//    - V6.28.1-2: caller files file-by-file 迁移 model.X → model.importVM.X
//    - V6.28.1-3: tests 迁移 + 验证 0 regression
//    - V6.163 (C21 follow-up): 5 个 import 散点 (L120 + handleBookmarkError 4 case + importPhotos 全失败) 改 present(_:)
//

import Foundation
import SwiftUI
import SwiftData
import ImageIO  // importPhotos 用 CGImageSource
import UniformTypeIdentifiers  // handleDrop fileURL promise
import os  // V6.95.2 C24: Logger.app.error for withAccess 抛未预期错误

/// V6.28.1: Import 业务模型 — 启动 / 拖入 / 重复检测 / 批量导入 / 进度
@MainActor
@Observable
final class ImportViewModel {
    /// V6.28.1: Core back-ref (weak 避免 retain cycle)
    ///   用途: modelContext + enqueueToast + grid.currentFolder
    @ObservationIgnored weak var core: ContentViewModel?

    /// V6.39.1: UserSettings back-ref — startImport 读 defaultImportLocation
    ///   跟 core 同样 weak pattern (避免 retain cycle)
    ///   ContentViewModel wire (跟 modelContext / undoManager 注入同一位置)
    @ObservationIgnored weak var settings: UserSettings?

    /// V6.28.1: toast callback — Core 的 enqueueToast (避免重复 toast queue 实现)
    /// V6.29.1: 加 undoAction 参数 (破坏性操作 Photos.app 撤销范式, 跟 GridViewModel 一致)
    @ObservationIgnored var enqueueToastHandler: (String, ToastView.ToastType, ToastInfo.Duration, _ undoAction: (() -> Void)?) -> Void = { _, _, _, _ in }

    // MARK: - Import 状态字段


    // MARK: - Init

    /// V6.28.1: ImportViewModel init — Core (ContentViewModel) 反向注入 weak ref
    init() {}

    // MARK: - 启动导入




}
