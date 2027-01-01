//
//  ImportViewModel.swift
//  ImageGallery
//
//  Import business model for starting imports, drag-and-drop import,
//  duplicate detection, batch import, and progress tracking.
//
//  关键约束:
//    - @MainActor + @Observable + final class (同 ContentViewModel / GridViewModel)
//    - Dependencies 只暴露导入需要的上下文、目标相簿和错误出口
//    - Dependencies 同时提供错误和 Toast 输出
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
    struct Dependencies {
        struct Context {
            let modelContext: @MainActor () -> ModelContext?
            let currentFolder: @MainActor () -> Folder?

            static let disconnected = Context(
                modelContext: { nil },
                currentFolder: { nil }
            )
        }

        struct Feedback {
            let presentError: GalleryErrorSink
            let enqueueToast: ToastSink

            static let disconnected = Feedback(
                presentError: .disconnected,
                enqueueToast: .disconnected
            )
        }

        let context: Context
        let feedback: Feedback

        static let disconnected = Dependencies(
            context: .disconnected,
            feedback: .disconnected
        )
    }

    /// Narrow collaboration boundary supplied by the owning window model.
    @ObservationIgnored var dependencies: Dependencies

    /// UserSettings 引用；startImport 读取 defaultImportLocation 等导入设置。
    @ObservationIgnored let settings: UserSettings

    /// App-managed originals storage supplied by the owning window model.
    @ObservationIgnored let photoStorage: PhotoStorage

    @ObservationIgnored var webDownload: @Sendable (WebImageImportRequest) async throws -> URL = WebImageDownloadService.download

    /// Window-scoped operation state. Public compatibility bridges below keep
    /// views and callers independent from this container's implementation.
    let sessionState = ImportSessionState()

    // MARK: - Import 状态字段

    /// 导入进度。
    var importProgress: ImportProgress? {
        get { sessionState.progress }
        set {
            // A late progress callback cannot turn a cancellation back into a running job.
            guard sessionState.progress?.isCancelling != true || newValue == nil else { return }
            sessionState.progress = newValue
        }
    }
    var importDuplicateCheck: ImageImporter.DuplicateCheckResult? {
        get { sessionState.duplicateCheck }
        set { sessionState.duplicateCheck = newValue }
    }
    var pendingImportURLs: [URL] {
        get { sessionState.pendingURLs }
        set { sessionState.pendingURLs = newValue }
    }
    var lastImportReport: ImportReport? {
        get { sessionState.lastReport }
        set { sessionState.lastReport = newValue }
    }
    var importSessionSourceURLs: [URL] {
        get { sessionState.sourceURLs }
        set { sessionState.sourceURLs = newValue }
    }
    var importSessionStartedAt: Date? {
        get { sessionState.startedAt }
        set { sessionState.startedAt = newValue }
    }
    /// 当前 import task；cancelImport 用它中断进行中的导入。
    var currentImportTask: Task<Void, Never>? {
        get { sessionState.task }
        set { sessionState.task = newValue }
    }
    /// Every progress/result callback must match this token. A cancelled older
    /// task must never clear or overwrite the state of a newer import.
    var activeImportOperationID: UUID? {
        get { sessionState.activeOperationID }
        set { sessionState.activeOperationID = newValue }
    }
    // MARK: - Init

    init(
        settings: UserSettings,
        photoStorage: PhotoStorage = .shared,
        dependencies: Dependencies = .disconnected
    ) {
        self.settings = settings
        self.photoStorage = photoStorage
        self.dependencies = dependencies
    }
    // MARK: - 启动导入 (在 +Core.swift / Web/ImportWebCoordinator.swift)
    // MARK: - 重复检测 (在 +Operations.swift / +Duplicates.swift)
    // MARK: - 实际导入 (在 +Execution.swift)
    // MARK: - 拖入导入 (在 +Drop.swift)
    // MARK: - 会话开始与收尾 (在 +Session.swift)
}
