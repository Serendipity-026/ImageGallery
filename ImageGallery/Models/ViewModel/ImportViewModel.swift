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

    /// V3.6 导入进度 (V5.53 搬过来——startImport/importPhotos 都需要)
    var importProgress: ImportProgress? = nil
    var importDuplicateCheck: ImageImporter.DuplicateCheckResult? = nil
    var pendingImportURLs: [URL] = []

    // V6.96.10 (P0-3): 当前 import Task 引用 — cancelImport 用来中断跑了一半的导入
    //   之前 V6.28.1: Task 是 fire-and-forget,UI 无 cancel 入口
    //   改造: startImport/runImportWithDuplicateCheck 启动时存 Task,importPhotos 完成后清
    //   取消时 task.cancel() → importPhotos 内部 checkCancellation → 退出
    @ObservationIgnored private var currentImportTask: Task<Void, Never>?

    // MARK: - Init

    /// V6.28.1: ImportViewModel init — Core (ContentViewModel) 反向注入 weak ref
    init() {}

    // MARK: - 启动导入

    /// ─── 启动导入 ───
    /// V6.39.1: 优先用 settings.defaultImportLocation (LibrarySettingsView 选过的文件夹)
    ///   如果有值且目录仍存在 → 直接 collect + 导入 (跳过 NSOpenPanel)
    ///   如果目录已被移动/删除 → fallback NSOpenPanel + toast 提示用户重新选
    func startImport() {
        // V6.22.10 (XCUITest): launch arg bypass NSOpenPanel
        if let dir = uitestImportDirectory {
            let urls = collectImageURLs(in: dir)
            if !urls.isEmpty {
                importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
                runImportWithDuplicateCheck(urls: urls)
            }
            return
        }

        // V6.95.2 (audit C24): 优先用 settings.importLocationBookmark — security-scoped
        //   旧 V6.39.1 defaultImportLocation: String? 字段保留 (8 处 call site 兼容),
        //   但这里只信任 bookmark (沙盒下绝对路径已不稳); 旧 string 仅作 fallback 提示
        if let bookmarkData = settings?.importLocationBookmark {
            do {
                let urls = try SecurityScopedBookmark.withAccess(bookmarkData) { url in
                    collectImageURLs(in: url.path)
                }
                if !urls.isEmpty {
                    // V6.95.2: 顺手把 resolved path 缓存, SettingsView 显示用
                    if let resolved = try? SecurityScopedBookmark.resolve(data: bookmarkData) {
                        settings?.importLocationResolvedPath = resolved.url.path
                    }
                    importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
                    runImportWithDuplicateCheck(urls: urls)
                    return
                }
                // 目录存在但无图片 — 走 NSOpenPanel 让用户选别的
            } catch let error as SecurityScopedBookmarkError {
                handleBookmarkError(error)
            } catch {
                Logger.app.error("V6.95.2 importLocationBookmark withAccess 抛未预期错误: \(String(describing: error), privacy: .public)")
            }
        } else if settings?.defaultImportLocation != nil {
            // V6.95.2: 旧 string 还有值但 bookmark 没有 — 走 V6.39.1 兜底
            //   通常意味着 init() migration 失败 (沙盒下旧路径已失效)
            //   清掉旧 string + toast 提示 + 走 NSOpenPanel
            // V6.163 (C21 follow-up): 改 present(GalleryError.importLocationUnavailable(reason:)) 收口
            //   行为等价: .transient → enqueueToast(Copy.importLocationMissingMessage, .warning, .normal, nil)
            settings?.defaultImportLocation = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .missing))
        }

        let panel = NSOpenPanel()
        panel.title = Copy.importPanelTitle
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.image]

        guard panel.runModal() == .OK else { return }

        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: panel.urls)
    }

    // V6.95.2 (audit C24): bookmark 4 种错误分类处理
    //   区分 .noPermission / .stale / .invalidData / .unknown 走不同路径:
    //   - .stale: 清掉 bookmark + 显示 importLocationMissingMessage (跟旧 string 路径一致)
    //   - .noPermission: 保留 bookmark (用户可能下次重启就授权) + 显示权限被拒 toast
    //   - .invalidData: 清掉 bookmark (data 损坏, 留着无意义) + 显示损坏 toast
    //   - .unknown: 保留 bookmark + 通用错误 toast
    /// V6.95.2 (audit C24): bookmark 4 种错误分类处理
    ///   区分 .noPermission / .stale / .invalidData / .unknown 走不同路径:
    ///   - .stale: 清掉 bookmark + 显示 importLocationMissingMessage (跟旧 string 路径一致)
    ///   - .noPermission: 保留 bookmark (用户可能下次重启就授权) + 显示权限被拒 toast
    ///   - .invalidData: 清掉 bookmark (data 损坏, 留着无意义) + 显示损坏 toast
    ///   - .unknown: 保留 bookmark + 通用错误 toast
    /// V6.163 (C21 follow-up): 4 case 改 core?.present(GalleryError.importLocationUnavailable(reason:)) 收口
    ///   行为等价: .transient → enqueueToast(X, .warning, .normal, nil) — 4 case 走 4 个 reason
    private func handleBookmarkError(_ error: SecurityScopedBookmarkError) {
        switch error {
        case .stale:
            // V6.95.2: stale 时 bookmark 还能 resolve, 但 URL 已变 — 清掉让用户重选
            //   跟旧 V6.39.1 "目录不存在" 走同一条 toast 文案 (语义一致: 位置失效)
            settings?.importLocationBookmark = nil
            settings?.importLocationResolvedPath = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .stale))
        case .noPermission:
            // V6.95.2: 权限被拒 (TCC 拒绝) — 保留 bookmark, 用户重启或系统设置改权限后还能用
            core?.present(GalleryError.importLocationUnavailable(reason: .permissionDenied))
        case .invalidData:
            // V6.95.2: bookmark data 损坏 (罕见, 升级系统或迁移出错) — 清掉
            settings?.importLocationBookmark = nil
            settings?.importLocationResolvedPath = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .invalidData))
        case .unknown:
            // V6.95.2: 未知错误 — 保留 bookmark (下次可能成功), 但给通用错误提示
            core?.present(GalleryError.importLocationUnavailable(reason: .unknown))
        }
    }

    // V6.22.10 (XCUITest): launch arg 解析 helper
    private var uitestImportDirectory: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    // V6.22.10 (XCUITest): 读目录里所有图片 URL
    private func collectImageURLs(in dirPath: String) -> [URL] {
        let dir = URL(fileURLWithPath: dirPath)
        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"]
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        return contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
    }

    /// V3.6.24: 扫现有 photo + 算新 url fileHash
    /// V3.6.27: 改用 async 版本
    /// V6.11: [weak self] + guard let self——V6.10 C4 修了 importPhotos, runImportWithDuplicateCheck 同 pattern 漏
    func runImportWithDuplicateCheck(urls: [URL]) {
        // V6.96.10 (P0-3): store Task 引用让 cancelImport 可中断
        currentImportTask = Task { @MainActor [weak self] in
            guard let self else { return }
            guard let modelContext = core?.modelContext else { return }
            let check = await ImageImporter.checkDuplicatesAsync(
                newURLs: urls,
                in: modelContext
            ) { [weak self] current, total in
                self?.importProgress = ImportProgress(current: current, total: total, isImporting: true)
            }
            // V6.96.10: importProgress=nil 在 user cancel 之前 — 让进度条 fade-out 可见
            // 之前: 立即 nil,UI 看起来"突然消失"
            if Task.isCancelled { return }
            importProgress = nil
            if check.hasDuplicates {
                pendingImportURLs = urls
                importDuplicateCheck = check
            } else {
                await importPhotos(urls: urls)
            }
            currentImportTask = nil
        }
    }

    // V6.96.10 (P0-3): cancelImport — 取消当前 import task,UI toolbar 入口
    //   Photos 真版: import 进度条旁有 X 取消 button
    //   实现: task.cancel() → importPhotos 内部 checkCancellation → 退出
    //   importProgress 保留(显示"已取消"状态),由 importPhotos 自身或下一次 startImport 清空
    func cancelImport() {
        currentImportTask?.cancel()
        currentImportTask = nil
    }

    func confirmSkipDuplicates() {
        let existing = Set(importDuplicateCheck?.existing ?? [])
        let newURLs = pendingImportURLs.filter { !existing.contains($0) }
        importDuplicateCheck = nil
        pendingImportURLs = []
        if !newURLs.isEmpty {
            // V6.95.1: importPhotos 改 async 后调用方仍保持 sync — 用 Task 启动避免污染闭包签名
            // V6.96.10: store Task 引用让 cancelImport 可中断 (跟 runImportWithDuplicateCheck 同 pattern)
            currentImportTask = Task { @MainActor in
                await self.importPhotos(urls: newURLs)
                self.currentImportTask = nil
            }
        }
    }

    func confirmImportAllDuplicates() {
        let allURLs = pendingImportURLs
        importDuplicateCheck = nil
        pendingImportURLs = []
        // V6.95.1: 同上 — 闭包签名 () -> Void 不变, Task 包装 async 调用
        // V6.96.10: 同 confirmSkipDuplicates,store Task 引用
        currentImportTask = Task { @MainActor in
            await self.importPhotos(urls: allURLs)
            self.currentImportTask = nil
        }
    }

    func cancelDuplicateImport() {
        importDuplicateCheck = nil
        pendingImportURLs = []
    }

    /// V3.6.24: 实际跑导入
    /// V5.15: 接 4 参数 onProgress + 合并 summary toast
    /// V6.10: [self] → [weak self]
    /// V6.28.1: currentFolder 走 core?.grid.currentFolder (Core 不再持该字段)
    /// V6.95.0: 改 async — importURLs 改 async (hash 计算卸 background task), 调用链全部 await
    func importPhotos(urls: [URL]) async {
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        guard let modelContext = core?.modelContext else { return }
        let importer = ImageImporter(
            modelContext: modelContext,
            folder: core?.grid.currentFolder
        ) { [weak self] current, total, inserted, failureCount in
            Task { @MainActor in
                guard let self else { return }
                self.importProgress = ImportProgress(
                    current: current, total: total,
                    inserted: inserted, failureCount: failureCount,
                    isImporting: true
                )
                if current >= total && total > 0 {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    if let p = self.importProgress, p.current >= p.total {
                        self.importProgress = nil
                    }
                }
            }
        }
        // V6.95.0: importURLs 改 async (hash 计算卸 background), await 不阻塞 main actor
        let result = await importer.importURLs(urls)
        if result.inserted > 0 && result.hasFailures {
            enqueueToastHandler(Copy.importedPartial(inserted: result.inserted, failed: result.failureCount), .info, .normal, nil)
        } else if result.inserted > 0 {
            enqueueToastHandler(Copy.imported(result.inserted), .success, .normal, nil)
        }
        // V6.163 (C21 follow-up): 全失败 toast 改 core?.present(GalleryError.importFailed(filename:)) 收口
        //   行为等价: .transient → enqueueToast(Copy.importFailed, .error, .long, nil)
        //   复用 Copy.importFailed(filename) i18n 文案, 0 视觉/行为变化
        //   partial (L307) 仍是 info success (Copy.importedPartial), 全成功 (L309) 是 success — 非 error 不走 present
        for (url, _) in result.failures where result.inserted == 0 {
            core?.present(GalleryError.importFailed(filename: url.lastPathComponent))
        }
    }

    /// V4.49.0: 拖入时支持的图像扩展名
    static let supportedImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]

    /// Finder 拖拽导入
    func handleDrop(providers: [NSItemProvider]) -> Bool {
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for provider in providers {
            group.enter()
            provider.loadDataRepresentation(forTypeIdentifier: "public.file-url") { data, _ in
                defer { group.leave() }
                guard let data = data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                let expanded = Self.expandFolders([url])
                lock.lock()
                urls.append(contentsOf: expanded)
                lock.unlock()
            }
        }

        group.notify(queue: .main) {
            let imageURLs = urls.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            guard !imageURLs.isEmpty else { return }
            self.runImportWithDuplicateCheck(urls: imageURLs)
        }

        return true
    }

    /// V4.49.0: 递归展开文件夹
    static func expandFolders(_ urls: [URL]) -> [URL] {
        // V6.09: 防 symlink 循环——contentsOfDirectory + 递归无 cycle 检测
        var visited = Set<URL>()
        var result: [URL] = []
        expandFolders(urls, into: &result, visited: &visited)
        return result
    }

    private static func expandFolders(_ urls: [URL], into result: inout [URL], visited: inout Set<URL>) {
        let fileManager = FileManager.default
        for url in urls {
            let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
            if visited.contains(canonical) { continue }
            visited.insert(canonical)

            var isDir: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                if let contents = try? fileManager.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) {
                    expandFolders(contents, into: &result, visited: &visited)
                }
            } else {
                result.append(url)
            }
        }
    }
}
