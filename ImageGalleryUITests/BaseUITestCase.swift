//
//  BaseUITestCase.swift
//  ImageGalleryUITests
//
//  V6.22.10 (Layer 2 e2e 自动化): XCUITest smoke 基类
//   - setUp: 全 wipe (UserDefaults + PhotoStorage) → 启动 app with -uitest-reset-all
//   - tearDown: wipe PhotoStorage (UserDefaults 每次 setUp 都 wipe)
//   - 每个 test 互不依赖, 失败立即 fail 不 continue
//   - 提供 helper: importTestPhoto (V6.70: 删 dismissOnboardingIfPresent)
//

import XCTest

class BaseUITestCase: XCTestCase {

    var app: XCUIApplication!

    /// V6.22.11: 子类覆盖 — 在 setUp launch 前追加 launch args
    ///   之前: ImportTest 在 setUp 之后 terminate+relaunch 加 -uitest-import-dir
    ///     不可靠 — terminate 在 Xcode 26 runner 上 hang 60s timeout
    ///   现在: setUp 直接带 -uitest-import-dir, import 在 app startup 时自动跑
    ///     单 launch, no relaunch, race-free
    ///   AppLaunchTest 不覆盖 → 只 reset, onboarding 必弹 (smoke pass)
    ///   ImportTest/SelectionAndDeleteTest/UndoTest 覆盖 → reset + import-dir
    class var uitestLaunchArguments: [String] { [] }

    override func setUp() {
        super.setUp()
        // V6.22.10: 失败立即停 — 防止后续 step 掩盖真因
        continueAfterFailure = false

        app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        // V6.22.10: -uitest-reset-all 清 UserDefaults → onboarding 必弹, viewMode 重置
        //   让 AppLaunchTest 能验证"first-run onboarding 弹"逻辑
        // V6.22.11: 子类 uitestLaunchArguments 追加 (e.g. -uitest-import-dir)
        app.launchArguments += [
            "-uitest-reset-all",
            "-uitest-reset-store",  // V6.94.0: reset SwiftData store — 解决 600+ 累积残留
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US@currency=USD",
        ]
        app.launchArguments += Self.uitestLaunchArguments
        app.launch()
    }

    override func tearDown() {
        // V6.22.10: 清理 PhotoStorage 目录 (UserDefaults 下一 test setUp 重 wipe)
        wipePhotoStorage()
        super.tearDown()
    }

    // MARK: - Helpers

    /// 删 PhotoStorage 目录里所有图片文件, 保留目录
    ///   - 跟 prod PhotoStorage.shared.photosDirectory 路径一致
    ///   - 不动 .DS_Store 等隐藏文件
    func wipePhotoStorage() {
        // V6.22.10: 用 prod PhotoStorage 路径, 不硬编码 — 单一真相源
        let appSupportBase = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let photoDir = appSupportBase
            .appendingPathComponent("ImageGallery", isDirectory: true)
            .appendingPathComponent("Photos", isDirectory: true)

        guard FileManager.default.fileExists(atPath: photoDir.path) else { return }

        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp"]
        if let contents = try? FileManager.default.contentsOfDirectory(at: photoDir, includingPropertiesForKeys: nil) {
            for url in contents where imageExts.contains(url.pathExtension.lowercased()) {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    /// dismiss onboarding sheet 如果存在 (不在 AppLaunchTest 调用, 那个 test 故意保留它)
    ///   V6.70: 删 dismissOnboardingIfPresent — OnboardingView 取消, helper 无 caller
    //   ImportTest / UndoTest / SelectionAndDeleteTest 各删 1 行 caller

    /// V6.166.18 (P0 fix): helper 拿第一个 photo cell — 通过 accessibilityIdentifier 找
    ///   之前: app.collectionViews.cells.element(boundBy: 0) — SwiftUI ScrollView+LazyVStack 不是 collection view
    ///         → collectionViews query 返空 → cell 不存在 → waitForExistence fail
    ///   修法: PhotoThumbnailView 加 accessibilityIdentifier("photoCell-{uuid}")
    ///         UI test 用 descendants(matching: .any).matching(identifier: "photoCell-*") 找
    /// V6.166.18 (P0 fix): helper 拿第一个 photo cell — 通过 accessibilityIdentifier 找
    ///   之前: app.collectionViews.cells.element(boundBy: 0) — SwiftUI ScrollView+LazyVStack 不是 collection view
    ///         → collectionViews query 返空 → cell 不存在 → waitForExistence fail
    ///   修法: PhotoThumbnailView 加 accessibilityIdentifier("photoCell-{uuid}")
    ///         UI test 用 descendants(matching: .any).matching(identifier: "photoCell-*") 找
    /// 返回值是 XCUIElement (first match), UI test 调用 .waitForExistence(timeout: ...) 验证
    func firstPhotoCell() -> XCUIElement {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'photoCell-'")
        return app.descendants(matching: .any).matching(predicate).firstMatch
    }

    /// V6.166.22 (P0 fix): 递归查找 sample-photo.png — 适配 fileSystemSynchronizedGroups 嵌套目录
    ///   之前: `resourceURL.appendingPathComponent("sample-photo.png")` 假设文件在顶层
    ///     但 `Resources/test-fixtures/sample-photo.png` 在嵌套目录, guard fileExists 返 false
    ///     → uitestLaunchArguments 返 [] → import 不跑 → grid 空 → "Cell should appear" fail
    ///   修法: 在 resourceURL 子目录递归找 sample-photo.png, 找到返 URL
    ///   范式: 跟 FileManager.enumerator(at:) V6.166.18 ExtensionAccessTests 同
    /// V6.460 (P0 真 fix, 2026-07-08): 找到后 stage 到 ImageGallery 自己 Application Support container
    ///   原因: ImageGallery.app 启用了 App Sandbox (ImageGallery.entitlements)
    ///   test bundle 的 resourceURL 指向 UITests.xctest 内 — 跨 process, 不在 ImageGallery sandbox container 内
    ///   → ImageGallery 拿到 launch arg `-uitest-import-dir /path/to/UITests.xctest/...` 后, 尝试
    ///   contentsOfDirectory(at:) 读 UITests bundle 目录, macOS sandbox 直接拒绝 (无 user-selected entitlement)
    ///   → 所有 11 个 UI test "Cell should appear" 失败
    ///   修法: UITest 把 fixture copy 到 ImageGallery 自己 sandbox 内的 Application Support 路径
    ///         (~/Library/Containers/com.iridescent.ImageGallery/Data/Library/Application Support/ImageGallery/UITestFixtures/)
    ///         这个路径 ImageGallery sandbox 100% 可读
    ///   范式: XCUITest 在 sandbox app 上的标准 fix — 把 fixture stage 到 host app 的 sandbox container
    ///         跟 PhotoStorage.wipePhotoStorage() 用同一个 .applicationSupportDirectory API 一致
    class func findTestImageURL(named name: String = "sample-photo.png") -> URL? {
        guard let resourceURL = Bundle(for: BaseUITestCase.self).resourceURL else { return nil }
        let fm = FileManager.default
        var sourceURL: URL?
        // 1. 直接顶层查找 (flat layout, 部分 Xcode 配置)
        let topLevel = resourceURL.appendingPathComponent(name)
        if fm.fileExists(atPath: topLevel.path) {
            sourceURL = topLevel
        }
        // 2. 递归查找 (nested layout, fileSystemSynchronizedGroups 默认)
        if sourceURL == nil,
           let enumerator = fm.enumerator(at: resourceURL,
                                          includingPropertiesForKeys: nil,
                                          options: [.skipsHiddenFiles]) {
            for case let url as URL in enumerator {
                if url.lastPathComponent == name { sourceURL = url; break }
            }
        }
        guard let source = sourceURL else { return nil }
        // V6.460: stage 到 ImageGallery sandbox container — 不再返回 test bundle 里的源路径
        return stageFixture(source: source, named: name)
    }

    /// V6.460 (P0 fix): Stage test fixture 到 ImageGallery 自己的 Application Support container
    ///   - 路径: ~/Library/Containers/com.iridescent.ImageGallery/Data/Library/Application Support/ImageGallery/UITestFixtures/<name>
    ///   - FileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask) 走的是 sandbox-aware path
    ///     (跟 PhotoStorage.swift 一致), 自动回到容器内
    ///   - 失败 (disk full / ACL) 时返 nil, 让 caller 走 "no fixture, no import" 路径
    private class func stageFixture(source: URL, named name: String) -> URL? {
        let fm = FileManager.default
        guard let appSupportBase = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let fixturesDir = appSupportBase
            .appendingPathComponent("ImageGallery", isDirectory: true)
            .appendingPathComponent("UITestFixtures", isDirectory: true)
        do {
            try fm.createDirectory(at: fixturesDir, withIntermediateDirectories: true)
        } catch {
            // V6.460: 创建目录失败 (sandbox 严 / disk 满) 时返 nil, launch arg 不注入
            return nil
        }
        let dest = fixturesDir.appendingPathComponent(name)
        try? fm.removeItem(at: dest)  // start fresh (避免上次残留)
        do {
            try fm.copyItem(at: source, to: dest)
            return dest
        } catch {
            return nil
        }
    }


    /// V6.166.18 (P0 fix): helper 数 grid 内 cell 数量
    func photoCellCount() -> Int {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'photoCell-'")
        return app.descendants(matching: .any).matching(predicate).count
    }

    /// V6.22.11: deprecated — 改用子类 uitestLaunchArguments 静态属性
    ///   之前 terminate+relaunch 不可靠 (Xcode 26 runner 60s hang)
    ///   现在 import 在 setUp 单 launch 时自动跑 (ImportTest 通过 uitestLaunchArguments 注入 -uitest-import-dir)
    ///   保留函数签名给 V6.22.10 兼容
    func importTestPhoto() {
        // V6.22.11: no-op — setUp already imported via launch arg
        //   ImportTest.test_importPhotoViaLaunchArg 现在只验证 grid 出现 1 cell
    }
}