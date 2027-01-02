//
//  BaseUITestCase.swift
//  ImageGalleryUITests
//
//  V6.22.10 (Layer 2 e2e 自动化): XCUITest smoke 基类
//   - setUp: 为每个测试创建独立的 SwiftData、PhotoStorage 与 UserDefaults 根目录
//   - tearDown: 清除本次 suite；目标应用终止时清除其 UUID 根目录，绝不触碰默认图库
//   - 每个 test 互不依赖, 失败立即 fail 不 continue
//   - 提供 helper: importTestPhoto (V6.70: 删 dismissOnboardingIfPresent)
//

import AppKit
import XCTest

/// XCTest drives every UI test on the main thread, so the cases are safe to
/// hand to main-actor entry points (setUp/tearDown overrides) as unchecked
/// sendable values; all mutable state is @MainActor-isolated below.
nonisolated class BaseUITestCase: XCTestCase, @unchecked Sendable {
    @MainActor
    private static let maximumLaunchFixtureBytes = 96 * 1_024

    @MainActor
    var app: XCUIApplication!
    @MainActor
    private var isolation: UITestIsolation!
    @MainActor
    private var uiTestRoot: URL { isolation.root }
    @MainActor
    var mediaFixtureToken: String { uiTestRoot.lastPathComponent }
    @MainActor
    var mediaFixtureRoot: URL { uiTestRoot }

    /// Tests that need a photo start with a small, in-process fixture payload.
    /// The target app writes it inside its own isolated root before importing.
    @MainActor
    class var requiresUITestImportFixture: Bool { false }
    /// Viewer navigation tests opt into several uniquely named copies of the
    /// fixture. Other suites keep the original single-photo contract.
    @MainActor
    class var uiTestImportFixtureCount: Int { 1 }
    @MainActor
    class var uiTestImportPayload: (Data, String)? { nil }
    @MainActor
    class var uiTestIncludesMixedImage: Bool { false }
    @MainActor
    class var uiTestExtraImportPayload: (Data, String)? { nil }
    @MainActor
    class var uiTestAutoOpensFixtureViewer: Bool { false }
    @MainActor
    class var additionalLaunchArguments: [String] { [] }

    /// XCTest invokes lifecycle callbacks on the main thread; the override
    /// itself must stay nonisolated to match XCTestCase.
    nonisolated override func setUp() {
        super.setUp()
        MainActor.assumeIsolated {
            // V6.22.10: 失败立即停 — 防止后续 step 掩盖真因
            continueAfterFailure = false

            isolation = UITestIsolation()
            app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
            isolation.configure(app)
            let language = TestLanguage.active
            app.launchArguments += [
                // Expected labels resolve through TestCopy in the same
                // language, so app and assertions stay in step.
                "-AppleLanguages", language.appleLanguagesArgument,
                "-AppleLocale", language.appleLocale,
            ]
            app.launchArguments += type(of: self).additionalLaunchArguments
            if type(of: self).requiresUITestImportFixture {
                configureUIImportFixture()
                if type(of: self).uiTestAutoOpensFixtureViewer {
                    app.launchArguments.append("-uitest-open-fixture-viewer")
                }
                XCTAssertTrue(app.launchArguments.contains("-uitest-import-data"), "UI 测试 fixture 参数应已写入启动配置")
            }
            app.launch()
            // The app rejects invalid isolation before opening a persistent store.
            waitForForegroundLaunch()
        }
    }

    nonisolated override func tearDown() {
        MainActor.assumeIsolated {
            app?.terminate()
            isolation?.clearDefaults()
        }
        super.tearDown()
    }

    // MARK: - Helpers

    /// The system can shift a popover sideways to keep it on screen. Check the
    /// button against the visible header's bounds, not the left-aligned title.
    @MainActor
    func assertMessagesAnchored(to button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let title = app.staticTexts[TestCopy.string("messageCenterTitle")]
        let close = app.buttons["messageCenterClose"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(close.waitForExistence(timeout: 5), file: file, line: line)
        let buttonFrame = button.frame
        let titleFrame = title.frame
        let closeFrame = close.frame
        let contentPadding: CGFloat = 20
        XCTAssertGreaterThanOrEqual(buttonFrame.midX, titleFrame.minX - contentPadding, file: file, line: line)
        XCTAssertLessThanOrEqual(buttonFrame.midX, closeFrame.maxX + contentPadding, file: file, line: line)
        XCTAssertGreaterThan(titleFrame.minY, buttonFrame.maxY, file: file, line: line)
    }

    @MainActor
    private func waitForForegroundLaunch() {
        let deadline = Date().addingTimeInterval(30)
        var lastActivation = Date.distantPast
        while app.state != .runningForeground, Date() < deadline {
            // macOS can leave focus on the terminal (or another app) while the
            // runner finishes setup. Keep asking for the foreground instead of
            // only observing: a background window silently swallows every
            // synthesized click, which then fails far away from the real cause.
            if Date().timeIntervalSince(lastActivation) > 1 {
                lastActivation = Date()
                app.activate()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        XCTAssertTrue(
            app.state == .runningForeground,
            "目标应用未进入前台（state=\(app.state.rawValue)）；隔离根 \(uiTestRoot.path) 可能未被接受"
        )
    }

    /// The delete confirmation is a SwiftUI alert. Its buttons are AppKit
    /// buttons built from the alert's actions, so the identifier declared on
    /// the SwiftUI `Button` is not guaranteed to survive the bridge. Resolve
    /// the action by identifier first and fall back to its localized title
    /// inside whichever container macOS actually presented.
    @MainActor
    func destructiveConfirmButton(
        identifier: String,
        titles: [String],
        timeout: TimeInterval = 5
    ) -> XCUIElement? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            let containers = [
                app.dialogs.firstMatch,
                app.sheets.firstMatch,
                app.windows
                    .matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow"))
                    .firstMatch,
            ]
            for container in containers where container.exists {
                let byIdentifier = container.buttons[identifier]
                if byIdentifier.exists { return byIdentifier }
                for title in titles {
                    let byTitle = container.buttons[title]
                    if byTitle.exists { return byTitle }
                }
            }
            let global = app.buttons[identifier]
            if global.exists { return global }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        return nil
    }

    /// Diagnose a missing confirmation without dumping the whole hierarchy.
    @MainActor
    func confirmationDiagnostics() -> String {
        let dialogLabels = app.dialogs.firstMatch.exists
            ? app.dialogs.firstMatch.buttons.allElementsBoundByIndex.map(\.label)
            : []
        let sheetLabels = app.sheets.firstMatch.exists
            ? app.sheets.firstMatch.buttons.allElementsBoundByIndex.map(\.label)
            : []
        return "dialogs=\(app.dialogs.count) sheets=\(app.sheets.count) "
            + "dialogButtons=\(dialogLabels) sheetButtons=\(sheetLabels)"
    }

    /// Transfers a small image through launch arguments. The target app writes
    /// it under its own validated test root before importing it.
    @MainActor
    func configureUIImportFixture() {
        let (data, fileExtension) = type(of: self).uiTestImportPayload ?? Self.resolvedFixturePayload()
        app.launchArguments += [
            "-uitest-import-data", data.base64EncodedString(),
            "-uitest-import-extension", fileExtension,
            "-uitest-import-count", "\(max(1, min(60, type(of: self).uiTestImportFixtureCount)))",
        ]
        if type(of: self).uiTestIncludesMixedImage {
            app.launchArguments += ["-uitest-import-extra-png", Self.makeFallbackFixturePNG().base64EncodedString()]
        }
        if let (extra, fileExtension) = type(of: self).uiTestExtraImportPayload {
            app.launchArguments += ["-uitest-import-extra-data", extra.base64EncodedString(),
                                    "-uitest-import-extra-extension", fileExtension]
        }
    }

    /// Resolves the shared fixture payload once so suites that do not inherit
    /// `BaseUITestCase` — the opt-in performance baselines — can request the
    /// same import through the app's own isolated root.
    @MainActor
    class func uiTestImportFixtureLaunchArguments(count: Int) -> [String] {
        let (data, fileExtension) = resolvedFixturePayload()
        return [
            "-uitest-import-data", data.base64EncodedString(),
            "-uitest-import-extension", fileExtension,
            "-uitest-import-count", "\(max(1, min(3, count)))",
        ]
    }

    @MainActor
    private class func resolvedFixturePayload() -> (Data, String) {
        let data: Data
        let fileExtension: String
        if let fixture = Self.findTestImageURL(),
           let fixtureData = try? Data(contentsOf: fixture),
           let image = NSImage(data: fixtureData),
           image.size.width > 32,
           image.size.height > 32,
           fixtureData.count <= Self.maximumLaunchFixtureBytes {
            data = fixtureData
            fileExtension = fixture.pathExtension.lowercased()
        } else {
            // A deterministic, non-private fixture keeps screenshot baselines
            // visually meaningful even when Xcode resource copying is delayed.
            data = Self.makeFallbackFixturePNG()
            fileExtension = "png"
        }
        let encoded = data.base64EncodedString()
        XCTAssertLessThanOrEqual(data.count, Self.maximumLaunchFixtureBytes)
        XCTAssertLessThanOrEqual(encoded.utf8.count, Self.maximumLaunchFixtureBytes * 4 / 3 + 4)
        return (data, fileExtension)
    }

    @MainActor
    class func makeFallbackFixturePNG(scale: CGFloat = 1) -> Data {
        let size = NSSize(width: 320 * scale, height: 240 * scale)
        let image = NSImage(size: size)
        image.lockFocus()
        NSAffineTransform(transform: AffineTransform(scale: scale)).concat()
        NSColor(calibratedRed: 0.12, green: 0.35, blue: 0.72, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: 320, height: 240).fill()
        NSColor(calibratedRed: 0.88, green: 0.48, blue: 0.24, alpha: 1).setFill()
        NSBezierPath(rect: NSRect(x: 160, y: 0, width: 160, height: 240)).fill()
        NSColor.white.withAlphaComponent(0.82).setFill()
        NSBezierPath(ovalIn: NSRect(x: 119, y: 71, width: 82, height: 82)).fill()
        NSColor.black.withAlphaComponent(0.18).setFill()
        NSBezierPath(roundedRect: NSRect(x: 48, y: 36, width: 224, height: 24),
                     xRadius: 12, yRadius: 12).fill()
        image.unlockFocus()

        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            XCTFail("Unable to build deterministic UI-test fixture")
            return Data()
        }
        return png
    }

    /// dismiss onboarding sheet 如果存在 (不在 AppLaunchTest 调用, 那个 test 故意保留它)
    ///   V6.70: 删 dismissOnboardingIfPresent — OnboardingView 取消, helper 无 caller
    //   ImportTest / UndoTest / SelectionAndDeleteTest 各删 1 行 caller

    /// 通过原生 collection item 的稳定 accessibility identifier 获取首张照片。
    /// 限定为 `.group`，使 helper 的查询类型与生产 AX 合约一致。
    /// 返回值是 XCUIElement (first match), UI test 调用 .waitForExistence(timeout: ...) 验证
    @MainActor
    func firstPhotoCell() -> XCUIElement {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'photoCell-'")
        return app.groups.matching(predicate).firstMatch
    }

    /// Recursively locates the optional sample image bundled by Xcode.
    /// The caller falls back to a built-in 1×1 PNG if resource copying is delayed.
    @MainActor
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
        return sourceURL
    }
    /// V6.166.18 (P0 fix): helper 数 grid 内 cell 数量
    @MainActor
    func photoCellCount() -> Int {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'photoCell-'")
        return app.groups.matching(predicate).count
    }

    @MainActor
    func importTestPhoto() {
        // Fixture setup is performed once in setUp.
    }
}

extension XCTestCase {
    /// Attaches a visual baseline artifact.
    ///
    /// Element captures are reliable for the library window. The Settings
    /// scene is an AppKit panel whose window server surface cannot be captured
    /// per element — `element.screenshot()` fails outright with "Image creation
    /// failed" — so that window is captured from the display instead. These
    /// screenshots are review artifacts, not assertions; a wider crop is better
    /// than aborting the case.
    @MainActor
    func attachBaselineScreenshot(of element: XCUIElement, named name: String) {
        let screenshot = element.elementType == .window
            ? element.screenshot()
            : XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

extension BaseUITestCase {
    /// Scope design evidence to the fixture window, never the desktop.
    @MainActor
    func captureDesignWindow(_ name: String) {
        let window = app.windows["ImageGallery.MainWindow"]
        let attachment = XCTAttachment(screenshot: window.screenshot())
        attachment.name = "design-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
