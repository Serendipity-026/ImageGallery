//
//  ContentViewModelRecycleBinTests.swift
//  ImageGalleryTests
//
//  V5.54-3: ContentViewModel 回收站路径 tests
//  V5.54-1 教训: ContentViewModel test + ModelContainer 在 helper 函数里一起构造会触发
//  Swift Testing 0.000s 失败（actor isolation + ModelContainer registry 冲突）
//  本文件遵循 RecycleBinServiceIntegrationTests 模式——inline ModelContainer per test
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

// V6.19.6 (P0 #18): 加 @Suite(.serialized) — 强制串行, 避免 ModelContainer 与其他 suite 并行创建冲突
@MainActor
@Suite(.serialized)
struct ContentViewModelRecycleBinTests {

    @Test func singleItemNoticeUsesRetentionDays() {
        for days in [7, 30] {
            #expect(Copy.Action.movedToRecycleBin(retentionDays: days).contains(String(days)))
        }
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
        "defaultExportQuality", "scrollAnchorPhotoID"
    ]
    private static func isolatedModel() -> ContentViewModel {
        for key in userSettingsKeys {
            isolatedDefaults.removeObject(forKey: key)
        }
        return ContentViewModel(settings: UserSettings(defaults: isolatedDefaults))
    }

    @Test func deleteSinglePhoto_setsTrashedAt() throws {
        // Inline ModelContainer（不抽 helper——见文件头注释）
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context
        let photo = Photo(
            filename: "test.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"),
            fileSize: 1000, width: 100, height: 100
        )
        context.insert(photo)
        try context.save()
        model.grid.allPhotos = [photo]
        model.grid.selection = model.grid.selection.selectingSingle(photo.id)

        model.grid.removalCoordinator.deleteSinglePhoto()

        #expect(photo.trashedAt != nil, "recycle 后 trashedAt 应非 nil")
        #expect(photo.isInTrash == true)
        #expect(model.grid.selection.isEmpty == true, "selection 应被清空")
    }

    @Test func deleteSinglePhoto_noSelection_isNoOp() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context
        let photo = Photo(
            filename: "noop.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"),
            fileSize: 100, width: 10, height: 10
        )
        context.insert(photo)
        try context.save()
        model.grid.allPhotos = [photo]
        model.grid.selection = .empty  // 没选

        model.grid.removalCoordinator.deleteSinglePhoto()
        // 没 selection 时 no-op
        #expect(photo.trashedAt == nil, "无 selection 时不应被删")
    }

    @Test func batchDelete_movesAllSelectedToTrash() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_1.jpg"), fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: "2.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_2.jpg"), fileSize: 100, width: 10, height: 10)
        let p3 = Photo(filename: "3.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_3.jpg"), fileSize: 100, width: 10, height: 10)
        context.insert(p1)
        context.insert(p2)
        context.insert(p3)
        try context.save()
        model.grid.allPhotos = [p1, p2, p3]
        model.grid.selection = .empty.settingAll(in: [p1, p2, p3])
        #expect(model.grid.batchDeleteTitle == Copy.Library.alertDeleteNPhotos(3))
        #expect(model.grid.selectedPhotosInVisible.count == 3)
        model.grid.setSearchTextImmediately("1.jpg")
        #expect(model.grid.batchDeleteTitle == Copy.Library.alertDeleteNPhotos(1))
        #expect(model.grid.selectedPhotosInVisible.map(\.id) == [p1.id])
        model.grid.setSearchTextImmediately("")
        #expect(model.grid.batchDeleteTitle == Copy.Library.alertDeleteNPhotos(3))
        model.grid.removalCoordinator.batchDelete()

        #expect(p1.trashedAt != nil)
        #expect(p2.trashedAt != nil)
        #expect(p3.trashedAt != nil)
        #expect(model.grid.selection.isEmpty == true)
    }

    @Test func batchDelete_undoRestoresTrashedPhotos() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let photo = Photo(
            filename: "undo.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_undo.jpg"),
            fileSize: 100,
            width: 10,
            height: 10
        )
        context.insert(photo)
        try context.save()
        model.grid.allPhotos = [photo]
        model.grid.selection = .empty.settingAll(in: [photo])
        model.grid.removalCoordinator.batchDelete()
        let toastUndo = model.toastQueue.first?.undoAction
        #expect(photo.isInTrash, "批量删除应先移入回收站")
        #expect(model.undoManager.canUndo, "批量删除应注册可撤销操作")
        #expect(toastUndo != nil, "批量删除应提供 Toast 撤销入口")

        toastUndo?()

        #expect(!photo.isInTrash, "撤销后照片应从回收站恢复")
        #expect(!model.undoManager.canUndo, "Toast 撤销应消费 undo entry")
        #expect(model.undoManager.canRedo, "Toast 撤销后应提供重做状态")

        model.undoManager.redo()

        #expect(photo.isInTrash, "重做后照片应重新移入回收站")
        #expect(model.undoManager.canUndo, "重做后应再次提供撤销状态")
        #expect(!model.undoManager.canRedo, "重做后不应保留重复重做状态")
    }

    @Test func emptyTrash_purgesExpiredTrashedPhotos() async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let storageRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("V554_\(UUID().uuidString)", isDirectory: true)
        let storage = PhotoStorage(rootDirectory: storageRoot)
        defer { try? FileManager.default.removeItem(at: storageRoot) }
        let model = ContentViewModel(
            settings: UserSettings(defaults: Self.isolatedDefaults),
            photoStorage: storage
        )
        model.modelContext = context

        // Permanent deletion is intentionally restricted to this isolated
        // managed Photos/ root; production must never delete arbitrary files.
        let trashURL = storage.photosDirectory.appendingPathComponent("trash.jpg")
        let normalURL = storage.photosDirectory.appendingPathComponent("normal.jpg")
        FileManager.default.createFile(atPath: trashURL.path, contents: Data())
        FileManager.default.createFile(atPath: normalURL.path, contents: Data())
        let trashPhoto = Photo(filename: "trash.jpg", fileURL: trashURL, fileSize: 100, width: 10, height: 10)
        let normalPhoto = Photo(filename: "normal.jpg", fileURL: normalURL, fileSize: 100, width: 10, height: 10)
        context.insert(trashPhoto)
        context.insert(normalPhoto)
        try context.save()
        // 标记 trashPhoto 为 60 天前（远超 30 天 default）
        trashPhoto.trashedAt = Date().addingTimeInterval(-86400 * 60)
        try context.save()
        model.grid.allPhotos = [trashPhoto, normalPhoto]

        await model.grid.removalCoordinator.emptyTrash()

        // trashPhoto 应被 hard delete，normalPhoto 保留
        let remaining = try context.fetch(FetchDescriptor<Photo>())
        #expect(remaining.count == 1, "应只剩 normalPhoto")
        #expect(remaining.first?.id == normalPhoto.id)
    }

    @Test func keepNewestPerDuplicateGroup_withNonDuplicates_isNoOp() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context
        let photo = Photo(
            filename: "unique.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"),
            fileSize: 100, width: 10, height: 10
        )
        context.insert(photo)
        try context.save()
        model.grid.allPhotos = [photo]

        // 单张 unique photo, 不是 duplicate group
        let trashedBefore = photo.trashedAt
        model.grid.removalCoordinator.keepNewestPerDuplicateGroup()
        #expect(photo.trashedAt == trashedBefore, "无 duplicate 时不应被 recycle")
    }

    @Test func restoreSelectedFromTrash_clearsTrashedAt() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context
        let photo = Photo(
            filename: "restored.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"),
            fileSize: 100, width: 10, height: 10
        )
        context.insert(photo)
        try context.save()
        model.grid.allPhotos = [photo]

        // recycle + 切 sidebar 到 trash 视图
        model.grid.selection = model.grid.selection.selectingSingle(photo.id)
        model.grid.removalCoordinator.deleteSinglePhoto()
        #expect(photo.trashedAt != nil)
        model.sidebarSelection = .recentlyDeleted
        model.grid.selection = model.grid.selection.selectingSingle(photo.id)

        model.grid.removalCoordinator.restoreSelectedFromTrash()
        #expect(photo.trashedAt == nil, "restore 后 trashedAt 应清空")
        let toastUndo = model.toastQueue.first?.undoAction
        #expect(model.undoManager.canUndo, "从最近删除恢复后应提供撤销")
        #expect(toastUndo != nil, "恢复结果 toast 应提供直接撤销入口")

        toastUndo?()
        #expect(photo.isInTrash, "撤销恢复后照片应回到最近删除")
        #expect(model.undoManager.canRedo, "撤销恢复后应允许重做")

        model.undoManager.redo()
        #expect(!photo.isInTrash, "重做后照片应再次恢复")
    }

    @Test func permanentDeleteSelected_removesFromContext() async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let storageRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("V554_\(UUID().uuidString)", isDirectory: true)
        let storage = PhotoStorage(rootDirectory: storageRoot)
        defer { try? FileManager.default.removeItem(at: storageRoot) }
        let model = ContentViewModel(
            settings: UserSettings(defaults: Self.isolatedDefaults),
            photoStorage: storage
        )
        model.modelContext = context
        let photoURL = storage.photosDirectory.appendingPathComponent("purge.jpg")
        FileManager.default.createFile(atPath: photoURL.path, contents: Data())
        let photo = Photo(
            filename: "purge.jpg",
            fileURL: photoURL,
            fileSize: 100, width: 10, height: 10
        )
        context.insert(photo)
        try context.save()
        let photoID = photo.id
        model.grid.allPhotos = [photo]

        // recycle + 切到 trash + 选
        model.grid.selection = model.grid.selection.selectingSingle(photo.id)
        model.grid.removalCoordinator.deleteSinglePhoto()
        model.sidebarSelection = .recentlyDeleted
        model.grid.selection = model.grid.selection.selectingSingle(photo.id)

        let oldUndo = try #require(model.toastQueue.first?.undoAction)
        await model.grid.removalCoordinator.permanentDeleteSelected()
        #expect(model.toastQueue.first?.undoAction == nil)
        #expect(!model.undoManager.canUndo)
        var unrelatedEditUndone = false
        model.undoManager.registerUndoOnly(description: "Other edit", undo: { unrelatedEditUndone = true })
        oldUndo()
        #expect(!unrelatedEditUndone)
        #expect(model.undoManager.canUndo)

        // photo 应从 context 中 hard delete
        let allPhotos = try context.fetch(FetchDescriptor<Photo>())
        let remaining = allPhotos.filter { $0.id == photoID }
        #expect(remaining.isEmpty, "permanentDeleteSelected 应硬删 photo")
    }
}
