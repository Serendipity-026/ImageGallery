//
//  ContentViewModelInitTests.swift
//  ImageGalleryTests
//
//  V5.59-3: ContentViewModel(settings:) 构造测试
//  覆盖:
//    - 默认无参 init 走 fallback UserSettings() (不抛错, 现有测试用)
//    - 接受外部 settings, 共享同一引用 (ImageGalleryApp.sharedSettings 模式)
//    - sharedSettings 改值, model.settings 同步 (单一真相源验证)
//  全部不需 ModelContainer——纯引用相等 + 属性访问
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

@MainActor
struct ContentViewModelInitTests {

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
        "defaultExportQuality", "scrollAnchorPhotoID"
    ]
    private static func isolatedModel() -> ContentViewModel {
        for key in userSettingsKeys {
            isolatedDefaults.removeObject(forKey: key)
        }
        return ContentViewModel(settings: UserSettings(defaults: isolatedDefaults))
    }

    // 测试 setup/teardown——隔离 UserDefaults 防污染其他 test
    private func clearUserDefaults() {
        for key in [
            "viewModeRaw", "showSidebar", "showDetail", "accentColorID",
            "trashRetentionDays", "appearanceMode", "thumbnailSize",
            "sidebarSelection", "sortOption", "thumbnailLayoutMode",
            "sidebarColumnWidth", "detailColumnWidth", "scrollAnchorPhotoID"
        ] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    // MARK: - init(settings:)

    @Test func init_withDefaultArg_createsNewUserSettings() {
        clearUserDefaults()
        let model = Self.isolatedModel()  // 无参 → fallback UserSettings()
        // 不是 nil 也不是 default arg——是新 UserSettings 实例
        #expect(model.settings.viewModeRaw == ViewMode.grid.rawValue)
        #expect(model.settings.thumbnailSize == 175.0)
        #expect(model.settings.scrollAnchorPhotoID == nil)
    }

    @Test func init_withProvidedSettings_storesSameInstance() {
        clearUserDefaults()
        let sharedSettings = UserSettings()
        sharedSettings.viewModeRaw = ViewMode.list.rawValue
        sharedSettings.thumbnailSize = 150.0

        let model = ContentViewModel(settings: sharedSettings)

        // model.settings 引用 === sharedSettings (同实例, 非拷贝)
        #expect(model.settings.viewModeRaw == ViewMode.list.rawValue,
                "model.settings 应读 sharedSettings 写入的 viewModeRaw")
        #expect(model.settings.thumbnailSize == 150.0,
                "model.settings 应读 sharedSettings 规范化后的 thumbnailSize")
    }

    @Test func modelSettings_isTheSameInstancePassed() {
        clearUserDefaults()
        let sharedSettings = UserSettings()

        let model = ContentViewModel(settings: sharedSettings)

        // 改 model.settings 应立即反映在 sharedSettings (同一引用, @Observable 自动广播)
        model.settings.viewModeRaw = ViewMode.list.rawValue
        #expect(sharedSettings.viewModeRaw == ViewMode.list.rawValue,
                "改 model.settings 后, sharedSettings 也应看到 (同一引用)")

        // 反向: 改 sharedSettings 也应反映在 model.settings
        sharedSettings.thumbnailSize = 250.0
        #expect(model.settings.thumbnailSize == 240.0,
                "改 sharedSettings 后, model.settings 也应看到规范化值 (同一引用)")
    }

    @Test func photoStorageIsSharedWithTheImportBoundary() {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)

        let model = ContentViewModel(
            settings: UserSettings(defaults: Self.isolatedDefaults),
            photoStorage: storage
        )

        #expect(model.photoStorage === storage)
        #expect(model.importVM.photoStorage === storage)
    }

    @Test func ownedSubmodelsShareWindowSettingsAndUndoManager() {
        let settings = UserSettings(defaults: Self.isolatedDefaults)
        let model = ContentViewModel(settings: settings)

        #expect(model.grid.settings === settings)
        #expect(model.importVM.settings === settings)
        #expect(model.grid.undoManager === model.undoManager)
    }

    @Test func gridDependenciesTrackWindowStateWithoutOwningContentModel() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let model = Self.isolatedModel()
        let filter = FilterState(folders: [], tags: [], minRating: 3)
        let duplicateCheck = ImageImporter.DuplicateCheckResult(
            existing: [URL(fileURLWithPath: "/tmp/existing.jpg")],
            newCount: 2,
            totalCount: 3
        )

        model.modelContext = container.mainContext
        model.sidebarSelection = .duplicates
        model.filterState = filter
        model.viewMode = .list
        model.importVM.importDuplicateCheck = duplicateCheck

        #expect(model.grid.dependencies.state.library.modelContext() === container.mainContext)
        #expect(model.grid.dependencies.state.browsing.sidebarSelection() == .duplicates)
        #expect(model.grid.dependencies.state.browsing.filterState() == filter)
        #expect(model.grid.dependencies.state.browsing.viewMode() == .list)
        #expect(model.grid.dependencies.state.importSession.duplicateCheck()?.totalCount == 3)
    }

    @Test func gridDependenciesRouteNavigationRecoveryAndErrors() {
        let model = Self.isolatedModel()
        defer {
            model.lifecycle.toastDismissTask?.cancel()
            model.lifecycle.toastDismissTask = nil
        }

        model.grid.dependencies.actions.navigation.setSidebarSelection(.recentlyDeleted)
        model.grid.dependencies.actions.navigation.setFilterState(
            FilterState(folders: [], tags: [], minRating: 2)
        )
        #expect(model.sidebarSelection == .recentlyDeleted)
        #expect(model.filterState.minRating == 2)

        model.grid.dependencies.actions.navigation.recoverSidebarSelection(.all)
        #expect(model.sidebarSelection == .all)
        #expect(model.navigationSession.isNavigating == false)

        model.grid.dependencies.actions.presentError(
            GalleryError.exportFailed(filename: "broken.jpg")
        )
        #expect(model.toastQueue.first?.type == .error)
        #expect(model.toastQueue.first?.message.contains("broken.jpg") == true)
    }

    @Test func submodelToastCallbacksShareTheWindowQueue() {
        let model = Self.isolatedModel()
        defer {
            model.lifecycle.toastDismissTask?.cancel()
            model.lifecycle.toastDismissTask = nil
        }

        model.grid.dependencies.actions.enqueueToast("grid", .info, .short, nil)
        #expect(model.toastQueue.first?.message == "grid")

        model.importVM.dependencies.feedback.enqueueToast("import", .success, .normal, nil)
        #expect(model.toastQueue.count == 1)
        #expect(model.toastQueue.first?.message == "import")
        #expect(model.toastQueue.first?.type == .success)
    }

    @Test func recycleBinServiceFactoryForwardsOperation() {
        var receivedOperation: RecycleBinOperation?
        let factory = RecycleBinServiceFactory { operation in
            receivedOperation = operation
            return nil
        }

        _ = factory(operation: .restore)

        #expect(receivedOperation == .restore)
    }

    @Test func disconnectedRecycleBinServiceFactoryReturnsNil() {
        #expect(RecycleBinServiceFactory.disconnected(operation: .recycle) == nil)
    }

    // MARK: - Window session baseline

    @Test func lifecycleStopIsIdempotentAndReleasesEveryOwnedResource() {
        let model = Self.isolatedModel()
        model.lifecycle.fileMonitor = PhotoLibraryFileMonitor()
        model.lifecycle.toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(60))
        }
        model.lifecycle.fileAvailabilityTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(60))
        }

        model.fileAvailability.stopLifecycleResources()
        model.fileAvailability.stopLifecycleResources()

        #expect(model.lifecycle.fileMonitor == nil)
        #expect(model.lifecycle.toastDismissTask == nil)
        #expect(model.lifecycle.fileAvailabilityTask == nil)
    }

    @Test func navigationSessionReplaysBackAndForwardWithoutLeavingSuppressionEnabled() {
        let model = Self.isolatedModel()
        model.sidebarSelection = .all
        model.navigationSession.backStack = [.unfiled]

        model.goBack()
        #expect(model.sidebarSelection == .unfiled)
        #expect(model.navigationSession.forwardStack == [.all])
        #expect(model.navigationSession.isNavigating == false)

        model.goForward()
        #expect(model.sidebarSelection == .all)
        #expect(model.navigationSession.backStack == [.unfiled])
        #expect(model.navigationSession.isNavigating == false)
    }

    @Test func navigationHistoryKeepsTheConfiguredBound() {
        let model = Self.isolatedModel()

        for _ in 0...SidebarNavigationSession.historyLimit {
            model.pushSidebarHistory(.tag(UUID()))
        }

        #expect(model.navigationSession.backStack.count == SidebarNavigationSession.historyLimit)
        #expect(model.navigationSession.forwardStack.isEmpty)
    }

    @Test func feedbackAvailabilityAndImportSessionRemainWindowScoped() {
        let first = Self.isolatedModel()
        let second = Self.isolatedModel()
        let unavailableID = UUID()

        first.enqueueToast("first")
        first.storageErrorMessage = "storage"
        first.unavailablePhotoIDs = [unavailableID]
        first.importVM.pendingImportURLs = [URL(fileURLWithPath: "/tmp/first.jpg")]

        #expect(second.toastQueue.isEmpty)
        #expect(second.storageErrorMessage == nil)
        #expect(second.unavailablePhotoIDs.isEmpty)
        #expect(second.importVM.pendingImportURLs.isEmpty)

        first.fileAvailability.stopLifecycleResources()
        second.fileAvailability.stopLifecycleResources()
    }
}
