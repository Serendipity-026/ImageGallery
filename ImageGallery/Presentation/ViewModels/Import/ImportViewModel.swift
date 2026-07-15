//
//  ImportViewModel.swift
//  ImageGallery
//
//  Import business model for starting imports, drag-and-drop import,
//  duplicate detection, batch import, and progress tracking.
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel / GridViewModel)
//    - weak var core 避免 retain cycle
//    - Grid.currentFolder 经 core?.grid.currentFolder 访问 (避免持 grid 引用导致 chain)
//    - enqueueToastHandler closure 注入 — Core 的 toast 系统不重复实现
//
//  不在 ImportViewModel (仍 ContentViewModel / GridViewModel):
//    - sidebarSelection / filterState / viewMode / window (Core)
//    - selection / visiblePhotos / batch ops / smartFolder (GridViewModel)
//    - toastQueue / undoManager / enqueueToast (Core services)
//

import Foundation
import SwiftUI
import SwiftData

/// Import 业务模型 — 启动、拖入、重复检测、批量导入和进度。
@MainActor
@Observable
final class ImportViewModel {
    /// Core back-ref，用于 modelContext、toast 和 grid.currentFolder。
    @ObservationIgnored weak var core: ContentViewModel?

    /// UserSettings 引用；startImport 读取 defaultImportLocation 等导入设置。
    @ObservationIgnored let settings: UserSettings

    /// Toast callback injected by Core so Import does not own a separate toast queue.
    @ObservationIgnored var enqueueToastHandler: (String, ToastView.ToastType, ToastInfo.Duration, _ undoAction: (() -> Void)?) -> Void = { _, _, _, _ in }

    // MARK: - Import 状态字段

    /// 导入进度。
    var importProgress: ImportProgress? = nil
    var importDuplicateCheck: ImageImporter.DuplicateCheckResult? = nil
    var pendingImportURLs: [URL] = []
    var lastImportReport: ImportReport?
    /// 当前 import task；cancelImport 用它中断进行中的导入。
    @ObservationIgnored var currentImportTask: Task<Void, Never>?
    /// Every progress/result callback must match this token. A cancelled older
    /// task must never clear or overwrite the state of a newer import.
    @ObservationIgnored var activeImportOperationID: UUID?
    // MARK: - Init

    init(settings: UserSettings) {
        self.settings = settings
    }
    // MARK: - 启动导入 (在 +Core.swift)
    // MARK: - 重复检测 (在 +Core.swift)
    // MARK: - 实际导入 (在 +Core.swift)
    // MARK: - 拖入导入 (在 +Drop.swift)
}
