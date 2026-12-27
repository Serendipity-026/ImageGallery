//
//  ImportViewModel+Core.swift
//  ImageGallery
//
//  Import entry points and source selection: drag-and-drop, the import panel,
//  security-scoped bookmarks, and the UI-test fixture directory.
//
//  其他 extension 文件:
//    - ImportViewModel+WebImport.swift — 浏览器图片导入
//    - ImportViewModel+Drop.swift — Finder 拖拽
//    - ImportViewModel+Operations.swift — 任务替换、取消、重复检测
//    - ImportViewModel+Duplicates.swift — 重复确认
//    - ImportViewModel+Session.swift — 会话开始与收尾
//    - ImportViewModel+Execution.swift — 实际导入
//    - ImportViewModel+Properties.swift — 预留计算属性
//

import AppKit
import Foundation
import UniformTypeIdentifiers
import os

extension ImportViewModel {

    // MARK: - 启动导入

    /// 拖拽到 ContentView 时的入口；不弹 NSOpenPanel。
    func handleDropImport(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        // 跟 startImport 一样收集 + 跑 duplicate check
        // urls 已经是 leaf files, 不需要 collectImageURLs 递归
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: urls)
    }

    /// 启动导入；优先用 security-scoped bookmark，失败时 fallback 到 NSOpenPanel。
    func startImport() {
        // XCUITest launch arg bypasses NSOpenPanel.
        if let dir = uitestImportDirectory {
            let urls = collectImageURLs(in: dir)
            if !urls.isEmpty {
                importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
                runImportWithDuplicateCheck(urls: urls)
            }
            return
        }

        // Sandbox import locations must use bookmark access; absolute paths are fallback-only.
        if let bookmarkData = settings.importLocationBookmark {
            do {
                let urls = try SecurityScopedBookmark.withAccess(bookmarkData) { url in
                    collectImageURLs(in: url.path)
                }
                if !urls.isEmpty {
                    // Cache resolved path for SettingsView display.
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
                Logger.app.error("importLocationBookmark withAccess 抛未预期错误: \(String(describing: error), privacy: .private)")
            }
        } else if settings.defaultImportLocation != nil {
            // Legacy string without bookmark usually means migration failed; clear and prompt user.
            settings.defaultImportLocation = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .missing))
        }

        chooseFilesForImport()
    }

    /// An explicit re-selection must never re-import the saved default directory.
    func chooseFilesForImport() {
        guard importProgress == nil, importDuplicateCheck == nil else { return }
        let panel = NSOpenPanel()
        panel.title = Copy.importPanelTitle
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        // 同时允许图片文件与文件夹：只写 [.image] 会让 public.folder 不 conform，
        // 文件夹在面板里变灰、选不中——这正是「选择文件夹导入失败」的根因。
        panel.allowedContentTypes = [.image, .movie, .audio, .folder] + ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pdf", "md", "markdown", "webloc"].compactMap { UTType(filenameExtension: $0) }

        guard panel.runModal() == .OK else { return }

        // 先展开文件夹再导入（与拖放路径一致），让文件夹内的照片逐个参与重复
        // 检测；过滤掉不支持格式，空结果给明确提示而不是静默失败。
        let imageURLs = Self.expandFolders(panel.urls)
            .filter { ImageImporter.supportedFileExtensions.contains($0.pathExtension.lowercased()) }
        guard !imageURLs.isEmpty else {
            lastImportReport = ImportReport(startedAt: .now, entries: [.init(filename: Copy.toolbarImport, outcome: .failed, reason: Copy.importNoImagesFound)])
            return
        }
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: imageURLs)
    }

    /// Handles bookmark errors and decides whether to clear or retain the saved bookmark.
    private func handleBookmarkError(_ error: SecurityScopedBookmarkError) {
        switch error {
        case .stale:
            // The URL changed; clear bookmark so the user can pick a new location.
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .stale))
        case .noPermission:
            // Keep bookmark; permission may be restored by reboot or system settings.
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .permissionDenied))
        case .invalidData:
            // Corrupt bookmark data cannot recover.
            settings.importLocationBookmark = nil
            settings.importLocationResolvedPath = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .invalidData))
        case .unknown:
            // Keep bookmark; a later attempt may succeed.
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .unknown))
        @unknown default:
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .unknown))
        }
    }

    // XCUITest launch arg helper.
    private var uitestImportDirectory: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    // Reads image URLs from an XCUITest import directory.
    private func collectImageURLs(in dirPath: String) -> [URL] {
        let dir = URL(fileURLWithPath: dirPath)
        let imageExts = ImageImporter.supportedFileExtensions
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        return contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
    }
}
