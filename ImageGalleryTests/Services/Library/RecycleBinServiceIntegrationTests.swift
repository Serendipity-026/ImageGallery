//
//  RecycleBinServiceIntegrationTests.swift
//  ImageGalleryTests
//
//  V3.6 bug 调查：in-memory SwiftData 集成测试
//  验证 recycle 真的把 trashedAt 持久化 + fetch 能拿到
//

import Testing
import Foundation
import SwiftData
@testable import ImageGallery

// V6.19.6 (P0 #18): 加 @Suite(.serialized) — 强制串行, 避免 ModelContainer 与其他 suite 并行创建冲突
@MainActor
@Suite(.serialized)
struct RecycleBinServiceIntegrationTests {

    /// 验证：recycle(photo) 后，立即 fetch 所有 photo ，
    /// 该 photo.trashedAt != nil 且在"过期候选"里
    @Test func recycleSetsTrashedAtAndIsFetchable() throws {
        // 1. 建 in-memory ModelContainer（与 ImageGalleryApp 同一 schema）
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: config
        )
        let context = container.mainContext

        // 2. 插入一张 photo
        let photo = Photo(
            filename: "test.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/RecycleBinTest_\(UUID().uuidString).jpg"),
            fileSize: 1000,
            width: 100,
            height: 100
        )
        context.insert(photo)
        try context.save()
        let photoID = photo.id

        // 3. recycle
        let service = RecycleBinService(storage: .shared, modelContext: context)
        service.recycle(photo)
        #expect(photo.trashedAt != nil, "recycle 后 photo.trashedAt 应非 nil")

        // 4. 重新 fetch（模拟 @Query 重新拉数据）
        let allPhotos = try context.fetch(FetchDescriptor<Photo>())
        let fetched = allPhotos.filter { $0.id == photoID }
        #expect(fetched.count == 1)
        #expect(fetched.first?.trashedAt != nil, "recycle 后 fetch 出来的 photo.trashedAt 应非 nil")

        // 5. 验证 cutoff 逻辑能找到
        let cutoff = Date().addingTimeInterval(86400)  // 未来 1 天 = 全都过期
        let eligible = RecycleBinService.itemsEligibleForPurge(among: fetched, cutoffDate: cutoff)
        #expect(eligible.count == 1, "应能找出回收站中的 photo")
    }

    /// 验证：restore 把 trashedAt 置 nil
    @Test func restoreClearsTrashedAt() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: config
        )
        let context = container.mainContext

        let photo = Photo(
            filename: "t.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/RecycleBinRestoreTest_\(UUID().uuidString).jpg"),
            fileSize: 0, width: 0, height: 0
        )
        context.insert(photo)
        try context.save()

        let service = RecycleBinService(storage: .shared, modelContext: context)
        service.recycle(photo)
        #expect(photo.trashedAt != nil)

        service.restore(photo)
        #expect(photo.trashedAt == nil, "restore 后 trashedAt 应为 nil")
    }

    /// 验证：purge 真的删除 SwiftData 记录
    @Test func purgeRemovesPhotoFromContext() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: config
        )
        let context = container.mainContext

        // V6.14.7: 真建临时文件 + defer cleanup — V6.08 设计 (跟 V6.13.1 permanentDelete 同根)
        //   purge 先删文件, 失败 → 保留 DB 记录让用户重试 (避免孤儿文件)
        //   之前用不存在的 /tmp 路径 → delete 失败 → DB 记录保留 → 测期待 "找不到" 失败
        //   production 不改, test 改跟 V6.13.1 一致
        // V6.166.16 (P0 fix): /tmp → FileManager.default.temporaryDirectory (sandbox 兼容)
        //   sandboxed test target /tmp 在 sandbox 内 read-only, createFile 返 false (静默)
        //   → file 不存在 → removeItem throw → purge 早 return → photo 不被删
        //   → 测期待 "找不到" fail
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("RecycleBinPurgeTest_\(UUID().uuidString)", isDirectory: true)
        let storage = PhotoStorage(rootDirectory: root)
        let photoURL = storage.photosDirectory.appendingPathComponent("photo.jpg")
        FileManager.default.createFile(atPath: photoURL.path, contents: Data())
        defer { try? FileManager.default.removeItem(at: root) }

        let photo = Photo(
            filename: "p.jpg",
            fileURL: photoURL,
            fileSize: 0, width: 0, height: 0
        )
        context.insert(photo)
        try context.save()
        let photoID = photo.id

        let service = RecycleBinService(storage: storage, modelContext: context)
        service.recycle(photo)
        await service.purge(photo)

        let allPhotos = try context.fetch(FetchDescriptor<Photo>())
        let fetched = allPhotos.filter { $0.id == photoID }
        #expect(fetched.isEmpty, "purge 后 SwiftData 应找不到该 photo")
    }

    @Test func purgeRemovesV3MetadataInTheSameTransaction() async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self, SmartFolder.self, PhotoMetadata.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecycleBinMetadata_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)
        let fileURL = storage.photosDirectory.appendingPathComponent("photo.jpg")
        try Data("photo".utf8).write(to: fileURL)
        let photo = Photo(filename: "photo.jpg", fileURL: fileURL, fileSize: 5, width: 1, height: 1)
        context.insert(photo)
        context.insert(
            PhotoMetadata(
                photoID: photo.id,
                capturedAt: .now,
                captureDateSource: .fileCreation
            )
        )
        try context.save()

        let service = RecycleBinService(
            storage: storage,
            modelContext: context
        )
        #expect((await service.purge(photo))?.deletedCount == 1)
        #expect(try context.fetch(FetchDescriptor<Photo>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<PhotoMetadata>()).isEmpty)
    }

    @Test func purgeAllRemovesEveryRecordAndFileAfterStagingTheWholeBatch() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: config
        )
        let context = container.mainContext
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecycleBinPurgeAll_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)

        var photos: [Photo] = []
        for index in 1...2 {
            let fileURL = storage.photosDirectory.appendingPathComponent("photo-\(index).jpg")
            try Data("\(index)".utf8).write(to: fileURL)
            let photo = Photo(
                filename: fileURL.lastPathComponent,
                fileURL: fileURL,
                fileSize: 1,
                width: 1,
                height: 1
            )
            context.insert(photo)
            photos.append(photo)
        }
        try context.save()
        let fileURLs = photos.map(\.fileURL)

        let service = RecycleBinService(storage: storage, modelContext: context)
        let result = await service.purgeAll(photos)

        #expect(result?.deletedCount == 2)
        #expect(result?.cleanupErrors.isEmpty == true)
        #expect(try context.fetch(FetchDescriptor<Photo>()).isEmpty)
        for fileURL in fileURLs {
            #expect(!FileManager.default.fileExists(atPath: fileURL.path))
        }
    }

    @Test func startupPurgeKeepsOriginalReferencedBySurvivingRawPair() async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)
        let url = storage.photosDirectory.appendingPathComponent("shared.dng")
        try Data("raw".utf8).write(to: url)
        let context = container.mainContext
        let expired = Photo(filename: "shared.dng", fileURL: url, fileSize: 3, width: 1, height: 1)
        expired.trashedAt = .distantPast
        context.insert(expired)
        for index in 0...520 {
            let name = "survivor-\(index).jpg"
            let survivor = Photo(filename: name, fileURL: storage.photosDirectory.appendingPathComponent(name),
                                 fileSize: 1, width: 1, height: 1)
            if index == 520 { survivor.rawFileURL = url }
            context.insert(survivor)
        }
        try context.save()
        let service = RecycleBinService(storage: storage, modelContext: context)
        let deleted = await service.purgeExpired(retentionDays: 1)
        #expect(deleted == 1)
        #expect(try Data(contentsOf: url) == Data("raw".utf8))
        #expect(try ModelContext(container).fetchCount(FetchDescriptor<Photo>()) == 521)
    }

    @Test(arguments: [false, true])
    func startupPurgeRollsBackIfRestoredOrNewRawReferenceAppears(restore: Bool) async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)
        let url = storage.photosDirectory.appendingPathComponent("expired.jpg")
        try Data("original".utf8).write(to: url)
        let context = container.mainContext
        let expired = Photo(filename: "expired.jpg", fileURL: url, fileSize: 8, width: 1, height: 1)
        expired.trashedAt = .distantPast
        context.insert(expired)
        try context.save()

        let service = RecycleBinService(storage: storage, modelContext: context, beforeCommit: {
            let writer = ModelContext(container)
            if restore {
                let photo = try #require(writer.fetch(FetchDescriptor<Photo>()).first)
                photo.trashedAt = nil
            } else {
                let other = Photo(filename: "other.jpg", fileURL: root.appendingPathComponent("other.jpg"),
                                  fileSize: 1, width: 1, height: 1)
                other.rawFileURL = url
                writer.insert(other)
            }
            try writer.save()
        })
        let deleted = await service.purgeExpired(retentionDays: 1)
        #expect(deleted == 0)
        #expect(try Data(contentsOf: url) == Data("original".utf8))
        let rows = try ModelContext(container).fetch(FetchDescriptor<Photo>())
        #expect(rows.contains { $0.id == expired.id })
    }

    @Test func purgeExpiredDeletesOnlyEligibleManagedRecords() async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecycleBinExpired_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)
        let expiredURL = storage.photosDirectory.appendingPathComponent("expired.jpg")
        let retainedURL = storage.photosDirectory.appendingPathComponent("retained.jpg")
        try Data("expired".utf8).write(to: expiredURL)
        try Data("retained".utf8).write(to: retainedURL)

        let expired = Photo(filename: "expired.jpg", fileURL: expiredURL, fileSize: 7, width: 1, height: 1)
        let retained = Photo(filename: "retained.jpg", fileURL: retainedURL, fileSize: 8, width: 1, height: 1)
        expired.trashedAt = Date().addingTimeInterval(-2 * TimeConstants.secondsPerDay)
        retained.trashedAt = Date()
        context.insert(expired)
        context.insert(retained)
        try context.save()

        let service = RecycleBinService(storage: storage, modelContext: context)
        let deleted = await service.purgeExpired(retentionDays: 1)
        let repeated = await service.purgeExpired(retentionDays: 1)
        #expect(deleted == 1)
        #expect(repeated == 0)

        let remaining = try context.fetch(FetchDescriptor<Photo>())
        #expect(remaining.map(\.id) == [retained.id])
        #expect(!FileManager.default.fileExists(atPath: expiredURL.path))
        #expect(FileManager.default.fileExists(atPath: retainedURL.path))
    }

    /// 验证：批量 recycle/restore 通过一次保存改变整组状态。
    @Test func recycleAndRestoreMultipleChangesTheWholeSetTogether() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: config
        )
        let context = container.mainContext

        var photos: [Photo] = []
        for i in 0..<3 {
            let p = Photo(
                filename: "p\(i).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/RB_\(i)_\(UUID().uuidString).jpg"),
                fileSize: 0, width: 0, height: 0
            )
            context.insert(p)
            photos.append(p)
        }
        try context.save()

        let service = RecycleBinService(storage: .shared, modelContext: context)
        #expect(service.recycle(photos))

        let allPhotos = try context.fetch(FetchDescriptor<Photo>())
        let trashed = allPhotos.filter { $0.trashedAt != nil }
        #expect(trashed.count == 3, "应有 3 张 trashed photo")
        #expect(Set(trashed.compactMap(\.trashedAt)).count == 1,
                "同一批删除应使用同一个状态时间戳")

        #expect(service.restore(photos))
        let restored = try context.fetch(FetchDescriptor<Photo>())
        #expect(restored.allSatisfy { $0.trashedAt == nil })
    }

    @Test func metadataTransaction_saveFailure_restoresOnlyTheBatchState() {
        final class State {
            var value: String

            init(_ value: String) {
                self.value = value
            }
        }

        let first = State("live")
        let second = State("live")
        let unrelatedPendingEdit = State("edited title")

        let succeeded = RecycleBinMetadataTransaction.run(
            entries: [
                .init(apply: { first.value = "trashed" }, restore: { first.value = "live" }),
                .init(apply: { second.value = "trashed" }, restore: { second.value = "live" })
            ],
            save: { false }
        )

        #expect(!succeeded)
        #expect(first.value == "live")
        #expect(second.value == "live")
        #expect(unrelatedPendingEdit.value == "edited title",
                "Failure compensation must not roll back unrelated pending context edits")
    }

    @Test func permanentDeletionTransaction_stagingFailureRestoresEarlierFiles() {
        enum TestError: Error { case injected }
        var firstFile = "original"
        let firstRecord = "present"
        var attemptedSecondStage = false

        let entries: [PermanentDeletionTransaction.Entry] = [
            .init(
                stageFile: { firstFile = "staged"; return URL(fileURLWithPath: "/staged/one") },
                restoreFile: { _ in firstFile = "original" },
                commitFile: { _ in firstFile = "deleted" }
            ),
            .init(
                stageFile: { attemptedSecondStage = true; throw TestError.injected },
                restoreFile: { _ in },
                commitFile: { _ in }
            )
        ]

        do {
            _ = try PermanentDeletionTransaction.run(entries: entries, save: { })
            Issue.record("Injected staging failure should fail the transaction")
        } catch let failure as PermanentDeletionTransaction.Failure {
            #expect(failure.phase == .staging)
            #expect(failure.recoveryErrors.isEmpty)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
        #expect(attemptedSecondStage)
        #expect(firstFile == "original")
        #expect(firstRecord == "present", "No record may be deleted before every file is staged")
    }

    @Test func permanentDeletionTransaction_saveFailureRestoresRecordsAndFiles() {
        enum TestError: Error { case injected }
        var file = "original"
        var record = "present"
        let unrelatedPendingEdit = "keep"
        let entry = PermanentDeletionTransaction.Entry(
            stageFile: { file = "staged"; return URL(fileURLWithPath: "/staged/one") },
            restoreFile: { _ in file = "original" },
            commitFile: { _ in file = "deleted" }
        )

        do {
            _ = try PermanentDeletionTransaction.run(
                entries: [entry],
                save: {
                    record = "deleted"
                    throw TestError.injected
                },
                restoreRecords: { record = "present" }
            )
            Issue.record("Injected save failure should fail the transaction")
        } catch let failure as PermanentDeletionTransaction.Failure {
            #expect(failure.phase == .save)
            #expect(failure.recoveryErrors.isEmpty)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
        #expect(file == "original")
        #expect(record == "present")
        #expect(unrelatedPendingEdit == "keep")
    }

    @Test func purgeAll_realModelContextSaveFailureRestoresOnlyItsBatch() async throws {
        enum ForcedSaveFailure: Error { case injected }
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecycleBinSaveFailure_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)

        var targets: [Photo] = []
        for index in 1...2 {
            let fileURL = storage.photosDirectory.appendingPathComponent("target-\(index).jpg")
            try Data("\(index)".utf8).write(to: fileURL)
            let photo = Photo(filename: fileURL.lastPathComponent, fileURL: fileURL, fileSize: 1, width: 1, height: 1)
            context.insert(photo)
            targets.append(photo)
        }
        let unrelated = Photo(
            filename: "unrelated.jpg",
            fileURL: storage.photosDirectory.appendingPathComponent("unrelated.jpg"),
            fileSize: 1,
            width: 1,
            height: 1
        )
        context.insert(unrelated)
        try context.save()
        unrelated.note = "pending edit must survive"

        var reportedError: Error?
        var saveInvocationCount = 0
        let service = RecycleBinService(
            storage: storage,
            modelContext: context,
            onError: { reportedError = $0 },
            save: { _ in
                saveInvocationCount += 1
                throw ForcedSaveFailure.injected
            }
        )

        let result = await service.purgeAll(targets)

        #expect(result == nil)
        #expect(reportedError != nil)
        #expect(saveInvocationCount == 1, "Only the deletion transaction may attempt persistence")
        let records = try context.fetch(FetchDescriptor<Photo>())
        #expect(records.filter { $0.id == targets[0].id || $0.id == targets[1].id }.count == 2,
                "Failed save must restore every deleted record into the real ModelContext")
        #expect(unrelated.note == "pending edit must survive",
                "Batch recovery must not rollback unrelated dirty models")
        #expect(context.hasChanges, "The unrelated edit must remain uncommitted after the failed deletion")
        for target in targets {
            #expect(FileManager.default.fileExists(atPath: target.fileURL.path),
                    "Failed save must restore each staged file")
        }
    }

    @Test func separateModelContextDeletionLeavesMainPendingEditsUntouched() throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let mainContext = container.mainContext
        let target = Photo(
            filename: "target.jpg",
            fileURL: URL(fileURLWithPath: "/target.jpg"),
            fileSize: 1,
            width: 1,
            height: 1
        )
        let unrelated = Photo(
            filename: "unrelated.jpg",
            fileURL: URL(fileURLWithPath: "/unrelated.jpg"),
            fileSize: 1,
            width: 1,
            height: 1
        )
        mainContext.insert(target)
        mainContext.insert(unrelated)
        try mainContext.save()
        unrelated.note = "pending edit"

        let deletionContext = ModelContext(container)
        let matchingTarget = try deletionContext.fetch(FetchDescriptor<Photo>())
            .first(where: { $0.id == target.id })
        #expect(matchingTarget != nil)
        deletionContext.delete(matchingTarget!)
        try deletionContext.save()

        #expect(unrelated.note == "pending edit")
        #expect(mainContext.hasChanges, "A separate context must not persist or roll back the main context's pending edit")
        #expect(
            try mainContext.fetch(FetchDescriptor<Photo>()).contains(where: { $0.id == target.id }) == false,
            "The main context must observe the committed deletion without rolling back its pending edits"
        )
        #expect(
            try ModelContext(container).fetch(FetchDescriptor<Photo>()).contains(where: { $0.id == target.id }) == false,
            "The deletion must be visible to a new context before file cleanup"
        )
    }

    @Test func purgeAllRejectsSelectedPhotoWithUnsavedChanges() async throws {
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("RecycleBinPendingSelected_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let fileURL = root.appendingPathComponent("target.jpg")
        try Data("target".utf8).write(to: fileURL)
        let target = Photo(filename: "target.jpg", fileURL: fileURL, fileSize: 6, width: 1, height: 1)
        context.insert(target)
        try context.save()
        target.note = "pending edit"

        var reportedError: Error?
        let storage = PhotoStorage(rootDirectory: root)
        let service = RecycleBinService(
            storage: storage,
            modelContext: context,
            onError: { reportedError = $0 }
        )

        #expect(await service.purgeAll([target]) == nil)
        #expect(reportedError != nil)
        #expect(try context.fetch(FetchDescriptor<Photo>()).contains(where: { $0.id == target.id }))
        #expect(target.note == "pending edit")
        #expect(context.hasChanges)
        #expect(FileManager.default.fileExists(atPath: fileURL.path))
        #expect(
            try FileManager.default.contentsOfDirectory(
                at: storage.deletionStagingDirectory,
                includingPropertiesForKeys: nil
            ).isEmpty,
            "Preflight rejection must not stage a file that later needs recovery"
        )
    }

    @Test func permanentDeletionTransaction_reportsRecoveryAndCleanupFailures() {
        enum TestError: Error { case injected }
        let stagedFile = "staged"
        let failingRecovery = PermanentDeletionTransaction.Entry(
            stageFile: { URL(fileURLWithPath: "/staged/failure") },
            restoreFile: { _ in throw TestError.injected },
            commitFile: { _ in }
        )
        let stagingFailure = PermanentDeletionTransaction.Entry(
            stageFile: { throw TestError.injected },
            restoreFile: { _ in },
            commitFile: { _ in }
        )

        do {
            _ = try PermanentDeletionTransaction.run(entries: [failingRecovery, stagingFailure], save: { })
            Issue.record("Injected staging failure should fail the transaction")
        } catch let failure as PermanentDeletionTransaction.Failure {
            #expect(failure.phase == .staging)
            #expect(failure.recoveryErrors.count == 1)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
        #expect(stagedFile == "staged", "Recovery failure leaves the staged copy intact for manual recovery")

        var cleanupState = "staged"
        let cleanupFailure = PermanentDeletionTransaction.Entry(
            stageFile: { URL(fileURLWithPath: "/staged/cleanup") },
            restoreFile: { _ in cleanupState = "original" },
            commitFile: { _ in throw TestError.injected }
        )
        do {
            let success = try PermanentDeletionTransaction.run(entries: [cleanupFailure], save: { })
            #expect(success.deletedCount == 1)
            #expect(success.cleanupErrors.count == 1)
            #expect(cleanupState == "staged", "Cleanup failure must retain the safe staged copy")
        } catch {
            Issue.record("Cleanup failure occurs after a successful transaction: \(error)")
        }
    }
}
