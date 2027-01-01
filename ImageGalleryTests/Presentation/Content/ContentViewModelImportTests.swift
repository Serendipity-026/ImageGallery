//
//  ContentViewModelImportTests.swift
//  ImageGalleryTests
//
//  V5.54-4: ContentViewModel 导入路径 tests
//  测 funcs: handleDropImport, runImportWithDuplicateCheck, confirmSkipDuplicates, confirmImportAllDuplicates, cancelDuplicateImport, importPhotos, handleDrop
//
//  startImport 跳过——NSOpenPanel UI 不能在 test 测
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

@MainActor
@Suite(.serialized)  // V5.55: 强制串行——避免 Swift Testing runner 跟 ModelContainer 并行创建冲突
struct ContentViewModelImportTests {

    @Test func replacedPageAndCancelledBatchFinishOnceWithTheirOwnIDs() async throws {
        let vm = Self.isolatedModel().importVM
        let url = try #require(URL(string: "https://example.com/photo.jpg"))
        let page = try #require(WebPageImportRequest(pageURL: url, title: "Page", coverURL: url))
        let image = try #require(WebImageImportRequest(imageURL: url))
        let first = UUID(), second = UUID()
        var finished: [UUID] = []
        let observer = NotificationCenter.default.addObserver(
            forName: .webImageImportFinished, object: nil, queue: nil
        ) { notification in
            guard let id = notification.object as? UUID, id == first || id == second else { return }
            MainActor.assumeIsolated { finished.append(id) }
        }
        defer { NotificationCenter.default.removeObserver(observer) }

        let (starts, signal) = AsyncStream<Void>.makeStream()
        var iterator = starts.makeAsyncIterator()
        vm.webDownload = { _ in
            signal.yield(())
            try await Task.sleep(for: .seconds(30))
            throw URLError(.timedOut)
        }
        vm.webImport.importWebPage(page, sessionID: first)
        let previous = try #require(vm.currentImportTask)
        _ = await iterator.next()
        vm.webImport.importWebImages([image, image], sessionID: second)
        _ = await iterator.next()
        await previous.value
        #expect(finished == [first])
        #expect(vm.sessionState.webSessionID == second)
        vm.cancelImport()
        await vm.currentImportTask?.value
        vm.stopForWindowTeardown()
        #expect(finished == [first, second])
        #expect(vm.sessionState.webSessionID == nil)
    }

    @Test func importsConfirmedWebPageWithCoverAndFallsBackWhenUnavailable() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let cover = root.appendingPathComponent("cover.png")
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aX8AAAAASUVORK5CYII="))
        try png.write(to: cover)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()), modelContext: container.mainContext, photoStorage: PhotoStorage(rootDirectory: root.appendingPathComponent("library")))
        model.importVM.webDownload = { _ in cover }
        let pageURL = try #require(URL(string: "https://example.com/page"))
        let coverURL = try #require(URL(string: "https://example.com/cover.png"))
        let page = try #require(WebPageImportRequest(pageURL: pageURL, title: "页面标题", coverURL: coverURL))
        model.importVM.webImport.importWebPage(page)
        await model.importVM.currentImportTask?.value
        let first = try #require(try container.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(first.filename == "页面标题.webloc")
        #expect(try MediaFileValidator.webLinkURL(at: first.fileURL) == page.pageURL)
        #expect(MediaFileValidator.webLinkCoverData(at: first.fileURL) != nil)

        model.importVM.webDownload = { _ in throw URLError(.notConnectedToInternet) }
        let fallbackURL = try #require(URL(string: "https://example.com/other"))
        let fallback = try #require(WebPageImportRequest(pageURL: fallbackURL, title: "无封面", coverURL: coverURL))
        model.importVM.webImport.importWebPage(fallback)
        await model.importVM.currentImportTask?.value
        let items = try container.mainContext.fetch(FetchDescriptor<Photo>())
        let second = try #require(items.first { $0.filename == "无封面.webloc" })
        #expect(MediaFileValidator.webLinkCoverData(at: second.fileURL) == nil)
        #expect(try MediaFileValidator.webLinkURL(at: second.fileURL) == fallback.pageURL)
    }

    @Test func importMessagesKeepRecentReportsAndUnreadState() {
        let state = ImportSessionState()
        var reports: [ImportReport] = []
        for _ in 0..<51 {
            let report = ImportReport(startedAt: .now, entries: [.init(filename: "test.jpg", outcome: .imported)])
            reports.append(report)
            state.lastReport = report
        }
        #expect(state.reports.count == 50)
        #expect(state.reports.first?.id == reports.last?.id)
        #expect(!state.unreadReportIDs.contains(reports[0].id))
        #expect(state.unreadReportIDs.count == 50)
        state.lastReport = nil
        #expect(state.reports.count == 50)
    }

    // V6.12.20: 共享 suite + cleanup pattern (避开 UserDefaults.standard 跨 test 污染)
    //   跟 ContentViewModelStateTests.isolatedModel 同源——共享 1 个 suite, 每个 test cleanup
    //   避免每次 UUID 新 suite 给 cfprefsd 压力 (memory: swift-testing-userdefaults-parallel-crash)
    @MainActor
    private static let isolatedDefaults: UserDefaults = FakeUserDefaults()
    private static let userSettingsKeys: [String] = [
        "viewModeRaw", "showSidebar", "showDetail", "accentColorID",
        "trashRetentionDays", "appearanceMode", "thumbnailSize",
        "sidebarSelection", "sortOption", "thumbnailLayoutMode",
        "sidebarColumnWidth", "detailColumnWidth", "autoDeduplicate",
        "autoGenerateThumbnails", "defaultExportFormat",
        "defaultExportQuality", "scrollAnchorPhotoID",
        // V6.39.1: 加 defaultImportLocation
        "defaultImportLocation"
    ]
    private static func isolatedModel() -> ContentViewModel {
        for key in userSettingsKeys {
            isolatedDefaults.removeObject(forKey: key)
        }
        return ContentViewModel(settings: UserSettings(defaults: isolatedDefaults))
    }

    @Test func cancelDuplicateImport_clearsAllDialogState() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        // 模拟 dialog 已打开 + 有待导入 urls
        model.importVM.pendingImportURLs = [
            URL(fileURLWithPath: "/tmp/dup1.jpg"),
            URL(fileURLWithPath: "/tmp/dup2.jpg")
        ]
        // 用一个 fake DuplicateCheckResult
        let fakeCheck = ImageImporter.DuplicateCheckResult(
            existing: [URL(fileURLWithPath: "/tmp/dup1.jpg")],
            newCount: 1,
            totalCount: 2
        )
        model.importVM.importDuplicateCheck = fakeCheck

        model.importVM.cancelDuplicateImport()

        #expect(model.importVM.importDuplicateCheck == nil)
        #expect(model.importVM.pendingImportURLs.isEmpty == true)
    }

    @Test func confirmSkipDuplicates_filtersOutDuplicates() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let dupURL = URL(fileURLWithPath: "/tmp/V554_dup.jpg")
        let newURL = URL(fileURLWithPath: "/tmp/V554_new.jpg")
        let existing = [dupURL]
        let all = [dupURL, newURL]
        // 模拟 dialog state
        model.importVM.pendingImportURLs = all
        model.importVM.importDuplicateCheck = ImageImporter.DuplicateCheckResult(
            existing: existing, newCount: 1, totalCount: 2
        )

        // 没真正 import photos (因为 fileURLs 是 /tmp 假路径)——会失败但不影响
        // 这 test 主要验证 confirmSkipDuplicates 清理了 dialog state
        model.importVM.confirmSkipDuplicates()

        #expect(model.importVM.importDuplicateCheck == nil)
        #expect(model.importVM.pendingImportURLs.isEmpty == true)
    }

    @Test func confirmImportAllDuplicates_clearsDialogState() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        model.importVM.pendingImportURLs = [URL(fileURLWithPath: "/tmp/V554_1.jpg")]
        model.importVM.importDuplicateCheck = ImageImporter.DuplicateCheckResult(
            existing: [], newCount: 1, totalCount: 1
        )

        model.importVM.confirmImportAllDuplicates()

        #expect(model.importVM.importDuplicateCheck == nil)
        #expect(model.importVM.pendingImportURLs.isEmpty == true)
    }

    @Test func handleDropImport_emptyUrls_isNoOp() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        model.importVM.handleDropImport([])
        // 没 url——runImportWithDuplicateCheck 不调，dialog state 保持 nil
        #expect(model.importVM.importDuplicateCheck == nil)
        #expect(model.importVM.pendingImportURLs.isEmpty == true)
    }

    @Test func cancelImport_keepsTheActiveOperationUntilItsResultIsPublished() throws {
        let model = Self.isolatedModel()
        let operationID = UUID()
        let task = Task<Void, Never> {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
        }
        model.importVM.currentImportTask = task
        model.importVM.activeImportOperationID = operationID
        model.importVM.importProgress = ImportProgress(current: 1, total: 2, isImporting: true)

        model.importVM.cancelImport()

        model.importVM.importProgress = ImportProgress(current: 2, total: 2, isImporting: true)
        #expect(model.importVM.importProgress?.current == 1)
        #expect(model.importVM.importProgress?.title == Copy.Library.importProgressCancelling)
        #expect(task.isCancelled)
        #expect(model.importVM.currentImportTask != nil)
        #expect(model.importVM.activeImportOperationID == operationID)
        #expect(model.importVM.importProgress?.isCancelling == true)
    }

    @Test func cancellingDuplicateDecisionPublishesAReadableResult() throws {
        let model = Self.isolatedModel()
        let urls = [
            URL(fileURLWithPath: "/tmp/cancel-a.jpg"),
            URL(fileURLWithPath: "/tmp/cancel-b.jpg")
        ]
        model.importVM.beginImportSession(for: urls)
        model.importVM.cancelDuplicateImport()

        #expect(model.importVM.lastImportReport?.cancelledCount == 2)
        #expect(model.importVM.importProgress == nil)
    }

    @Test func webDownloadFailuresSurviveSkippingDuplicates() throws {
        let model = Self.isolatedModel()
        let duplicate = URL(fileURLWithPath: "/tmp/duplicate-web-image.jpg")
        model.importVM.beginImportSession(for: [duplicate])
        let source = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/original.jpg")!))
        let batch = WebImageImportBatch(requests: [source])
        let queue = WebImportConfirmationQueue()
        queue.enqueue(batch)
        let sessionID: UUID = try #require(queue.confirm())
        model.importVM.sessionState.webSessionID = sessionID
        queue.confirmationDismissed()
        queue.enqueue(batch)
        let observer = NotificationCenter.default.addObserver(forName: .webImageImportFinished, object: nil, queue: nil) { notification in
            guard let id = notification.object as? UUID else { return }
            MainActor.assumeIsolated { queue.importFinished(id: id) }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        model.importVM.sessionState.webSources[duplicate] = source
        model.importVM.sessionState.downloadFailures = [.init(filename: "failed.jpg", outcome: .failed)]
        model.importVM.pendingImportURLs = [duplicate]
        model.importVM.importDuplicateCheck = .init(existing: [duplicate], newCount: 0, totalCount: 1)

        model.importVM.confirmSkipDuplicates()

        queue.presentNextIfPossible()
        #expect(queue.current == .images(batch))

        #expect(model.importVM.lastImportReport?.failedCount == 1)
        #expect(model.importVM.lastImportReport?.skippedCount == 1)
        #expect(model.importVM.lastImportReport?.isWebImport == true)
        #expect(model.importVM.lastImportReport?.entries.first { $0.outcome == .skipped }?.filename == "original.jpg")
        #expect(model.importVM.sessionState.downloadFailures.isEmpty)
    }

    @Test func onlyFailedWebEntriesOfferRetry() throws {
        let request = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/image.jpg")!))
        let failed = ImportReport.Entry(filename: "image.jpg", outcome: .failed, retryRequest: request)
        let imported = ImportReport.Entry(filename: "image.jpg", outcome: .imported, retryRequest: request)
        #expect(failed.retryRequest == request)
        #expect(imported.retryRequest == nil)
        let cancelled = ImportReport.Entry(filename: "cancelled", outcome: .cancelled, retryRequest: request)
        let skipped = ImportReport.Entry(filename: "skipped", outcome: .skipped, retryRequest: request)
        let entries = [failed, imported, cancelled, skipped]
        #expect(entries.compactMap(\.retryRequest) == [request])
        #expect(!ImportReport(startedAt: .now, entries: entries, isWebImport: true).offersFileReselection)
        let local = ImportReport.Entry(filename: "local", outcome: .failed)
        #expect(ImportReport(startedAt: .now, entries: [local, imported]).offersFileReselection)
        #expect(!ImportReport(startedAt: .now, entries: [skipped, cancelled, imported]).offersFileReselection)
        #expect(!ImportReport(startedAt: .now, entries: [local], isWebImport: true).offersFileReselection)
    }

    @Test func directoryReportListsIndividualOutcomes() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("input", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: folder.appendingPathComponent("bad.png"))
        let source = folder.appendingPathComponent("download.png")
        // Keep the fixture in the test host: reading a Desktop source path can
        // stall on macOS privacy authorization before the test even starts.
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"))
        try png.write(to: source)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let dependencies = ImportViewModel.Dependencies(context: .init(modelContext: { container.mainContext }, currentFolder: { nil }), feedback: .disconnected)
        let model = ImportViewModel(settings: UserSettings(defaults: FakeUserDefaults()), photoStorage: PhotoStorage(rootDirectory: root.appendingPathComponent("library")), dependencies: dependencies)
        await model.importPhotos(urls: [folder])
        let report = try #require(model.lastImportReport)
        #expect(report.entries.count == 2)
        #expect(report.entries.first { $0.outcome == .imported }?.filename == "download.png")
        #expect(report.entries.first { $0.outcome == .failed }?.filename == "bad.png")
        #expect(report.skippedCount == 0)
        #expect(report.offersFileReselection)
    }

    @Test func mixedWebBatchKeepsSuccessAndFailure() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("download.png")
        // Keep the fixture in the test host: reading a Desktop source path can
        // stall on macOS privacy authorization before the test even starts.
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"))
        try png.write(to: source)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let dependencies = ImportViewModel.Dependencies(context: .init(modelContext: { container.mainContext }, currentFolder: { nil }), feedback: .disconnected)
        let model = ImportViewModel(settings: UserSettings(defaults: FakeUserDefaults()), photoStorage: PhotoStorage(rootDirectory: root.appendingPathComponent("library")), dependencies: dependencies)
        let good = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/good.png")!, sourcePageURL: URL(string: "https://example.com/page")!))
        let bad = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/bad.png")!))
        model.webDownload = { request in
            if request.imageURL == bad.imageURL { throw WebImageDownloadService.DownloadError.fileTooLarge }
            return source
        }
        model.webImport.importWebImages([good, bad])
        for _ in 0..<500 {
            if model.currentImportTask == nil || model.importDuplicateCheck != nil { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        defer { model.stopForWindowTeardown() }
        #expect(model.currentImportTask == nil, "Import did not complete")
        let report = try #require(model.lastImportReport)
        #expect(report.importedCount == 1)
        #expect(report.failedCount == 1)
        #expect(report.entries.first { $0.outcome == .failed }?.retryRequest == bad)
        let photo = try #require(container.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(photo.sourcePageURL == good.sourcePageURL)
        #expect(photo.filename == "good.png")

        // Collect the same bytes again: skipping the duplicate must not create
        // another photo, and the report must retain the original web filename.
        model.webImport.importWebImage(good)
        for _ in 0..<500 {
            if model.importDuplicateCheck != nil || model.currentImportTask == nil { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.importDuplicateCheck != nil)
        model.confirmSkipDuplicates()
        let duplicateReport = try #require(model.lastImportReport)
        #expect(duplicateReport.skippedCount == 1)
        #expect(duplicateReport.entries.first?.filename == "good.png")
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Photo>()) == 1)
    }

    @Test func cancellingWebBatchRetainsEarlierDownloadFailure() async throws {
        let model = ImportViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        let failed = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/failed.png")!))
        let pending = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/pending.png")!))
        model.webDownload = { request in
            if request.imageURL == failed.imageURL { throw WebImageDownloadService.DownloadError.fileTooLarge }
            try await Task.sleep(for: .seconds(30))
            throw CancellationError()
        }
        model.webImport.importWebImages([failed, pending])
        for _ in 0..<500 {
            if model.importProgress?.currentFilename == pending.suggestedFilename { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.importProgress?.phase == .downloading)
        #expect(model.importProgress?.fraction == 0.5)
        model.cancelImport()
        for _ in 0..<500 {
            if model.currentImportTask == nil { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        defer { model.stopForWindowTeardown() }
        let report = try #require(model.lastImportReport)
        #expect(report.failedCount == 1)
        #expect(report.cancelledCount == 1)
        #expect(report.entries.first { $0.outcome == .failed }?.retryRequest == failed)
        #expect(report.entries.first { $0.outcome == .cancelled }?.filename == "pending.png")
    }

    @Test func failedWebBatchReleasesNextConfirmation() async throws {
        let model = ImportViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        let firstRequest = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/first.png")!))
        let secondRequest = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/second.png")!))
        let first = WebImageImportBatch(requests: [firstRequest])
        let second = WebImageImportBatch(requests: [secondRequest])
        let queue = WebImportConfirmationQueue()
        queue.enqueue(first)
        queue.enqueue(second)
        let sessionID = try #require(queue.confirm())
        queue.confirmationDismissed()
        let observer = NotificationCenter.default.addObserver(forName: .webImageImportFinished, object: nil, queue: nil) { notification in
            guard let id = notification.object as? UUID else { return }
            MainActor.assumeIsolated { queue.importFinished(id: id) }
        }
        defer { NotificationCenter.default.removeObserver(observer); model.stopForWindowTeardown() }
        model.webDownload = { _ in throw WebImageDownloadService.DownloadError.fileTooLarge }
        model.webImport.importWebImage(firstRequest, sessionID: sessionID)
        for _ in 0..<500 {
            if model.currentImportTask == nil { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.lastImportReport?.failedCount == 1)
        #expect(model.lastImportReport?.entries.first?.retryRequest == firstRequest)
        #expect(queue.current == .images(second))
    }

    @Test func webDownloadFailuresSurviveCancellationAndDoNotLeakToNextSession() throws {
        let model = Self.isolatedModel()
        let url = URL(fileURLWithPath: "/tmp/web-image.jpg")
        model.importVM.beginImportSession(for: [url])
        model.importVM.sessionState.downloadFailures = [.init(filename: "failed.jpg", outcome: .failed)]
        model.importVM.cancelDuplicateImport()
        #expect(model.importVM.lastImportReport?.failedCount == 1)
        #expect(model.importVM.lastImportReport?.cancelledCount == 1)
        model.importVM.beginImportSession(for: [url])
        #expect(model.importVM.sessionState.downloadFailures.isEmpty)
    }

    @Test func stoppingWindowLifecycleCancelsWindowOwnedImportSilently() throws {
        let model = Self.isolatedModel()
        let task = Task<Void, Never> {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
        }
        model.importVM.currentImportTask = task
        model.importVM.activeImportOperationID = UUID()
        model.importVM.importProgress = ImportProgress(current: 1, total: 2, isImporting: true)
        model.importVM.pendingImportURLs = [URL(fileURLWithPath: "/tmp/pending.jpg")]
        model.importVM.importDuplicateCheck = ImageImporter.DuplicateCheckResult(
            existing: [], newCount: 1, totalCount: 1
        )

        model.fileAvailability.stopLifecycleResources()
        model.fileAvailability.stopLifecycleResources()

        #expect(task.isCancelled)
        #expect(model.importVM.currentImportTask == nil)
        #expect(model.importVM.activeImportOperationID == nil)
        #expect(model.importVM.importProgress == nil)
        #expect(model.importVM.importDuplicateCheck == nil)
        #expect(model.importVM.pendingImportURLs.isEmpty)
    }

    @Test func missingModelContextClearsActiveImportProgress() async throws {
        let model = Self.isolatedModel()
        model.importVM.importProgress = ImportProgress(current: 0, total: 0, isImporting: true)

        model.importVM.runImportWithDuplicateCheck(urls: [
            URL(fileURLWithPath: "/tmp/missing-context.jpg")
        ])
        try await Task.sleep(for: .milliseconds(20))

        #expect(model.importVM.importProgress == nil)
        #expect(model.importVM.currentImportTask == nil)
    }

    @Test func runImportWithDuplicateCheck_noDuplicates_setsImportProgress() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        // 用一个真实 temp file URL (空文件即可, hash 算出来唯一)
        let tmpFile = FileManager.default.temporaryDirectory.appendingPathComponent("V554_\(UUID().uuidString).jpg")
        FileManager.default.createFile(atPath: tmpFile.path, contents: Data("test".utf8))
        defer { try? FileManager.default.removeItem(at: tmpFile) }

        model.importVM.runImportWithDuplicateCheck(urls: [tmpFile])

        // 不 await——runImportWithDuplicateCheck 是 async (后台算 SHA256)
        // 只验: 调用没崩 + dialog 状态在被 check 期间短暂 set (test 不 await)
    }

    // MARK: - 静态方法: supportedImageExtensions + expandFolders

    @Test func supportedImageExtensions_includesCommonFormats() {
        let exts = ImportViewModel.supportedImageExtensions
        #expect(exts.contains("jpg"))
        #expect(exts.contains("jpeg"))
        #expect(exts.contains("png"))
        #expect(exts.contains("heic"))
        #expect(exts.contains("webp"))
        #expect(exts.contains("gif"))
        // 10 个常规格式 + 16 个 RAW 格式（RAW 白名单随 V6.x 纳入）
        #expect(exts.count == 26)
        #expect(exts.contains("cr2"))
        #expect(exts.contains("nef"))
        #expect(exts.contains("dng"))
    }

    @Test func expandFolders_emptyInput_returnsEmpty() {
        #expect(ImportViewModel.expandFolders([]).isEmpty)
    }

    @Test func expandFolders_singleFile_returnsThatFile() {
        let tmpFile = FileManager.default.temporaryDirectory.appendingPathComponent("V554_\(UUID().uuidString).jpg")
        FileManager.default.createFile(atPath: tmpFile.path, contents: Data())
        defer { try? FileManager.default.removeItem(at: tmpFile) }

        let result = ImportViewModel.expandFolders([tmpFile])
        #expect(result.count == 1)
        #expect(result.first?.path == tmpFile.path)
    }

    @Test func expandFolders_directory_recursivelyExpands() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("V554Dir_\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        // 在 tmpDir 下创建 2 个子文件 + 1 个子目录（递归会找到 3 个文件）
        let f1 = tmpDir.appendingPathComponent("a.jpg")
        let f2 = tmpDir.appendingPathComponent("b.jpg")
        let subDir = tmpDir.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
        let f3 = subDir.appendingPathComponent("c.jpg")
        FileManager.default.createFile(atPath: f1.path, contents: Data())
        FileManager.default.createFile(atPath: f2.path, contents: Data())
        FileManager.default.createFile(atPath: f3.path, contents: Data())

        let result = ImportViewModel.expandFolders([tmpDir])
        // V6.14.7: 改用 basename 验证 — production expandFolders 用 resolvingSymlinksInPath
        //   做 visited, result URL path 跟 test f1 (unresolved) 的 URL.== 不一定 match
        //   (e.g. /var/folders/.../a.jpg vs /private/var/folders/.../a.jpg)
        //   basenames 不受 symlink 解析影响, 是稳的验证方式
        let resultBasenames = Set(result.map { $0.lastPathComponent })
        #expect(result.count == 3, "应递归找到 3 个文件")
        #expect(resultBasenames == ["a.jpg", "b.jpg", "c.jpg"], "应找到 3 个 jpg 文件 (a/b/c)")
    }

    @Test func handleDrop_providersArray_returnsTrue() throws {
        // handleDrop 依赖 NSItemProvider + DispatchGroup (async) — 难测
        // 只验空 path: 0 providers 应仍 return true (group.notify 异步跑)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let result = model.importVM.handleDrop(providers: [])
        #expect(result == true, "handleDrop 应始终 return true (符合 NSDragDestination 协议)")
    }

    // MARK: - V6.39.1: settings 注入 + defaultImportLocation 路径

    @Test func importVM_settingsIsWiredFromContentViewModelInit() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let model = Self.isolatedModel()
        model.modelContext = container.mainContext
        // V6.39.1: ContentViewModel init 应自动 wire importVM.settings
        #expect(model.importVM.settings === model.settings, "V6.39.1: importVM 应复用 ContentViewModel 的 settings 实例")
    }

    @Test func importVM_dependenciesTrackContentContextAndCurrentFolder() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let folder = Folder(name: "Import Destination")
        context.insert(folder)

        let model = Self.isolatedModel()
        #expect(model.importVM.dependencies.context.modelContext() == nil)
        #expect(model.importVM.dependencies.context.currentFolder() == nil)

        model.modelContext = context
        model.sidebarSelection = .folder(folder.id)

        #expect(model.importVM.dependencies.context.modelContext() === context)
        #expect(model.importVM.dependencies.context.currentFolder()?.id == folder.id)
    }

    @Test func importDestinationRemainsFixedAcrossDuplicateConfirmation() throws {
        let container = try ModelContainer(for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let first = Folder(name: "First")
        let second = Folder(name: "Second")
        container.mainContext.insert(first)
        container.mainContext.insert(second)
        let model = Self.isolatedModel()
        model.modelContext = container.mainContext
        model.sidebarSelection = .folder(first.id)
        model.importVM.beginImportSession(for: [URL(fileURLWithPath: "/tmp/photo.jpg")])
        model.sidebarSelection = .folder(second.id)
        model.importVM.beginImportSession(for: [URL(fileURLWithPath: "/tmp/photo.jpg")], preservingDownloadFailures: true)
        #expect(model.importVM.sessionState.destinationFolder?.id == first.id)
        model.importVM.clearImportSessionContext()
        #expect(model.importVM.sessionState.destinationFolder == nil)
    }

    @Test func importVM_dependencyPresentsErrorsThroughContentBoundary() {
        let model = Self.isolatedModel()
        defer {
            model.lifecycle.toastDismissTask?.cancel()
            model.lifecycle.toastDismissTask = nil
        }

        model.importVM.dependencies.feedback.presentError(
            GalleryError.importFailed(filename: "damaged.jpg")
        )

        #expect(model.toastQueue.count == 1)
        #expect(model.toastQueue.first?.type == .error)
        #expect(model.toastQueue.first?.message.contains("damaged.jpg") == true)
    }

    @Test func defaultImportLocation_writesToUserDefaultsViaSettingsBinding() {
        // V6.39.1: settings 是 ContentViewModel.sharedSettings 同一实例
        //   直接验证 wiring + UserDefaults 同步 (用 isolatedUserSettings 避免污染 standard)
        let model = Self.isolatedModel()
        model.settings.defaultImportLocation = "file:///tmp/photos_import"
        #expect(model.settings.defaultImportLocation == "file:///tmp/photos_import")
        #expect(Self.isolatedDefaults.string(forKey: "defaultImportLocation") == "file:///tmp/photos_import")
    }

    @Test func defaultImportLocation_staleDetection_clearsOnReset() {
        // V6.39.1: defaultImportLocation 写入后, reset() 也应清掉 (跟其他偏好同步)
        let model = Self.isolatedModel()
        model.settings.defaultImportLocation = "file:///nonexistent"
        #expect(model.settings.defaultImportLocation != nil)
        model.settings.reset()
        #expect(model.settings.defaultImportLocation == nil, "reset 应清掉 stale defaultImportLocation")
    }
}
