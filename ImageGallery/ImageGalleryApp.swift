//
//  ImageGalleryApp.swift
//  ImageGallery
//
//  应用入口。注册 SwiftData 容器、设置 AppDelegate、加 View 菜单。
//

import SwiftUI
import AppKit
import SwiftData
import os  // V6.08: ModelContainer 启动失败 log


// AppDelegate：处理应用层 macOS 事件
// V3.7.1 重写: 自实现窗口 frame 持久化 (替换 V6.12.6 的 setFrameAutosaveName, 不 work)
//   - 原因: setFrameAutosaveName 在 SwiftUI Scene 创建的 NSWindow 不生效
//     (SwiftUI 自己管 frame state, AppKit autosave 绑不住)
//   - 修法: NSWindowDelegate 监 windowDidResize/windowDidMove 写 UserDefaults
//     + applicationDidFinishLaunching 读 UserDefaults setFrame 恢复
//   - 4 个 key (size.w/h, position.x/y) — 简单, 不污染其他 key
//   - Photos.app / Finder / Safari 标准行为: 关在哪开回来还在哪
// V6.142: AppDelegate 拆 3 file (Lifecycle / WindowFrame / URLScheme), 跟 V6.128 / V6.141 范式一致
// 留 ImageGalleryApp.swift 只含 ivar + 注释, 实际实现走 extension (extension AppDelegate 形式)
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {  // access-scan: ignore nsobject_mainactor_missing AppKit NSObject 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效 (V6.199.5)
    // V6.95.0: observer token — DistributedNotificationCenter.addObserver 需配对 removeObserver
    //   retained as ivar so applicationWillTerminate 能 unregister
    //   跟 lifecycle 一起留 ImageGalleryApp.swift (跟 willTerminate 配对, 留一起清晰)
    // V6.155: 改 private → internal (no modifier). 之前 private 跨 .swift 文件不可见 (extension 在不同 file)
    //   AppDelegate+Lifecycle.swift 报 "'accessibilityObserverToken' is inaccessible due to 'private' protection level"
    //   fileprivate 也不行 (per-file scope, extension 在不同 file) → 用 internal (module scope, AppDelegate 整个 module 内部可见)
    var accessibilityObserverToken: NSObjectProtocol?

    // V6.94.0: -uitest-reset-store 在 applicationWillFinishLaunching 处理 (早于 init)
    //   必须在 ImageGalleryApp.init() 之前删 SwiftData store + WAL files,
    //   否则 ModelContainer 第一次 try 命中旧文件句柄, 删文件会被拒
    // V6.142: lifecycle 4 funcs (willFinish / didFinish / willTerminate / shouldTerminate) → AppDelegate+Lifecycle.swift

    // V6.142: window frame 持久化 (attachToAllWindows / attach / applyStoredFrameIfAny / windowDidResize / windowDidMove / saveFrame) → AppDelegate+WindowFrame.swift

}

@main
struct ImageGalleryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    // V3.6.7: 手动建 ModelContainer（SwiftData 26.5 SDK 的 modelContainer modifier 没 VersionedSchema 重载）
    let modelContainer: ModelContainer

    // V5.59-3: 单一 shared UserSettings 实例——@State 生命周期 = app 生命周期
    //   ContentView/ContentViewModel/SettingsView/menu commands 全部走这同一实例
    //   UserSettings.init() V5.58-1 从 UserDefaults 读 13 字段
    @State private var sharedSettings = UserSettings()

    // V5.60-7: ⌘? cheat sheet 状态——sheet 模式弹 KeyboardShortcutsSheet
    @State private var showShortcutsSheet = false

    init() {
        // V3.6.7: 显式 VersionedSchema + MigrationPlan
        // 之前用 [Photo.self, Folder.self, Tag.self] 隐式 schema，依赖 SwiftData 轻量级自动迁移
        // 显式后：schema 版本可追溯 + 未来加字段有安全迁移路径
        // V6.95.16.10: 改用 ImageGallerySchemaV2 (V3 schema 删了)
        //   V6.94.1 加 V3 schema 描述 markupData 字段, 但 schema.models 引用顶层 Photo class
        //     SwiftData macro 生成 3 个 schema 的 versionChecksum 完全一样
        //     运行时: "Duplicate version checksums detected" Thread 1 fatal
        //   修法: 删 V3 schema, ImageGalleryApp 用 V2 (ImageGalleryMigrationPlan 已同步)
        //   Photo.markupData 字段 (V6.94.1 加的) 保留, runtime 用 MarkupService.compose 调
        //   SwiftData 容忍 runtime Photo 字段集 ≠ V2 schema 字段集 (V6.75 决策)
        let schema = Schema(versionedSchema: ImageGallerySchemaV2.self)
        // ModelConfiguration() 默认值：sqlite store 在 Application Support/ 目录
        let config = ModelConfiguration()
        // V6.08: try! → do/catch + 自动重置 store——SwiftData 损坏 / schema 不兼容自愈
        //   之前: try! 启动崩溃, 用户被迫用 terminal 删 store 文件
        //   现在: 第一次失败删 store 重试, 绝大多数 schema 损坏情况自动恢复
        //   二次失败才 fatalError (OS-level 完全不可用: 磁盘满 / 权限完全拒绝)
        do {
            modelContainer = try ModelContainer(
                for: schema,
                migrationPlan: ImageGalleryMigrationPlan.self,
                configurations: config
            )
        } catch {
            Self.logger.error("ModelContainer 启动失败, 尝试重置 store: \(String(describing: error))")
            // V6.12: do/catch 替 try? removeItem——sandbox 权限 / 文件占用 / ACL 时
            //   删除静默失败, 下次 try ModelContainer 撞同一个 corrupt 文件, fatalError
            //   V6.08 commit 当时吞错 (OS-level 完全不可用就走 fatalError 提示用 terminal),
            //   实际 silent 失败让用户/开发者失去诊断线索。Logger.error 至少留线索
            do {
                try FileManager.default.removeItem(at: config.url)
                Self.logger.info("旧 store 删除成功: \(config.url.lastPathComponent, privacy: .public)")
            } catch {
                Self.logger.error("旧 store 删除失败: \(error.localizedDescription, privacy: .public) — 重试 ModelContainer 仍可能撞同文件")
            }
            do {
                modelContainer = try ModelContainer(
                    for: schema,
                    migrationPlan: ImageGalleryMigrationPlan.self,
                    configurations: config
                )
                Self.logger.info("ModelContainer 重置成功, 旧 store 已删")
            } catch {
                // V6.22.5: fatalError 前加 .critical 级 logger (bug-scan HIGH → 但 V6.08 设计
                //   保留 fatalError, 给终端用户的"删除 store 文件"指引)
                //   logger.critical 输出到 Console.app 便于远程诊断
                Self.logger.critical("ModelContainer 重置后仍失败 (OS-level 完全不可用): \(String(describing: error), privacy: .public)")
                // bug-scan-allow: V6.08 设计 — SwiftData 完全不可用是 OS-level 不可恢复,
                //   fatalError 是最后一道防线引导用户去 terminal 删 store 文件
                fatalError("ModelContainer 重置后仍失败: \(String(describing: error))")
            }
        }
    }

    private static let logger = Logger.app  // V6.95.1 (audit C23): 走 Log.swift 集中常量, 取代 ad-hoc subsystem

    // V5.59-3: 删 3 个 userDefaults-based bindings (showSidebarBinding/showDetailBinding/viewModeBinding)
    //   menu items 现在改用 $sharedSettings.X (V5.59-3 下面命令)——
    //   @Observable sharedSettings 自动广播, menu 改 → ContentView/SettingsView 即时同步
    //   删下面 extension Binding<Bool>(userDefaults:) helper (L185-191)——不再用

    // V6.142: URL scheme handler (handleOpenURL) → AppDelegate+URLScheme.swift


    // V6.96.35.2 (阶段 3 视图与窗口重构 P0-3, Settings scene 固定 size + resizability): 加 .defaultSize + .windowResizability
    //   之前 V4.13.0: Settings scene 0 modifier, 第一次打开 Settings 是 macOS default size (~ 480×300)
    //   bug: 用户 ⌘, 打开 Settings → 看到 default 大小窗口, 不是 macOS 真版 Settings 范式
    //     - macOS Sonoma+ 真版 Settings (System Settings): 固定 size, 不能 resize
    //     - 第三方 app (Photos / Music / Mail) 的 Settings 偏好: 固定 size, 不能 resize
    //     - 当前 V6.96.x: Settings window 大小由 SwiftUI defaultSize 推断, 用户可拖边界 resize
    //   改: 加 .defaultSize(width: 720, height: 480) + .windowResizability(.contentSize)
    //     - .contentSize: window 固定 size, 跟 SettingsView 内部 SwiftUI layout 计算匹配
    //     - 720×480: macOS 13+ 标准 Settings 窗口 size (跟 System Settings 视觉接近)
    //     - 跟 WindowGroup .defaultSize 1280×800 主窗口区分 (主窗口是 contentMinSize, Settings 是 contentSize 固定)
    //   视觉: 第一次 ⌘, 打开 Settings → 720×480 标准大小 → 用户不能 resize → 跟 macOS 真版一致
    //   0 业务代码改动 (SettingsView 0 改, scene 0 改, .commands 0 改)
    //   0 风险 (Settings scene 是独立 window, 不影响主窗口; SettingsView 用 SwiftUI layout 自适应, 改 size 无影响)
    //   验证: build 时 SwiftUI macOS 13+ API .windowResizability(.contentSize) 可用 (deployment target 15.5)
    //   替代: 不加 .windowResizability (.contentSize) — Settings 跟主窗口一样可 resize — 跟 macOS 真版不一致, 不做

    // V6.96.35 (阶段 3 视图与窗口重构 P0-1, WindowGroup / scene 化统一): 恢复 .windowToolbarStyle(.unified)
    //   之前 V4.8.0: 删 .windowToolbarStyle(.unified) — 当时 NSToolbar (AppKit) 在 ContentView.configureNSToolbar
    //     直接设 window.toolbarStyle = .unified, SwiftUI 跟 AppKit 双重设置冲突, 撤回 SwiftUI 这边
    //   V6.74.2: 删 NSToolbar / ToolbarController 整文件, SwiftUI .toolbar { } 100% 接管所有 toolbar items
    //     ContentView+WindowChrome.swift / ContentView+ToolbarSync.swift 已删, configureNSToolbar 不存在
    //     V4.8.0 双重设置冲突的根因 (AppKit NSToolbar 直接设) 消失 → 可以安全恢复 SwiftUI .windowToolbarStyle
    //   改: WindowGroup 加 .windowToolbarStyle(.unified) 显式 macOS 13+ 标准 toolbar style
    //     - .unified: toolbar 跟 title bar 合并为 1 行, 跟 macOS Sonoma+ 系统标准一致
    //     - macOS Photos 真版: 也是 .unified (toolbar 跟 title 同一行)
    //     - 之前 default 是 .automatic (macOS 12 之前 old style, toolbar 跟 title bar 分开两行)
    //   视觉: toolbar 跟 title bar 从 2 行变 1 行, 节省 28pt 纵向空间 (跟 NSToolbar 时期 1 行统一行为恢复)
    //   0 业务代码改动 (Commands / menu items 0 改, WindowGroup 内部 view 0 改)
    //   0 风险 (NSToolbar 已删, 双重设置冲突根因消失, 跟 V6.74.2 删 NSToolbar 同步)
    //   同步: P0-1.2 评估 openWindow hook — 当前 0 caller, Settings scene 已自动绑定 ⌘,
    //     V6.22.6 已删 SettingsLink (避免重复 "设置…" 菜单项), 引入 openWindow 会再次重复
    //     决定: 不动 openWindow — 0 caller + 0 visual benefit + 1 改 1 风险
    //     留 P3 future: 多窗口 (audit C20 P2) 启用 openWindow(id: "main" / "settings" / "photoDetail")
    //   验证: build 时 SwiftUI macOS 13+ API .windowToolbarStyle 可用 (deployment target 15.5)
    //   替代: .expanded 风格 (toolbar 跟 title bar 分开 2 行) 显式选择 — Photos 真版不是这个, 不做

    // V6.155 (UI refactor 11/?): 恢复 var body: some Scene
    //   V6.142 抽 AppDelegate 到 3 file 时误删 var body (原 L303-500, 197 行)
    //   App protocol 要求 body: some Scene, 缺则报 "Type 'ImageGalleryApp' does not conform to protocol 'App'"
    //   修: 从 HEAD git history 恢复 197 行 (WindowGroup + Settings + .commands 全集)
    //   同步 fix: Self.handleOpenURL → AppDelegate.handleOpenURL (handleOpenURL 已抽到 AppDelegate+URLScheme.swift)
    var body: some Scene { bodyContent }
}
