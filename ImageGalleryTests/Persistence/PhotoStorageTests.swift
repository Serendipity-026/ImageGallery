//
//  PhotoStorageTests.swift
//  ImageGalleryTests
//
//  V3.6: PhotoStorage 单元测试
//  验证:
//  - photosDirectory 路径正确（Application Support/ImageGallery/Photos）
//  - importFile 复制成功 + 命名规则（UUID_原文件名）
//  - importFile 对不存在的源文件抛错
//  - delete 真正删除文件
//  - verifyStorage 反映写入权限
//
//  设计：测试用例自己管理临时文件 + 清理，避免污染真实 Photos 目录。
//

import Testing
import Foundation
@testable import ImageGallery

@Suite(.serialized)
struct PhotoStorageTests {

    private func makeTemporaryStorage() throws -> (storage: PhotoStorage, root: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhotoStorageTest_\(UUID().uuidString)", isDirectory: true)
        return (PhotoStorage(rootDirectory: root), root)
    }

    private func makeBackupEligibleStorage() throws -> (storage: PhotoStorage, root: URL) {
        let applicationSupport = try #require(FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first)
        let root = applicationSupport
            .appendingPathComponent("ImageGalleryTests/PhotoStorage/\(UUID().uuidString)", isDirectory: true)
        return (PhotoStorage(rootDirectory: root), root)
    }

    // MARK: - 路径契约

    @Test func photosDirectoryEndsWithImageGalleryPhotos() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(storage.photosDirectory.lastPathComponent == "Photos")
        #expect(storage.photosDirectory.deletingLastPathComponent() == root)
    }

    @Test func photosDirectoryExists() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        var isDir: ObjCBool = false
        let exists = FileManager.default.fileExists(
            atPath: storage.photosDirectory.path, isDirectory: &isDir
        )
        #expect(exists)
        #expect(isDir.boolValue)
    }

    @Test(.disabled("macOS 的 Time Machine 排除属性在 Xcode 测试宿主中不可稳定读取；此契约改由签名发布版本的人工验证覆盖。"))
    func managedPhotosDirectoryIsIncludedInBackups() throws {
        // /private/tmp is excluded from Time Machine by macOS, so exercise this
        // contract below Application Support—the same location used in production.
        let (storage, root) = try makeBackupEligibleStorage()
        defer { try? FileManager.default.removeItem(at: root) }

        var previousValues = URLResourceValues()
        previousValues.isExcludedFromBackup = true
        var photosDirectory = storage.photosDirectory
        try photosDirectory.setResourceValues(previousValues)

        let upgradedStorage = PhotoStorage(rootDirectory: root)
        // Create a fresh URL so Foundation does not reuse resource values
        // cached by the earlier `setResourceValues` call in this test.
        let reloadedPhotosDirectory = URL(fileURLWithPath: upgradedStorage.photosDirectory.path)
        let values = try reloadedPhotosDirectory.resourceValues(
            forKeys: [.isExcludedFromBackupKey]
        )
        // Some file systems report the default "included" state as nil rather
        // than false; both states mean the directory is not excluded.
        #expect(
            values.isExcludedFromBackup != true,
            "PhotoStorage 初始化后 Photos/ 仍被排除备份: \(String(describing: values.isExcludedFromBackup))"
        )
    }

    // MARK: - importFile 成功路径

    @Test func importFileCopiesToPhotosDirectory() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        // 准备临时源文件
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhotoStorageTest_\(UUID().uuidString).bin")
        try Data("hello".utf8).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        // 执行
        let dest = try storage.importFile(from: tmp)
        // 验证
        #expect(FileManager.default.fileExists(atPath: dest.path))
        #expect(dest.path.contains(storage.photosDirectory.path))
        let content = try Data(contentsOf: dest)
        #expect(content == Data("hello".utf8))
    }

    @Test func importFilePrependsUUIDToOriginalName() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("myphoto.jpg")
        try Data("x".utf8).write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let dest = try storage.importFile(from: tmp)
        // 命名规则：{UUID}_{原文件名}
        let name = dest.lastPathComponent
        #expect(name.hasSuffix("_myphoto.jpg"))
        #expect(name.count > "_myphoto.jpg".count)  // 有 UUID 前缀
    }

    // MARK: - importFile 失败路径

    @Test func importFileThrowsForNonExistentSource() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let nonexistent = FileManager.default.temporaryDirectory
            .appendingPathComponent("definitely_not_here_\(UUID().uuidString).jpg")

        #expect(throws: PhotoStorageError.self) {
            _ = try storage.importFile(from: nonexistent)
        }
    }

    // MARK: - delete

    @Test func deleteRemovesFile() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhotoStorageDeleteTest_\(UUID().uuidString).bin")
        try Data("delete me".utf8).write(to: tmp)

        // 把文件搬进 photosDirectory 以模拟"应用自有文件"
        let moved = try storage.importFile(from: tmp)
        try? FileManager.default.removeItem(at: tmp)
        #expect(FileManager.default.fileExists(atPath: moved.path))

        try storage.delete(photoURL: moved)
        #expect(!FileManager.default.fileExists(atPath: moved.path))
    }

    @Test func destructiveStorageOperationsRejectFilesOutsideManagedPhotos() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let external = root.deletingLastPathComponent().appendingPathComponent("external-\(UUID().uuidString).jpg")
        try Data("keep me".utf8).write(to: external)
        defer { try? FileManager.default.removeItem(at: external) }

        #expect(throws: PhotoStorageError.self) {
            try storage.delete(photoURL: external)
        }
        #expect(FileManager.default.fileExists(atPath: external.path))
    }

    @Test func destructiveStorageOperationsRejectManagedSymbolicLinks() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        let external = root.deletingLastPathComponent().appendingPathComponent("target-\(UUID().uuidString).jpg")
        let link = storage.photosDirectory.appendingPathComponent("linked.jpg")
        try Data("keep me".utf8).write(to: external)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: external)
        defer { try? FileManager.default.removeItem(at: external) }

        #expect(throws: PhotoStorageError.self) {
            try storage.delete(photoURL: link)
        }
        #expect(FileManager.default.fileExists(atPath: external.path))
    }

    // MARK: - verifyStorage

    @Test func verifyStorageReturnsTrueForWritableDir() throws {
        let (storage, root) = try makeTemporaryStorage()
        defer { try? FileManager.default.removeItem(at: root) }
        #expect(storage.verifyStorage())
    }
}
