//
//  ImportViewModel+Core.swift
//  ImageGallery
//
//  V6.121.2: 抽 Import 核心 3 段业务到独立 file
//    - 启动导入段 (startImport / handleBookmarkError / uitestImportDirectory / collectImageURLs
//      / runImportWithDuplicateCheck / cancelImport): V3.6 + V6.11 + V6.95.2 + V6.96.10 业务
//    - 重复检测段 (confirmSkipDuplicates / confirmImportAllDuplicates / cancelDuplicateImport):
//      V3.6 + V6.95.1 + V6.96.10 (Task 包装 async + 取消支持)
//    - 实际导入段 (importPhotos): V3.6.24 + V5.15 + V6.10 + V6.28.1 + V6.95.0 (async 化)
//    跟 V6.121.1 (+Properties/+Drop) 同范式 — 跨 file extension, 0 access control 调整
//    0 业务改动 — 全部 func 跨 file 可见, cached field 跨 file 可见
//
//  关联字段 (主 file + extension):
//    - core / settings / enqueueToastHandler (主 file back-ref)
//    - importProgress / importDuplicateCheck / pendingImportURLs / currentImportTask
//      (ImportViewModel+Properties.swift)
//    - core?.present(GalleryError) (ContentViewModel+Error.swift)
//    - NSOpenPanel / SecurityScopedBookmark / ImageImporter
//

import Foundation
import SwiftUI
import SwiftData
import ImageIO  // importPhotos 用 CGImageSource
import UniformTypeIdentifiers
import os  // V6.95.2 C24: Logger.app.error for withAccess 抛未预期错误
import AppKit  // NSOpenPanel

extension ImportViewModel {

    // MARK: - 启动导入

    /// V6.166.13: handleDropImport — 拖拽到 ContentView 时的入口
    ///   测试 ContentViewModelImportTests 期望:
    ///     - 空 urls → 不调 runImportWithDuplicateCheck, dialog state 保持 nil
    ///   行为: 跟 startImport 但来源是拖拽, 不弹 NSOpenPanel
    func handleDropImport(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        // 跟 startImport 一样收集 + 跑 duplicate check
        // urls 已经是 leaf files, 不需要 collectImageURLs 递归
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: urls)
    }

    /// ─── 启动导入 ───
    /// V6.39.1: 优先用 settings.defaultImportLocation (LibrarySettingsView 选过的文件夹)
    ///   如果有值且目录仍存在 → 直接 collect + 导入 (跳过 NSOpenPanel)
    ///   如果目录已被移动/删除 → fallback NSOpenPanel + toast 提示用户重新选
    func startImport() {
        // V6.285 (P0 真 bug 诊断): 入口 log — 用户点"导入图片"立刻看到这一行 = startImport 真的跑了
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
        if let bookmarkData = settings.importLocationBookmark {
            do {
                let urls = try SecurityScopedBookmark.withAccess(bookmarkData) { url in
                    collectImageURLs(in: url.path)
                }
                if !urls.isEmpty {
                    // V6.95.2: 顺手把 resolved path 缓存, SettingsView 显示用
                    if let resolved = try? SecurityScopedBookmark.resolve(data: bookmarkData) {
                        settings.importLocationResolvedPath = resolved.url.path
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
        } else if settings.defaultImportLocation != nil {
            // V6.95.2: 旧 string 还有值但 bookmark 没有 — 走 V6.39.1 兜底
            //   通常意味着 init() migration 失败 (沙盒下旧路径已失效)
            //   清掉旧 string + toast 提示 + 走 NSOpenPanel
            // V6.163 (C21 follow-up): 改 present(GalleryError.importLocationUnavailable(reason:)) 收口
            //   行为等价: .transient → enqueueToast(Copy.importLocationMissingMessage, .warning, .normal, nil)
            settings.defaultImportLocation = nil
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
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .stale))
        case .noPermission:
            // V6.95.2: 权限被拒 (TCC 拒绝) — 保留 bookmark, 用户重启或系统设置改权限后还能用
            core?.present(GalleryError.importLocationUnavailable(reason: .permissionDenied))
        case .invalidData:
            // V6.95.2: bookmark data 损坏 (罕见, 升级系统或迁移出错) — 清掉
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            core?.present(GalleryError.importLocationUnavailable(reason: .invalidData))
        case .unknown:
            // V6.95.2: 未知错误 — 保留 bookmark (下次可能成功), 但给通用错误提示
            core?.present(GalleryError.importLocationUnavailable(reason: .unknown))
        // V6.206.2: @unknown default 兜底 — 未来 SecurityScopedBookmarkError 加新 case 走 .unknown
        @unknown default:
            // 保留 bookmark (跟 .unknown 范式一致), 给通用错误提示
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
    /// V6.458.3 (P1 fix, 2026-07-06): 删 V6.287 3s retry 死循环 — V6.288 已在 init 阶段注入 modelContext
    func runImportWithDuplicateCheck(urls: [URL]) {
        // V6.96.10 (P0-3): store Task 引用让 cancelImport 可中断
        currentImportTask = Task { @MainActor [weak self] in
            guard let self else { return }
            // V6.458.3 (P1 fix, 2026-07-06): 删 V6.287 retry 3s 死循环
            //   V6.287 当时 modelContext=nil 静默 return, 加 50ms×60 retry 兜底
            //   根因 V6.288 已经修: ContentViewModel.init 阶段直接注入 modelContext, 永不 nil
            //   现在 retry 逻辑是死代码 — 走 modelContext 永远有值
            //   简化: 1 行 guard let, 失败时 Logger.warning (替代 V6.287 静默 return)
            guard let modelContext = core?.modelContext else {
                Logger.app.warning("V6.458.3: runImportWithDuplicateCheck modelContext=nil — V6.288 修复后不应再发生")
                return
            }
            await self.runDuplicateCheckAndImport(modelContext: modelContext, urls: urls)
            self.currentImportTask = nil
        }
    }

    /// V6.286.2 (P0 真 bug fix): 抽 runDuplicateCheckAndImport — 复用 retry 后拿到的 modelContext
    ///   之前: Task 闭包内联 23 行, retry 后还得重写一遍, 容易漏
    ///   现在: 抽独立 func, 2 个入口都调
    private func runDuplicateCheckAndImport(modelContext: ModelContext, urls: [URL]) async {
        let check = await ImageImporter.checkDuplicatesAsync(
            newURLs: urls,
            in: modelContext
        ) { [weak self] current, total in
            self?.importProgress = ImportProgress(current: current, total: total, isImporting: true)
        }
        // V6.286.3 (P0 真 bug fix): checkDuplicatesAsync 返回 log — 之前 V6.285 没这一行
        //   看到这一行 → checkDuplicatesAsync 跑完了
        //   见到不 → checkDuplicatesAsync 内部 hang (候选 B 子)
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
    }

    // V6.96.10 (P0-3): cancelImport — 取消当前 import task,UI toolbar 入口
    //   Photos 真版: import 进度条旁有 X 取消 button
    //   实现: task.cancel() → importPhotos 内部 checkCancellation → 退出
    //   importProgress 保留(显示"已取消"状态),由 importPhotos 自身或下一次 startImport 清空
    // V6.P4.4 (Phase 4 import 打磨, 2026-07-07): cancel 后给 toast "导入已取消"
    //   改前: task.cancel() 后 importProgress 保留 (注释说显示"已取消"), 但 0 UI 反馈 — 用户不知道取消生效
    //   改后: cancel 触发后调 enqueueToastHandler 弹 1 次 toast, .info type, .normal duration
    //   视觉: 跟 macOS Photos 真版 cancel import 一致 (Photos 弹短暂 toast "Import cancelled")
    //   0 业务改动: 仅加 1 行 toast, task.cancel() 行为不变
    func cancelImport() {
        guard currentImportTask != nil else { return }  // V6.P4.4: 防御性 guard — 没在导入时按 cancel 不弹 toast
        currentImportTask?.cancel()
        currentImportTask = nil
        enqueueToastHandler(Copy.importCancelled, .info, .normal, nil)
    }

    // MARK: - 重复检测

    func confirmSkipDuplicates() {
        let existing = Set(importDuplicateCheck?.existing ?? [])
        let newURLs = pendingImportURLs.filter { !existing.contains($0) }
        importDuplicateCheck = nil
        pendingImportURLs = []
        if !newURLs.isEmpty {
            // V6.95.1: importPhotos 改 async 后调用方仍保持 sync — 用 Task 启动避免污染闭包签名
            // V6.96.10: store Task 引用让 cancelImport 可中断 (跟 runImportWithDuplicateCheck 同 pattern)
            // V6.185.2 (P1 polish): 加 [weak self] 防 retain cycle — 跟 L155 runImportWithDuplicateCheck 范式一致
            currentImportTask = Task { @MainActor [weak self] in
                guard let self else { return }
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
        // V6.185.2 (P1 polish): 加 [weak self] 防 retain cycle — 跟 L155 runImportWithDuplicateCheck 范式一致
        currentImportTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.importPhotos(urls: allURLs)
            self.currentImportTask = nil
        }
    }

    func cancelDuplicateImport() {
        importDuplicateCheck = nil
        pendingImportURLs = []
    }

    // MARK: - 实际导入

    /// V3.6.24: 实际跑导入
    /// V5.15: 接 4 参数 onProgress + 合并 summary toast
    /// V6.10: [self] → [weak self]
    /// V6.28.1: currentFolder 走 core?.grid.currentFolder (Core 不再持该字段)
    /// V6.95.0: 改 async — importURLs 改 async (hash 计算卸 background task), 调用链全部 await
    func importPhotos(urls: [URL]) async {
        let startedAt = Date()
        // V6.285 (P0 真 bug 诊断): 入口 log — 见到这一行 = checkDuplicatesAsync 跑完, 进入实际 import
        //   见到不 → runImportWithDuplicateCheck 的 check.hasDuplicates 走了 false 也没到, 多半 modelContext=nil 静默 return
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        // V6.285 (P0 真 bug 诊断): modelContext=nil 警告 — 看到这一行 = ContentViewModel.modelContext 在 import 启动时还没注入
        //   静默 return 是 L239 候选 A 的核心证据
        guard let modelContext = core?.modelContext else {
            return
        }
        let importer = ImageImporter(
            modelContext: modelContext,
            folder: core?.grid.currentFolder
        ) { [weak self] current, total, inserted, failureCount, currentURL in
            Task { @MainActor in
                guard let self else { return }
                self.importProgress = ImportProgress(
                    current: current, total: total,
                    inserted: inserted, failureCount: failureCount,
                    isImporting: true,
                    currentFilename: currentURL?.lastPathComponent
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
        let failuresByURL = result.failures.reduce(into: [URL: String]()) {
            $0[$1.url] = $1.error.localizedDescription
        }
        let importedURLs = Set(result.importedURLs)
        let entries = urls.map { url -> ImportReport.Entry in
            if let reason = failuresByURL[url] {
                return .init(filename: url.lastPathComponent, outcome: .failed, reason: reason)
            }
            if importedURLs.contains(url) {
                return .init(filename: url.lastPathComponent, outcome: .imported)
            }
            return .init(
                filename: url.lastPathComponent,
                outcome: .skipped
            )
        }
        lastImportReport = ImportReport(startedAt: startedAt, entries: entries)
        Logger.importer.info(
            "Import session completed: imported=\(result.inserted, privacy: .public) skipped=\(result.skippedURLs.count, privacy: .public) failed=\(result.failureCount, privacy: .public)"
        )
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
}
