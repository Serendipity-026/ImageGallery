//
//  ContentViewModelBatchTests.swift
//  ImageGalleryTests
//
//  V5.54-5: ContentViewModel 批量操作 tests
//  测 funcs: batchMove, batchAddTag, batchSetRating, batchDelete (recycled), batchExport
//
//  沿用 V5.54-3 inline ModelContainer 模式 (per test body, 不抽 helper)
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

@MainActor
@Suite(.serialized)  // V5.55: 强制串行——避免 Swift Testing runner 跟 ModelContainer 并行创建冲突
struct ContentViewModelBatchTests {
    @Test func membershipDistinguishesPartialSelectionAndCompletesItFirst() {
        let states: [BatchPhotoInfoMembershipState] = [.none, .some, .all]
        #expect(states.map(\.nextMembership) == [true, true, false])
        #expect(states.map(\.accessibilityValue) == [Copy.Accessibility.accessibilityUnselected, Copy.Library.batchInfoMixedValue, Copy.Accessibility.accessibilitySelected])
        #expect(Set(states.map(\.symbolName)).count == 3)
    }

    @Test func colorLabelsApplyClearAndUndoAcrossSelection() throws {
        let container = try ModelContainer(for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let model = Self.isolatedModel()
        model.modelContext = container.mainContext
        let first = Photo(filename: "a.jpg", fileURL: URL(fileURLWithPath: "/tmp/a.jpg"), fileSize: 1, width: 1, height: 1)
        let second = Photo(filename: "b.jpg", fileURL: URL(fileURLWithPath: "/tmp/b.jpg"), fileSize: 1, width: 1, height: 1)
        first.colorLabel = "blue"
        container.mainContext.insert(first)
        container.mainContext.insert(second)
        try container.mainContext.save()
        model.grid.allPhotos = [first, second]
        model.grid.selection = .empty.settingAll(in: [first, second])
        model.grid.metadataEditor.batchSetColorLabel("blue")
        #expect(model.undoManager.undoStack.last?.affectedPhotoIDs == [second.id])
        #expect(model.toastQueue.first?.message == Copy.Batch.toastColorLabel(1, colorName: PhotoColorLabelPresentation.name(for: "blue")))
        model.undoManager.undo()
        #expect(model.toastQueue.isEmpty)
        model.undoManager.redo()
        #expect(model.toastQueue.isEmpty)
        model.undoManager.undo()
        first.rating = 3
        model.grid.metadataEditor.batchSetRating(3)
        #expect(model.undoManager.undoStack.last?.affectedPhotoIDs == [second.id])
        #expect(model.toastQueue.first?.message == Copy.Batch.toastRated(1, rating: 3))
        model.toastQueue.first?.undoAction?()
        #expect(first.rating == 3 && second.rating == 0)
        #expect(model.toastQueue.isEmpty)
        model.grid.metadataEditor.batchSetColorLabel("red")
        #expect(first.colorLabel == "red" && second.colorLabel == "red")
        #expect(model.toastQueue.first?.message == Copy.Batch.toastColorLabel(2, colorName: PhotoColorLabelPresentation.name(for: "red")))
        #expect(model.toastQueue.first?.coalescingKey == "batch.colorLabel")
        #expect(model.toastQueue.first?.undoAction != nil)
        model.undoManager.undo()
        #expect(first.colorLabel == "blue" && second.colorLabel == nil)
        model.undoManager.redo()
        #expect(first.colorLabel == "red" && second.colorLabel == "red")
        model.grid.metadataEditor.batchSetColorLabel(nil)
        #expect(first.colorLabel == nil && second.colorLabel == nil)
        #expect(model.toastQueue.first?.message == Copy.Batch.toastColorLabel(2, colorName: nil))
        model.toastQueue = []
        model.grid.selection = model.grid.selection.selectingSingle(first.id)
        model.grid.metadataEditor.batchSetColorLabel("green")
        #expect(first.colorLabel == "green")
        #expect(model.toastQueue.isEmpty)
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

    @Test func batchMove_toFolder_setsFolderOnPhotos() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        // 1 folder + 2 photos
        let folder = Folder(name: "Vacation")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_1.jpg"), fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: "2.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_2.jpg"), fileSize: 100, width: 10, height: 10)
        context.insert(folder)
        context.insert(p1)
        context.insert(p2)
        try context.save()
        model.grid.allPhotos = [p1, p2]
        model.grid.selection = .empty.settingAll(in: [p1, p2])

        p1.folder = folder
        try context.save()
        model.grid.batchMove(to: folder)
        #expect(model.undoManager.undoStack.last?.affectedPhotoIDs == [p2.id])
        #expect(model.toastQueue.first?.message == Copy.Batch.toastMovedToFolder(1, folderName: folder.name))
        model.grid.batchMove(to: folder)
        #expect(model.undoManager.undoStack.count == 1)
        model.undoManager.undo()
        #expect(p1.folder?.id == folder.id && p2.folder == nil)
        model.undoManager.redo()


        #expect(p1.folder?.id == folder.id, "p1 应被移到 Vacation folder")
        #expect(p2.folder?.id == folder.id, "p2 应被移到 Vacation folder")
        // 改 folder 归属不改变当前视图的可见集合，所以收敛逻辑保留选择，
        // 而不是清空——清空会让用户紧接着的操作丢掉上下文。
        #expect(model.grid.selection.selectedIDs == [p1.id, p2.id], "移动后选择应收敛到仍可见的照片")
    }

    @Test func batchMove_toNil_clearsFolderAssignment() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let folder = Folder(name: "Old")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"), fileSize: 100, width: 10, height: 10)
        p1.folder = folder
        context.insert(folder)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = model.grid.selection.selectingSingle(p1.id)

        model.grid.batchMove(to: nil)  // 移到 "未整理"

        #expect(p1.folder == nil, "移到 nil = 清除 folder 归属")
    }

    @Test func batchAddTag_addsTagToSelectedPhotos() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let tag = Tag(name: "favorite")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"), fileSize: 100, width: 10, height: 10)
        context.insert(tag)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = model.grid.selection.selectingSingle(p1.id)

        model.grid.metadataEditor.batchAddTag(tag)

        #expect(p1.tags.contains(where: { $0.id == tag.id }), "p1 应含 tag")
    }

    @Test func batchAddTag_alreadyHasTag_doesNotDuplicate() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let tag = Tag(name: "favorite")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"), fileSize: 100, width: 10, height: 10)
        p1.tags.append(tag)
        context.insert(tag)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = model.grid.selection.selectingSingle(p1.id)

        model.grid.metadataEditor.batchAddTag(tag)

        let count = p1.tags.filter { $0.id == tag.id }.count
        #expect(count == 1, "不应重复加 tag")
    }

    @Test func batchSetRating_appliesRatingToAll() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"), fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: "2.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString)_2.jpg"), fileSize: 100, width: 10, height: 10)
        context.insert(p1)
        context.insert(p2)
        try context.save()
        model.grid.allPhotos = [p1, p2]
        model.grid.selection = .empty.settingAll(in: [p1, p2])

        model.grid.metadataEditor.batchSetRating(4)

        #expect(p1.rating == 4)
        #expect(p2.rating == 4)
        #expect(model.toastQueue.first?.coalescingKey == "batch.rating")
        #expect(model.toastQueue.first?.undoAction != nil)
        model.grid.metadataEditor.batchSetRating(0)
        #expect(p1.rating == 0 && p2.rating == 0)
        #expect(model.toastQueue.first?.message == Copy.Batch.toastRated(2, rating: 0))
        #expect(Copy.Batch.undoRate(0) != Copy.Batch.undoRate(1))
        model.undoManager.undo()
        #expect(p1.rating == 4 && p2.rating == 4)
    }

    @Test func batchSetRating_zero_clearsRating() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"), fileSize: 100, width: 10, height: 10)
        p1.rating = 5
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = model.grid.selection.selectingSingle(p1.id)

        model.grid.metadataEditor.batchSetRating(0)

        #expect(p1.rating == 0, "rating=0 应清除")
        #expect(model.toastQueue.isEmpty, "单张评分的状态变化已在界面可见，不应再显示成功提示")
    }

    @Test func batchMove_noSelection_isNoOp() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let folder = Folder(name: "Vacation")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/V554_\(UUID().uuidString).jpg"), fileSize: 100, width: 10, height: 10)
        context.insert(folder)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = .empty  // 没选

        model.grid.batchMove(to: folder)
        // 没选时 batchMove 是 no-op
        #expect(p1.folder == nil, "无 selection 时不应被移")
    }

    // MARK: - P4.2 批量重命名

    /// 工具: 创建 test 专属 subdir, 所有 temp file 在里面, 跑完 defer 删整个 subdir
    ///   避开 /tmp 跨 test run 污染 (之前 V6.14.7 PhotoStorageTests fail 是同根因)
    ///   返回 subdir URL, caller 拼 `<subdir>/filename.ext` 当 fileURL
    // V6.166.15 (P0 fix): /tmp → FileManager.default.temporaryDirectory (sandbox 兼容)
    //   sandboxed test target BUNDLE_LOADER = host app, 走 host app sandbox profile
    //   /tmp 在 sandbox 内是 read-only (除了 NSTemporaryDirectory 配的 sandbox-private subdir)
    //   用 FileManager.default.temporaryDirectory.appendingPathComponent(...) 走 sandbox-permitted path
    //   之前 /tmp/v422_batchrename_XXX/ 创 subdir Code=513 NSCocoaErrorDomain no permission
    private static func makeTempDir() throws -> URL {
        let dir = PhotoStorage.shared.photosDirectory.appendingPathComponent("v422_batchrename_\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func singleRenamePreservesExtensionRejectsCollisionsAndCanUndo() throws {
        let container = try ModelContainer(for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context
        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let original = dir.appendingPathComponent("original.jpg")
        try Data().write(to: original)
        try Data().write(to: dir.appendingPathComponent("occupied.jpg"))
        let photo = Photo(filename: original.lastPathComponent, fileURL: original, fileSize: 0, width: 10, height: 10)
        context.insert(photo)
        try context.save()
        model.grid.allPhotos = [photo]
        #expect(!model.grid.assetEditor.renamePhoto(photo, baseName: "occupied"))
        #expect(!model.grid.assetEditor.renamePhoto(photo, baseName: "../bad"))
        #expect(photo.fileURL == original)
        #expect(model.grid.assetEditor.renamePhoto(photo, baseName: "new-name"))
        #expect(photo.filename == "new-name.jpg")
        #expect(FileManager.default.fileExists(atPath: photo.fileURL.path))
        model.undoManager.undo()
        #expect(photo.fileURL == original)
        #expect(FileManager.default.fileExists(atPath: original.path))
    }

    @Test func batchRename_basicSequence() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        // test 专属 subdir, 跑完删
        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let u1 = dir.appendingPathComponent("src_1.jpg")
        let u2 = dir.appendingPathComponent("src_2.jpg")
        let u3 = dir.appendingPathComponent("src_3.jpg")
        try Data().write(to: u1); try Data().write(to: u2); try Data().write(to: u3)

        let p1 = Photo(filename: u1.lastPathComponent, fileURL: u1, fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: u2.lastPathComponent, fileURL: u2, fileSize: 100, width: 10, height: 10)
        let p3 = Photo(filename: u3.lastPathComponent, fileURL: u3, fileSize: 100, width: 10, height: 10)
        context.insert(p1); context.insert(p2); context.insert(p3)
        try context.save()
        model.grid.allPhotos = [p1, p2, p3]
        model.grid.selection = .empty.settingAll(in: [p1, p2, p3])

        model.grid.assetEditor.batchRename(template: "photo_{n}")

        // 新文件名: photo_1.jpg, photo_2.jpg, photo_3.jpg (subdir 内, 跟 /tmp 其他无关)
        #expect(p1.filename == "photo_1.jpg", "p1 应改名 photo_1.jpg, 实际: \(p1.filename)")
        #expect(p2.filename == "photo_2.jpg", "p2 应改名 photo_2.jpg, 实际: \(p2.filename)")
        #expect(p3.filename == "photo_3.jpg", "p3 应改名 photo_3.jpg, 实际: \(p3.filename)")
        #expect(p1.fileURL.lastPathComponent == "photo_1.jpg")
        #expect(p2.fileURL.lastPathComponent == "photo_2.jpg")
        #expect(FileManager.default.fileExists(atPath: p1.fileURL.path), "新文件应在磁盘")
        #expect(FileManager.default.fileExists(atPath: p2.fileURL.path))
        #expect(!FileManager.default.fileExists(atPath: u1.path), "原文件应已被 move")
    }

    @Test func batchRename_padsSequence() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let u1 = dir.appendingPathComponent("a.jpg")
        let u2 = dir.appendingPathComponent("b.jpg")
        let u3 = dir.appendingPathComponent("c.jpg")
        try Data().write(to: u1); try Data().write(to: u2); try Data().write(to: u3)

        let p1 = Photo(filename: u1.lastPathComponent, fileURL: u1, fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: u2.lastPathComponent, fileURL: u2, fileSize: 100, width: 10, height: 10)
        let p3 = Photo(filename: u3.lastPathComponent, fileURL: u3, fileSize: 100, width: 10, height: 10)
        context.insert(p1); context.insert(p2); context.insert(p3)
        try context.save()
        model.grid.allPhotos = [p1, p2, p3]
        model.grid.selection = .empty.settingAll(in: [p1, p2, p3])

        model.grid.assetEditor.batchRename(template: "photo_{n:3}")

        #expect(p1.filename == "photo_001.jpg", "actual: \(p1.filename)")
        #expect(p2.filename == "photo_002.jpg", "actual: \(p2.filename)")
        #expect(p3.filename == "photo_003.jpg", "actual: \(p3.filename)")
    }

    @Test func batchRename_preservesExtension() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let u1 = dir.appendingPathComponent("a.png")
        let u2 = dir.appendingPathComponent("b.PNG")  // 大写扩展名保留
        try Data().write(to: u1); try Data().write(to: u2)

        let p1 = Photo(filename: u1.lastPathComponent, fileURL: u1, fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: u2.lastPathComponent, fileURL: u2, fileSize: 100, width: 10, height: 10)
        context.insert(p1); context.insert(p2)
        try context.save()
        model.grid.allPhotos = [p1, p2]
        model.grid.selection = .empty.settingAll(in: [p1, p2])

        model.grid.assetEditor.batchRename(template: "img_{n}")

        #expect(p1.filename == "img_1.png", "应保留 .png, 实际: \(p1.filename)")
        #expect(p2.filename == "img_2.PNG", "应保留 .PNG, 实际: \(p2.filename)")
    }

    @Test func batchRename_avoidsExistingFile() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        // test 专属 subdir, 预建一个 collision file
        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let collisionURL = dir.appendingPathComponent("collision_target.jpg")
        try Data().write(to: collisionURL)
        let collisionBase = collisionURL.deletingPathExtension().lastPathComponent

        let srcURL = dir.appendingPathComponent("src.jpg")
        try Data().write(to: srcURL)

        let p1 = Photo(filename: srcURL.lastPathComponent, fileURL: srcURL, fileSize: 100, width: 10, height: 10)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = .empty.settingAll(in: [p1])

        // Template 渲染后 basename = collisionBase, ext = "jpg" → 跟 collisionURL 同名 → on-disk check = true → 应加 _1
        model.grid.assetEditor.batchRename(template: collisionBase)

        #expect(p1.filename.hasSuffix(".jpg"))
        #expect(p1.filename != collisionURL.lastPathComponent, "应避开 on-disk 冲突, 实际: \(p1.filename)")
        #expect(p1.filename.contains("_1"), "应加 _1 后缀, 实际: \(p1.filename)")
        #expect(FileManager.default.fileExists(atPath: p1.fileURL.path), "新文件应在磁盘")
        #expect(FileManager.default.fileExists(atPath: collisionURL.path), "collision 文件应保留")
    }

    @Test func batchRename_emptySelection_noop() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let u1 = dir.appendingPathComponent("a.jpg")
        try Data().write(to: u1)
        let p1 = Photo(filename: u1.lastPathComponent, fileURL: u1, fileSize: 100, width: 10, height: 10)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = .empty  // 没选

        model.grid.assetEditor.batchRename(template: "renamed_{n}")

        #expect(p1.filename == u1.lastPathComponent, "无 selection 不应被改")
    }

    @Test func batchRename_emptyTemplate_noop() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let u1 = dir.appendingPathComponent("a.jpg")
        try Data().write(to: u1)
        let p1 = Photo(filename: u1.lastPathComponent, fileURL: u1, fileSize: 100, width: 10, height: 10)
        context.insert(p1)
        try context.save()
        model.grid.allPhotos = [p1]
        model.grid.selection = .empty.settingAll(in: [p1])

        model.grid.assetEditor.batchRename(template: "   ")  // 全空白 → trim 后空 → noop

        #expect(p1.filename == u1.lastPathComponent, "空白 template 不应触发 rename")
    }

    @Test func batchRename_undoable() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let u1 = dir.appendingPathComponent("a.jpg")
        let u2 = dir.appendingPathComponent("b.jpg")
        try Data().write(to: u1); try Data().write(to: u2)
        let originalName1 = u1.lastPathComponent
        let originalName2 = u2.lastPathComponent

        let p1 = Photo(filename: originalName1, fileURL: u1, fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: originalName2, fileURL: u2, fileSize: 100, width: 10, height: 10)
        context.insert(p1); context.insert(p2)
        try context.save()
        model.grid.allPhotos = [p1, p2]
        model.grid.selection = .empty.settingAll(in: [p1, p2])

        model.grid.assetEditor.batchRename(template: "renamed_{n}")
        #expect(p1.filename == "renamed_1.jpg", "rename 后: \(p1.filename)")
        #expect(p2.filename == "renamed_2.jpg", "rename 后: \(p2.filename)")

        // 撤销
        model.undoManager.undo()

        #expect(p1.filename == originalName1, "undo 后应恢复原名, 实际: \(p1.filename)")
        #expect(p2.filename == originalName2, "undo 后应恢复原名, 实际: \(p2.filename)")
        #expect(p1.fileURL == u1, "undo 后 fileURL 恢复")
        #expect(FileManager.default.fileExists(atPath: u1.path), "原文件应被恢复")
        #expect(FileManager.default.fileExists(atPath: u2.path), "原文件应被恢复")

        // Redo must replay the same persisted rename after a successful undo.
        model.undoManager.redo()
        #expect(p1.filename == "renamed_1.jpg")
        #expect(p2.filename == "renamed_2.jpg")
        #expect(FileManager.default.fileExists(atPath: p1.fileURL.path))
        #expect(FileManager.default.fileExists(atPath: p2.fileURL.path))
    }

    @Test func renameTransaction_saveFailure_restoresFilesAndModelState() throws {
        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let originalOne = dir.appendingPathComponent("original-1.jpg")
        let originalTwo = dir.appendingPathComponent("original-2.jpg")
        let renamedOne = dir.appendingPathComponent("renamed-1.jpg")
        let renamedTwo = dir.appendingPathComponent("renamed-2.jpg")
        try Data("one".utf8).write(to: originalOne)
        try Data("two".utf8).write(to: originalTwo)

        final class NameState {
            var value: String

            init(_ value: String) {
                self.value = value
            }
        }
        enum ForcedSaveFailure: Error {
            case injected
        }

        let firstName = NameState(originalOne.lastPathComponent)
        let secondName = NameState(originalTwo.lastPathComponent)
        var unrelatedPendingEdit = "keep"

        let result = RenameFileTransaction.run(
            entries: [
                .init(
                    sourceURL: originalOne,
                    destinationURL: renamedOne,
                    apply: { firstName.value = renamedOne.lastPathComponent },
                    revert: { firstName.value = originalOne.lastPathComponent }
                ),
                .init(
                    sourceURL: originalTwo,
                    destinationURL: renamedTwo,
                    apply: { secondName.value = renamedTwo.lastPathComponent },
                    revert: { secondName.value = originalTwo.lastPathComponent }
                )
            ],
            save: {
                unrelatedPendingEdit = "keep"
                throw ForcedSaveFailure.injected
            }
        )

        guard case let .failure(failure) = result else {
            Issue.record("Injected save failure should fail the transaction")
            return
        }
        #expect(failure.phase == .save)
        #expect(failure.rollbackErrors.isEmpty)
        #expect(FileManager.default.fileExists(atPath: originalOne.path))
        #expect(FileManager.default.fileExists(atPath: originalTwo.path))
        #expect(!FileManager.default.fileExists(atPath: renamedOne.path))
        #expect(!FileManager.default.fileExists(atPath: renamedTwo.path))
        #expect(firstName.value == originalOne.lastPathComponent)
        #expect(secondName.value == originalTwo.lastPathComponent)
        #expect(unrelatedPendingEdit == "keep", "Rename recovery must not need a context-wide rollback")
    }

    @Test func renameTransaction_fileMoveFailure_restoresEarlierMoves() throws {
        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let originalOne = dir.appendingPathComponent("original-1.jpg")
        let originalTwo = dir.appendingPathComponent("original-2.jpg")
        let renamedOne = dir.appendingPathComponent("renamed-1.jpg")
        let renamedTwo = dir.appendingPathComponent("renamed-2.jpg")
        try Data("one".utf8).write(to: originalOne)
        try Data("two".utf8).write(to: originalTwo)

        var firstState = originalOne.lastPathComponent
        var secondState = originalTwo.lastPathComponent

        let result = RenameFileTransaction.run(
            entries: [
                .init(
                    sourceURL: originalOne,
                    destinationURL: renamedOne,
                    apply: { firstState = renamedOne.lastPathComponent },
                    revert: { firstState = originalOne.lastPathComponent }
                ),
                .init(
                    sourceURL: originalTwo,
                    destinationURL: renamedTwo,
                    apply: { secondState = renamedTwo.lastPathComponent },
                    revert: { secondState = originalTwo.lastPathComponent }
                )
            ],
            save: { Issue.record("save must not run after a file move failure") },
            move: { source, destination in
                if source == originalTwo && destination == renamedTwo {
                    throw CocoaError(.fileWriteUnknown)
                }
                try FileManager.default.moveItem(at: source, to: destination)
            }
        )

        guard case let .failure(failure) = result else {
            Issue.record("Injected file move failure should fail the transaction")
            return
        }
        #expect(failure.phase == .fileMove)
        #expect(failure.rollbackErrors.isEmpty)
        #expect(FileManager.default.fileExists(atPath: originalOne.path))
        #expect(FileManager.default.fileExists(atPath: originalTwo.path))
        #expect(!FileManager.default.fileExists(atPath: renamedOne.path))
        #expect(!FileManager.default.fileExists(atPath: renamedTwo.path))
        #expect(firstState == originalOne.lastPathComponent)
        #expect(secondState == originalTwo.lastPathComponent)
    }

    @Test func renameTransaction_rollbackMoveFailure_keepsModelAtActualFileLocation() throws {
        let dir = try Self.makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let originalOne = dir.appendingPathComponent("original-1.jpg")
        let originalTwo = dir.appendingPathComponent("original-2.jpg")
        let renamedOne = dir.appendingPathComponent("renamed-1.jpg")
        let renamedTwo = dir.appendingPathComponent("renamed-2.jpg")
        try Data("one".utf8).write(to: originalOne)
        try Data("two".utf8).write(to: originalTwo)

        enum ForcedSaveFailure: Error {
            case injected
        }

        var firstState = originalOne.lastPathComponent
        var secondState = originalTwo.lastPathComponent

        let result = RenameFileTransaction.run(
            entries: [
                .init(
                    sourceURL: originalOne,
                    destinationURL: renamedOne,
                    apply: { firstState = renamedOne.lastPathComponent },
                    revert: { firstState = originalOne.lastPathComponent }
                ),
                .init(
                    sourceURL: originalTwo,
                    destinationURL: renamedTwo,
                    apply: { secondState = renamedTwo.lastPathComponent },
                    revert: { secondState = originalTwo.lastPathComponent }
                )
            ],
            save: { throw ForcedSaveFailure.injected },
            move: { source, destination in
                if source == renamedOne && destination == originalOne {
                    throw CocoaError(.fileWriteUnknown)
                }
                try FileManager.default.moveItem(at: source, to: destination)
            }
        )

        guard case let .failure(failure) = result else {
            Issue.record("Injected save failure should fail the transaction")
            return
        }
        #expect(failure.phase == .save)
        #expect(failure.rollbackErrors.count == 1)
        #expect(FileManager.default.fileExists(atPath: renamedOne.path))
        #expect(FileManager.default.fileExists(atPath: originalTwo.path))
        #expect(firstState == renamedOne.lastPathComponent,
                "Failed rollback must leave the model at the file's actual destination")
        #expect(secondState == originalTwo.lastPathComponent)
    }

    @Test func resultAwareUndoManager_keepsFailedUndoAndRedoOnTheirOriginalStacks() {
        let undoManager = ImageGalleryUndoManager()
        var state = "renamed"
        var canUndoTransaction = false
        var canRedoTransaction = false

        undoManager.registerUndoOnlyResult(
            description: "Rename",
            undo: {
                guard canUndoTransaction else { return false }
                state = "original"
                return true
            },
            redo: {
                guard canRedoTransaction else { return false }
                state = "renamed"
                return true
            }
        )

        undoManager.undo()
        #expect(undoManager.canUndo)
        #expect(!undoManager.canRedo)
        #expect(state == "renamed")

        canUndoTransaction = true
        undoManager.undo()
        #expect(!undoManager.canUndo)
        #expect(undoManager.canRedo)
        #expect(state == "original")

        undoManager.redo()
        #expect(!undoManager.canUndo)
        #expect(undoManager.canRedo)
        #expect(state == "original")

        canRedoTransaction = true
        undoManager.redo()
        #expect(undoManager.canUndo)
        #expect(!undoManager.canRedo)
        #expect(state == "renamed")
    }

    @Test func coalescedActions_preserveEveryUndoAndRedo() {
        let undoManager = ImageGalleryUndoManager()
        var value = 0

        value = 1
        undoManager.registerAction(
            description: "Increment", action: { value = 1 }, undo: { value = 0 }, coalesceId: "increment"
        )
        value = 2
        undoManager.registerAction(
            description: "Increment", action: { value = 2 }, undo: { value = 1 }, coalesceId: "increment"
        )

        #expect(undoManager.undoStack.count == 1)
        undoManager.undo()
        #expect(value == 0)
        undoManager.redo()
        #expect(value == 2)
    }

    @Test func batchInfoSummary_distinguishesSharedAndMixedMetadata() {
        let tag = Tag(name: "Portrait")
        let album = Folder(name: "Graduation")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/batch-summary-1.jpg"), fileSize: 100, width: 100, height: 100)
        let p2 = Photo(filename: "2.jpg", fileURL: URL(fileURLWithPath: "/tmp/batch-summary-2.jpg"), fileSize: 200, width: 200, height: 100)
        p1.tags = [tag]
        p1.rating = 4
        p2.rating = 2
        p1.colorLabel = "red"

        let summary = BatchPhotoInfoSummary(
            photos: [p1, p2],
            metadataByPhotoID: [
                p1.id: PhotoMetadataSnapshot(photoID: p1.id, capturedAt: .distantPast),
                p2.id: PhotoMetadataSnapshot(photoID: p2.id, capturedAt: .distantFuture)
            ],
            albumIDsByPhotoID: [p1.id: [album.id]]
        )

        #expect(summary.rating == nil)
        #expect(summary.ratingText == Copy.Library.batchInfoMixedValue)
        #expect(summary.colorLabel == .mixed)
        #expect(summary.captureDate == nil)
        #expect(summary.dimensionsText == Copy.Library.batchInfoMixedValue)
        #expect(summary.tagState(for: tag) == .some)
        #expect(summary.albumState(for: album) == .some)
        p2.colorLabel = "red"
        let shared = BatchPhotoInfoSummary(photos: [p1, p2], metadataByPhotoID: [:], albumIDsByPhotoID: [:])
        #expect(shared.colorLabel == .shared("red"))
    }

    @Test func batchInfoSummaryReportsDifferentDateSourcesEvenWhenDatesMatch() {
        let first = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/date-source-1.jpg"), fileSize: 100, width: 10, height: 10)
        let second = Photo(filename: "2.pdf", fileURL: URL(fileURLWithPath: "/tmp/date-source-2.pdf"), fileSize: 100, width: 0, height: 0)
        let date = Date(timeIntervalSince1970: 1_000)
        let summary = BatchPhotoInfoSummary(
            photos: [first, second],
            metadataByPhotoID: [
                first.id: PhotoMetadataSnapshot(photoID: first.id, capturedAt: date, captureDateSource: .exifOriginal),
                second.id: PhotoMetadataSnapshot(photoID: second.id, capturedAt: date, captureDateSource: .fileCreation)
            ],
            albumIDsByPhotoID: [:]
        )
        #expect(summary.captureDate == date)
        #expect(summary.captureDateHint == String(localized: "inspectorBatchDateMixedSources", defaultValue: "日期来源不同。"))
    }

    @Test func batchInfoDimensionsRespectMaterialTypes() {
        let image = Photo(filename: "image.jpg", fileURL: URL(fileURLWithPath: "/tmp/image.jpg"), fileSize: 1, width: 100, height: 100)
        let video = Photo(filename: "clip.mp4", fileURL: URL(fileURLWithPath: "/tmp/clip.mp4"), fileSize: 1, width: 100, height: 100)
        // A document may have preview dimensions; these are not document dimensions.
        let document = Photo(filename: "file.pdf", fileURL: URL(fileURLWithPath: "/tmp/file.pdf"), fileSize: 1, width: 100, height: 100)
        let audio = Photo(filename: "sound.mp3", fileURL: URL(fileURLWithPath: "/tmp/sound.mp3"), fileSize: 1, width: 100, height: 100)

        let visual = BatchPhotoInfoSummary(photos: [image, video], metadataByPhotoID: [:], albumIDsByPhotoID: [:])
        #expect(visual.showsDimensions)
        #expect(visual.dimensionsText == Copy.Panel.imageDimensions(width: 100, height: 100))

        let pending = Photo(filename: "pending.mp4", fileURL: URL(fileURLWithPath: "/tmp/pending.mp4"), fileSize: 1, width: 0, height: 0)
        let incomplete = BatchPhotoInfoSummary(photos: [image, pending], metadataByPhotoID: [:], albumIDsByPhotoID: [:])
        #expect(!incomplete.showsDimensions)

        let nonVisual = BatchPhotoInfoSummary(photos: [document, audio], metadataByPhotoID: [:], albumIDsByPhotoID: [:])
        #expect(!nonVisual.showsDimensions)

        let mixed = BatchPhotoInfoSummary(photos: [image, document], metadataByPhotoID: [:], albumIDsByPhotoID: [:])
        #expect(!mixed.showsDimensions)
        #expect(mixed.dimensionsText == "—")
    }

    @Test func batchSetTagMembership_updatesAllPhotosAndCanUndo() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let model = Self.isolatedModel()
        model.modelContext = context

        let tag = Tag(name: "Keep")
        let p1 = Photo(filename: "1.jpg", fileURL: URL(fileURLWithPath: "/tmp/batch-tag-1.jpg"), fileSize: 100, width: 10, height: 10)
        let p2 = Photo(filename: "2.jpg", fileURL: URL(fileURLWithPath: "/tmp/batch-tag-2.jpg"), fileSize: 100, width: 10, height: 10)
        p1.tags = [tag]
        context.insert(tag)
        context.insert(p1)
        context.insert(p2)
        try context.save()
        model.grid.allPhotos = [p1, p2]
        model.grid.selection = .empty.settingAll(in: [p1, p2])

        #expect(model.grid.metadataEditor.batchSetTagMembership(tag, shouldContain: true))
        #expect(model.undoManager.undoStack.last?.affectedPhotoIDs == [p2.id])
        #expect(model.toastQueue.first?.message == Copy.Batch.toastTagMembership(1, tagName: tag.name, isAdded: true))
        #expect(p1.tags.contains(where: { $0.id == tag.id }))
        #expect(p2.tags.contains(where: { $0.id == tag.id }))

        model.undoManager.undo()
        #expect(p1.tags.contains(where: { $0.id == tag.id }))
        #expect(!p2.tags.contains(where: { $0.id == tag.id }))
    }
}
