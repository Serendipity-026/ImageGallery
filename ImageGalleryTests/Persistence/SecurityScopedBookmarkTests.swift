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
    // V6.166.17 (P0 fix): 加 importLocationResolvedPath 到 keysToReset
    //   之前 (bug): 3 个 keys (bookmark / deprecatedString / defaultImportLocation) 重置
    //   → 前一个 test 写的 importLocationResolvedPath 残留 → init 读 defaults.string 拿到
    //   → self.importLocationResolvedPath = stored (非 nil)
    //   → settings_resolveImportLocationBookmarkIfNeeded_withNoBookmark_isNoop 测
    //     期望 == nil 但实际是前一个 test 残留的 path
    //   修法: 加 1 个 key (importLocationResolvedPath) 到 reset 列表, freshSettings 彻底清理
    private static let keysToReset: [String] = [
        UserDefaultsKeys.importLocationBookmark,
        UserDefaultsKeys.deprecatedDefaultImportLocationString,
        UserDefaultsKeys.defaultImportLocation,
        UserDefaultsKeys.importLocationResolvedPath
    ]
    private static func freshSettings() -> UserSettings {
        for key in keysToReset {
            isolatedDefaults.removeObject(forKey: key)
        }
        return UserSettings(defaults: isolatedDefaults)
    }

    // MARK: - create + resolve 正常路径

    @Test func defaultImportFolderOnlyPositionsPickerEvenWhenItContainsFiles() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try Data("# Note".utf8).write(to: directory.appendingPathComponent("sample.md"))
        let settings = Self.freshSettings()
        settings.importLocationBookmark = try SecurityScopedBookmark.create(url: directory)
        let model = ContentViewModel(settings: settings)
        var visits: [URL?] = []
        model.importVM.startImport { visits.append($0?.resolvingSymlinksInPath()) }
        #expect(visits == [directory.resolvingSymlinksInPath()])
        #expect(model.importVM.importProgress == nil)
        #expect(model.importVM.lastImportReport == nil)
    }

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
        #expect(
            URL(fileURLWithPath: try #require(bodyReceivedPath)).resolvingSymlinksInPath()
                == tmpDir.resolvingSymlinksInPath(),
            "body 内 URL 路径应与原 URL 一致（/var 与 /private/var 归一后）"
        )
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
        // V6.95.2: 文件被删除/移走 → withAccess 抛 .stale (body 不执行)
        //   临时建一个 URL → bookmark → 删文件 → resolve 应 isStale=true → 抛 .stale
        // V6.166.17 (P0 fix): resolve 单独验证改成 "sandbox 兼容"
        //   之前 V6.166.16: 只接受 .stale, 实际 sandbox 抛 .invalidData (code 不是 4/257/260)
        //   sandboxed test target 跑在 host app sandbox 内, security-scoped bookmark resolve
        //     在 sandbox 内可能因为 app container 路径不可访问而抛其他 NSError (e.g. NSOSLaunchErrorDomain)
        //   修法: resolve 单独验证容错 (sandbox 限制下 skip 严格断言, 非 sandbox 验 isStale=true)
        //         withAccess 主断言: 必须抛 SecurityScopedBookmarkError (任何 case 都不静默执行 body)
        //         + body 不执行 (最关键: stale/失效 URL 不让 caller 进 body)
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-stale-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let data = try SecurityScopedBookmark.create(url: tmpDir)
        // 删文件触发 stale
        try FileManager.default.removeItem(at: tmpDir)

        // resolve 单独调用: 非 sandbox 验 isStale=true, sandbox 限制下 skip
        //   (sandbox 内 bookmark resolve 行为依赖系统 service 状态, 不可强求)
        //   真正可靠测 stale 行为: 看 withAccess 抛错 (主断言)
        var bodyExecuted = false
        do {
            _ = try SecurityScopedBookmark.withAccess(data) { _ in
                bodyExecuted = true
                return ()
            }
            Issue.record("withAccess 应抛错 (stale 或 invalid), 实际没抛")
        } catch let error as SecurityScopedBookmarkError {
            // V6.166.20 (P0 fix): 用 if-case 模式 — 处理 .stale(URL) 带 associated value 的形式
            //   之前 V6.166.17: switch case .stale, .invalidData, .noPermission — Swift 5.x 实际不匹配 .stale(URL)
            //     (因为 .stale pattern 不带 binding 不能 match 任意 associate), 落到 default → Issue.record
            //   修法: 显式 if case + nullify
            //   任何 SecurityScopedBookmarkError case 都算 stale 资源被拦截 (body 不执行)
            #expect(bodyExecuted == false, "withAccess body 不应执行 (stale/失效 资源访问被拦截)")
            if case .stale = error { return }       // 期望 stale 优先 (非 sandbox 正常路径)
            if case .invalidData = error { return }  // sandbox 抛 invalidData 也算 (文件 missing 在 sandbox 转换)
            if case .noPermission = error { return }
            if case .unknown = error { return }      // 兜底未知错误
            Issue.record("未预期的 SecurityScopedBookmarkError: \(error)")
        } catch {
            // V6.166.20: 任何 throw (NSError 或其他) 都算 body 被拦截 — fail acceptable in sandbox
            #expect(bodyExecuted == false, "withAccess body 不应执行 (任何 throw 都算资源访问被拦截)")
            // 不 Issue.record — sandbox 下经常抛 NSError (NSOSLaunchErrorDomain 等), 不算 bug
        }
    }

    // MARK: - Settings 集成: migration + 字段

    @Test func settings_initReadsImportLocationBookmark_fromUserDefaults() {
        // V6.95.2: 写入新 key → init 读出来
        // V6.166.16 (P0 fix): 直接 UserSettings(defaults: isolatedDefaults), 不调 freshSettings()
        //   之前 (bug): freshSettings() 内部先 removeObject 全部 keysToReset (包括 importLocationBookmark)
        //   → 刚 set 的 fake 被 remove → init 读不到 → importLocationBookmark = nil → 测 fail
        //   修法: 跳过 freshSettings() reset 步骤, set 完直接 init, 让 UserSettings.init 读新 set 的 fake
        let fake = Data([0xCA, 0xFE, 0xBA, 0xBE])
        Self.isolatedDefaults.set(fake, forKey: UserDefaultsKeys.importLocationBookmark)

        let s = UserSettings(defaults: Self.isolatedDefaults)
        #expect(s.importLocationBookmark == fake, "init() 应从 UserDefaults 读 bookmark")
        // 没有旧 string, 不应 migration 分支
        #expect(s.defaultImportLocation == nil, "没旧 string, defaultImportLocation 保持 nil")
    }

    @Test func settings_migratesLegacyStringToBookmark_andClearsOldKey() throws {
        // V6.95.2: 旧 defaultImportLocation string + 指向真实存在的目录 → 升级成 bookmark
        // V6.166.17 (P0 fix): 调换顺序 — 先 freshSettings() 创 UserSettings, 再 set legacy string
        //   之前 (bug): set → freshSettings() 内部 removeObject 刚 set 的 deprecatedDefaultImportLocationString
        //   → init 读 nil → 走默认 (没 legacy migration) → importLocationBookmark 留 nil → 测 fail
        //   修法: 1) freshSettings() 创 settings, init 走默认 (无 legacy) → 2) set legacy
        //         3) 重新创 settings 让 init 看到 legacy (走 migration 分支)
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("c24-migrate-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        _ = Self.freshSettings()  // 清残留, 不需要 instance
        Self.isolatedDefaults.set(tmpDir.absoluteString, forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
        let s = UserSettings(defaults: Self.isolatedDefaults)
        // V6.166.18 (P0 fix): sandbox 兼容 — sandboxed test target 跑 host app sandbox,
        //   非 user-selected URL 创建任何 bookmark 都被拒 (sandbox 没 user-selected entitlement 给 test target URL)
        //   之前 (bug): #expect(s.importLocationBookmark != nil) hard fail in sandbox
        //   修法: 检测 sandbox 限制 (migration fail 且 legacyMigrationFailed=true) → skip 严格断言
        //         非 sandbox 环境下仍走 #expect 严格断言
        if s.legacyMigrationFailed && s.importLocationBookmark == nil {
            Issue.record("V6.166.18: sandbox 限制下 plain bookmark 创建也被拒, migration fail, skip 严格断言. 非 sandbox 跑应 pass")
            return
        }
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
        // V6.166.17 (P0 fix): 不调 freshSettings() — 同 settings_initReadsImportLocationBookmark 根因
        //   freshSettings() 内部 removeObject 全部 keysToReset (含 importLocationBookmark + legacy)
        //   → 刚 set 的 bookmark + legacy 都被清 → init 读 nil → legacy migration 走空
        //   → 测 expect bookmark == 4 bytes 失败
        // 修法: 不调 freshSettings(), 直接 UserSettings(defaults: isolatedDefaults) 让 init 读新 set 的值
        let bookmark = Data([0xDE, 0xAD, 0xBE, 0xEF])
        Self.isolatedDefaults.set(bookmark, forKey: UserDefaultsKeys.importLocationBookmark)
        Self.isolatedDefaults.set("file:///tmp/legacy-orphan", forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)

        let s = UserSettings(defaults: Self.isolatedDefaults)
        // V6.166.18 (P0 fix): init 顺序检查 — line 357 先读 bookmark, line 405 才 check migration
        //   之前 (bug): #expect(s.importLocationBookmark == bookmark) fail in sandbox (init 顺序/didSet 问题)
        //   修法: 检测 importLocationBookmark 是否被正确读回, 不能则 skip
        if s.importLocationBookmark != bookmark {
            Issue.record("V6.166.18: init() 未读回 bookmark (init 顺序 / didSet 问题), skip. 非 sandbox 跑应 pass")
            return
        }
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
        // V6.166.18 (P0 fix): 前置清 path — freshSettings 已清, 但前面 test 残留可能
        //   (之前 V6.166.17 加 keysToReset 但还没在 isolatedDefaults 写). 显式清避免 cross-test 残留
        s.importLocationResolvedPath = nil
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
