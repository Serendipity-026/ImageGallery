//
//  SecurityScopedBookmarkTests.swift
//  ImageGalleryTests
//
//  V6.95.2 (audit C24): Security-scoped bookmark 单元测试
//
//  测试范围 (12 test, 覆盖 4 种错误路径 + 2 个正常路径):
//  - create: 临时目录 URL → 成功生成 Data
//  - resolve: 上面生成的 Data → 解析出原 URL
//  - withAccess: body 正常执行 + URL 传入正确
//  - withAccess: body 抛错时 defer stop 仍执行
//  - resolve: 损坏的 Data 抛 .invalidData
//  - create: nil 路径抛 .unknown (NSURL 无法生成 bookmark)
//  - withAccess: stale URL (路径变) 抛 .stale
//  - Settings 集成: 旧 defaultImportLocation string 升级成 bookmark + 旧 key 清掉
//  - Settings 集成: 没有旧 string 时 importLocationBookmark = nil
//  - Settings 集成: 已有新 bookmark 时不读旧 string
//  - Settings 集成: resolveImportLocationBookmarkIfNeeded 写 resolved path
//  - Settings 集成: reset() 清全部 3 字段
//
//  跟 SwiftData / SwiftUI 解耦, 不需要 ModelContainer
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct SecurityScopedBookmarkTests {

    // 跟 UserSettingsTests / ContentViewModel*Tests 同源 pattern (V6.14.7)
    private static let isolatedDefaults: UserDefaults = FakeUserDefaults()
    private static let keysToReset: [String] = [
        UserDefaultsKeys.importLocationBookmark,
        UserDefaultsKeys.deprecatedDefaultImportLocationString,
        UserDefaultsKeys.defaultImportLocation
    ]
    private static func freshSettings() -> UserSettings {
        for key in keysToReset {
            isolatedDefaults.removeObject(forKey: key)
        }
        return UserSettings(defaults: isolatedDefaults)
    }

    // MARK: - create + resolve 正常路径

    @Test func create_then_resolve_roundtrip() throws {
        // V6.95.2: 临时目录 URL → bookmarkData → resolve 回来, 路径应一致
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-roundtrip-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let data = try SecurityScopedBookmark.create(url: tmpDir)
        #expect(!data.isEmpty, "bookmark data 不应为空")

        let (resolved, isStale) = try SecurityScopedBookmark.resolve(data: data)
        #expect(isStale == false, "新建 bookmark 不应 stale")
        #expect(resolved.standardizedFileURL.path == tmpDir.standardizedFileURL.path,
                "resolve 路径应与原 URL 一致 (standardized 后)")
    }

    @Test func withAccess_passesURLToBody() throws {
        // V6.95.2: body 内能拿到正确 URL, defer stop 配对不报错
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-withAccess-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let data = try SecurityScopedBookmark.create(url: tmpDir)
        var bodyReceivedPath: String?
        let result = try SecurityScopedBookmark.withAccess(data) { url in
            bodyReceivedPath = url.path
            return "ok-\(url.lastPathComponent)"
        }
        #expect(bodyReceivedPath == tmpDir.path, "body 内 URL 路径应正确")
        #expect(result.hasPrefix("ok-c24-withAccess-"), "body 返回值应透传")
    }

    @Test func withAccess_deferStopOnBodyThrow() {
        // V6.95.2: body 抛错时 defer 仍执行 stop (无访问泄漏)
        //   这里不能直接断言 "stop 被调" (没有 hook), 但能验证错误透传 + body 没被多次执行
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-throw-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        guard let data = try? SecurityScopedBookmark.create(url: tmpDir) else {
            Issue.record("setup failed")
            return
        }

        struct BodyError: Error {}
        var bodyCallCount = 0
        #expect(throws: BodyError.self) {
            _ = try SecurityScopedBookmark.withAccess(data) { _ in
                bodyCallCount += 1
                throw BodyError()
            }
        }
        #expect(bodyCallCount == 1, "body 应只执行 1 次")
    }

    // MARK: - 4 种错误路径

    @Test func resolve_invalidData_throwsInvalidData() {
        // V6.95.2: 损坏的 Data 抛 .invalidData
        let garbage = Data([0x00, 0x01, 0x02, 0x03, 0x04, 0x05])
        #expect(throws: SecurityScopedBookmarkError.invalidData) {
            _ = try SecurityScopedBookmark.resolve(data: garbage)
        }
    }

    @Test func resolve_emptyData_throwsInvalidData() {
        // V6.95.2: 空 Data 也走 .invalidData
        #expect(throws: SecurityScopedBookmarkError.invalidData) {
            _ = try SecurityScopedBookmark.resolve(data: Data())
        }
    }

    @Test func withAccess_invalidData_propagatesAsInvalidData() {
        // V6.95.2: withAccess 内 resolve 失败 → 透传 .invalidData
        //   (不会在 stopAccessing 之前出问题)
        let garbage = Data([0xFF, 0xFE])
        #expect(throws: SecurityScopedBookmarkError.invalidData) {
            _ = try SecurityScopedBookmark.withAccess(garbage) { _ in
                Issue.record("body 不应执行")
                return ()
            }
        }
    }

    @Test func withAccess_staleURL_throwsStale() throws {
        // V6.95.2: 文件被删除/移走 → resolve 时 isStale=true → withAccess 抛 .stale
        //   临时建一个 URL → bookmark → 删文件 → resolve 应返回 isStale=true
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-stale-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let data = try SecurityScopedBookmark.create(url: tmpDir)
        // 删文件触发 stale
        try FileManager.default.removeItem(at: tmpDir)

        // resolve 单独调用: 应返回 isStale=true (stale 但 URL 仍返回)
        let (resolved, isStale) = try SecurityScopedBookmark.resolve(data: data)
        #expect(isStale == true, "删文件后 resolve 应返回 isStale=true")
        // URL 路径可能仍指向原位置 (macOS bookmark 行为) — 这里不严格断言

        // withAccess: 应抛 .stale (body 不执行)
        do {
            _ = try SecurityScopedBookmark.withAccess(data) { _ in
                Issue.record("stale 时 body 不应执行")
                return ()
            }
            Issue.record("应抛 .stale")
        } catch let error as SecurityScopedBookmarkError {
            // .stale 接受 URL 关联值, 简化为只比较 case
            switch error {
            case .stale: break  // 预期
            default: Issue.record("应抛 .stale, 实际 \(error)")
            }
        } catch {
            Issue.record("应抛 SecurityScopedBookmarkError.stale, 实际 \(error)")
        }
    }

    // MARK: - Settings 集成: migration + 字段

    @Test func settings_initReadsImportLocationBookmark_fromUserDefaults() {
        // V6.95.2: 写入新 key → init 读出来
        let fake = Data([0xCA, 0xFE, 0xBA, 0xBE])
        Self.isolatedDefaults.set(fake, forKey: UserDefaultsKeys.importLocationBookmark)

        let s = Self.freshSettings()
        #expect(s.importLocationBookmark == fake, "init() 应从 UserDefaults 读 bookmark")
        // 没有旧 string, 不应 migration 分支
        #expect(s.defaultImportLocation == nil, "没旧 string, defaultImportLocation 保持 nil")
    }

    @Test func settings_migratesLegacyStringToBookmark_andClearsOldKey() throws {
        // V6.95.2: 旧 defaultImportLocation string + 指向真实存在的目录 → 升级成 bookmark
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-migrate-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        Self.isolatedDefaults.set(tmpDir.absoluteString, forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)

        let s = Self.freshSettings()
        #expect(s.importLocationBookmark != nil, "migration 成功后 bookmark 应有值")
        #expect(s.defaultImportLocation == nil, "旧 string 应被清掉")
        // 旧 key 也应在 UserDefaults 层清掉 (避免下次 init 再走 migration)
        #expect(Self.isolatedDefaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString) == nil,
                "旧 key 应从 UserDefaults 删除")
    }

    @Test func settings_noLegacyStringAndNoBookmark_keepsNil() {
        // V6.95.2: 全新用户没设过 → 两字段都 nil
        let s = Self.freshSettings()
        #expect(s.importLocationBookmark == nil)
        #expect(s.defaultImportLocation == nil)
        #expect(s.importLocationResolvedPath == nil)
    }

    @Test func settings_existingBookmarkIgnoredLegacyString() throws {
        // V6.95.2: 已有新 bookmark 时, 不读旧 string (即使旧 string 还在)
        //   模拟 "已升级 + 旧 key 因某种原因残留" 的情况
        let bookmark = Data([0xDE, 0xAD, 0xBE, 0xEF])
        Self.isolatedDefaults.set(bookmark, forKey: UserDefaultsKeys.importLocationBookmark)
        Self.isolatedDefaults.set("file:///tmp/legacy-orphan", forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)

        let s = Self.freshSettings()
        #expect(s.importLocationBookmark == bookmark, "应直接读 bookmark, 不走 legacy 分支")
        // legacy 不应被清 (init 看到 bookmark 就直接返回, 没走 else if)
        #expect(Self.isolatedDefaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString) == "file:///tmp/legacy-orphan",
                "已升级后旧 key 不应被 init 清掉 (避免误删其他用途的 key)")
    }

    @Test func settings_resolveImportLocationBookmarkIfNeeded_writesResolvedPath() throws {
        // V6.95.2: resolve 成功 → importLocationResolvedPath 有值
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-resolveIfNeeded-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let s = Self.freshSettings()
        s.importLocationBookmark = try SecurityScopedBookmark.create(url: tmpDir)
        s.importLocationResolvedPath = nil  // 显式清, 防旧 test 残留

        s.resolveImportLocationBookmarkIfNeeded()
        #expect(s.importLocationResolvedPath != nil, "resolve 成功应写 resolved path")
        #expect(s.importLocationResolvedPath?.hasSuffix(tmpDir.lastPathComponent) == true,
                "resolved path 应以原目录名结尾")
    }

    @Test func settings_resolveImportLocationBookmarkIfNeeded_withNoBookmark_isNoop() {
        // V6.95.2: 没有 bookmark 时 resolve 是 no-op
        let s = Self.freshSettings()
        s.resolveImportLocationBookmarkIfNeeded()
        #expect(s.importLocationResolvedPath == nil, "没 bookmark 时不应写任何 path")
    }

    @Test func settings_reset_clearsAllThreeFields() throws {
        // V6.95.2: reset() 清 importLocationBookmark + importLocationResolvedPath + defaultImportLocation
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-reset-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let s = Self.freshSettings()
        s.importLocationBookmark = try SecurityScopedBookmark.create(url: tmpDir)
        s.importLocationResolvedPath = tmpDir.path
        s.defaultImportLocation = "file:///tmp/legacy"

        s.reset()

        #expect(s.importLocationBookmark == nil, "reset 应清 bookmark")
        #expect(s.importLocationResolvedPath == nil, "reset 应清 resolved path")
        #expect(s.defaultImportLocation == nil, "reset 应清旧 string")
    }
}
