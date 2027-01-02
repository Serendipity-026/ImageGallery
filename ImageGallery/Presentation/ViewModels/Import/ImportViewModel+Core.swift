//
//  ImportViewModel+Core.swift
//  ImageGallery
//
//  Import entry points and source selection: drag-and-drop, the import panel,
//  security-scoped bookmarks, and the UI-test fixture directory.
//
//  Other extension files:
//    - Web/ImportWebCoordinator.swift — browser page / image / batch import
//    - ImportViewModel+Drop.swift — Finder drag and drop
//    - ImportViewModel+Operations.swift — task replacement, cancellation, duplicate detection
//    - ImportViewModel+Duplicates.swift — duplicate confirmation
//    - ImportViewModel+Session.swift — session start and teardown
//    - ImportViewModel+Execution.swift — actual import
//    - ImportViewModel+Properties.swift — reserved computed properties
//

import AppKit
import Foundation
import UniformTypeIdentifiers
import os

extension ImportViewModel {

    // MARK: - Starting an import

    /// Entry point for drag-and-drop into ContentView; does not present NSOpenPanel.
    func handleDropImport(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        // Collect and run duplicate detection just like startImport.
        // urls are already leaf files, so no collectImageURLs recursion is needed.
        importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        runImportWithDuplicateCheck(urls: urls)
    }

    /// Starts an import; prefers the security-scoped bookmark and falls back to NSOpenPanel when that fails.
    func startImport() {
        startImport(pick: chooseFilesForImport)
    }

    func startImport(pick: (URL?) -> Void) {
        guard importProgress == nil, importDuplicateCheck == nil else { return }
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
                // The bookmark sets the starting directory, not the import selection.
                try SecurityScopedBookmark.withAccess(bookmarkData) { url in
                    settings.importLocationResolvedPath = url.path
                    pick(url)
                }
                return
            } catch let error as SecurityScopedBookmarkError {
                handleBookmarkError(error)
            } catch {
                Logger.app.error(
                    "importLocationBookmark withAccess 抛未预期错误: \(String(describing: error), privacy: .private)")
            }
        } else if settings.defaultImportLocation != nil {
            // Legacy string without bookmark usually means migration failed; clear and prompt user.
            settings.defaultImportLocation = nil
            dependencies.feedback.presentError(GalleryError.importLocationUnavailable(reason: .missing))
        }

        pick(nil)
    }

    /// An explicit re-selection must never re-import the saved default directory.
    func chooseFilesForImport(startingAt directory: URL? = nil) {
        guard importProgress == nil, importDuplicateCheck == nil else { return }
        let panel = NSOpenPanel()
        if let directory { panel.directoryURL = directory }
        panel.title = Copy.Batch.importPanelTitle
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        // Allow both image files and folders: restricting to [.image] makes public.folder fail to conform,
        // so folders are greyed out and unselectable in the panel — the root cause of "choosing a folder to import fails".
        panel.allowedContentTypes =
            [.image, .movie, .audio, .folder]
            + ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pdf", "md", "markdown", "webloc"].compactMap {
                UTType(filenameExtension: $0)
            }

        guard panel.runModal() == .OK else { return }

        // Expand folders before importing (same as the drop path) so each photo inside participates in duplicate
        // detection; unsupported formats are filtered out, and an empty result shows a clear message instead of failing silently.
        let imageURLs = Self.expandFolders(panel.urls)
            .filter { ImageImporter.supportedFileExtensions.contains($0.pathExtension.lowercased()) }
        guard !imageURLs.isEmpty else {
            lastImportReport = ImportReport(
                startedAt: .now,
                entries: [
                    .init(
                        filename: Copy.Navigation.toolbarImport, outcome: .failed,
                        reason: Copy.Import.importNoImagesFound)
                ])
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
            idx + 1 < args.count
        else { return nil }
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
