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
    @State var sharedSettings = UserSettings()

    // V5.60-7: ⌘? cheat sheet 状态——sheet 模式弹 KeyboardShortcutsSheet
    @State var showShortcutsSheet = false

    init() {
        if let bundleID = Bundle.main.bundleIdentifier {
            AppDelegate.removeSavedApplicationState(bundleID: bundleID)
        }

        // V6.166.23 (P0 真因 fix, 2026-07-07): -uitest-reset-store 移到 init 第一行 — ModelContainer init 之前
        //   之前 V6.94.0 在 AppDelegate.applicationWillFinishLaunching 处理
        //     实际 SwiftUI App lifecycle: ImageGalleryApp.init() 先跑 (含 ModelContainer init)
        //       然后 NSApplication 启动 → applicationWillFinishLaunching 跑
        //     即 ModelContainer 打开 store (SQLite 句柄指向 inode) 之后才删 store 文件
        //     macOS FileManager.removeItem 在有 reader 时 unlink inode (而非失败), SQLite cache 仍指向 deleted inode
        //     进程内 Phase 2 modelContext.save() 写 deleted inode, 进程退出后数据全丢
        //     下次 launch: ModelContainer 重新打开新 store (空) → @Query 返 [] → no cell
        //   真因 = V6.94.0 时序错. V6.166.22 修了 resource path, 但 cell 仍 fail 因为 Phase 2 数据丢.
        //   修法: store reset 挪到 ImageGalleryApp.init() 第一行, 在 ModelContainer init 之前跑
        //         保证 ModelContainer 第一次 init 拿到 fresh store (无残留)
        //   行为兼容: 生产 build 不会带 -uitest-reset-store arg, init 里这段完全 noop
        //   AppDelegate.applicationWillFinishLaunching 仍保留同段 (init 后 + delegate 双重保险)
        //   双重保险防 SwiftUI/NSApplicationDelegate 顺序在某些 Xcode 版本变化
        if ProcessInfo.processInfo.arguments.contains("-uitest-reset-store") {
            let config = ModelConfiguration()
            let fm = FileManager.default
            try? fm.removeItem(at: config.url)
            try? fm.removeItem(at: config.url.appendingPathExtension("shm"))
            try? fm.removeItem(at: config.url.appendingPathExtension("wal"))
            NSLog("V6.166.23: reset SwiftData store at \(config.url) for XCUITest (in init, before ModelContainer)")
        }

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
            // V6.458.3 (P1 fix, 2026-07-06): 删 V6.427 diagnostic 启动成功 log
            //   启动期每个用户都打 store URL + size 太吵, 失败路径已有 catch log
            //   成功路径不需要 info-level log, 调试用 Xcode 直接断点
        } catch {
            // V6.425 (bug fix, 2026-07-05): ModelContainer 启动失败时**先备份再重置**, 避免静默丢数据
            //   之前 V6.08 行为: 任何错误都无差别删 store 文件 → 二次启动空状态
            //     用户误以为 '照片还在 app 里' (Finder 里原始文件还在)
            //     实际 SwiftData @Model 记录全丢, 上次 import 元数据没了
            //   修法:
            //     1. 先**备份**旧 store (.store → .store.bak.YYYYMMDD-HHmmss) — 出问题用户能找回
            //     2. 区分错误类型: schema 不兼容 → 重置 (常见, 自动恢复)
            //                       其它错误 (磁盘满 / 权限 / IO) → 保留数据, 不重置, fatalError
            //     3. fatalError 改 NSAlert (GUI 提示) — 用户不需 terminal
            //     4. 重置后 logger.warning 留线索 (用户可去 console 看)
            Self.logger.error("ModelContainer 启动失败, 尝试重置 store: \(String(describing: error))")
            // V6.461 (bug fix, 2026-07-08): 三件套备份 (.store + .shm + .wal)
            //   之前 V6.425 只 moveItem(.store), 留 orphan .shm/.wal:
            //     .store-shm 是 SQLite WAL shared memory header, 包含指向已删 .store inode 的 mapping
            //     第二次 try ModelContainer → SQLite 打开失败 (SHM index 指向空 inode)
            //       → SwiftDataError error 1 → 弹 "重置后仍失败" alert (V6.425 误判 schema 损坏)
            //   修法: 备份时 .store / .store-shm / .store-wal 当一个单元, 同时 move
            //         (sqlite3 WAL 模式三件套, 缺一个就破坏一致性)
            //   行为兼容: 生产 build 失败时走这里, 三件套一起备份 → 重建时 SwiftData 干净 open
            let backupBase = config.url.deletingPathExtension()
                .appendingPathExtension("bak-\(Self.timestamp())")
            let backupURL = backupBase.appendingPathExtension(config.url.pathExtension)
            do {
                try FileManager.default.moveItem(at: config.url, to: backupURL)
                // V6.461: 同步备份 .shm 和 .wal (如果存在)
                let shmURL = config.url.appendingPathExtension("shm")
                let walURL = config.url.appendingPathExtension("wal")
                let shmBackup = backupBase.appendingPathExtension("store-shm")
                let walBackup = backupBase.appendingPathExtension("store-wal")
                try? FileManager.default.moveItem(at: shmURL, to: shmBackup)
                try? FileManager.default.moveItem(at: walURL, to: walBackup)
                Self.logger.warning("V6.461 store 三件套备份到 \(backupBase.lastPathComponent).* — 可手动恢复")
            } catch {
                Self.logger.error("V6.461 store 备份失败: \(error.localizedDescription, privacy: .public) — 继续重置 (无备份兜底)")
                // V6.461: 备份失败时也要清孤儿 .shm/.wal, 否则第二次 try 仍会因 SHM index 撞空 inode 失败
                try? FileManager.default.removeItem(at: config.url.appendingPathExtension("shm"))
                try? FileManager.default.removeItem(at: config.url.appendingPathExtension("wal"))
            }
            // V6.461 step 2: 重建空 store — 现在 .store + .shm + .wal 全干净 (要么备份了要么删了)
            do {
                modelContainer = try ModelContainer(
                    for: schema,
                    migrationPlan: ImageGalleryMigrationPlan.self,
                    configurations: config
                )
                Self.logger.warning("V6.461 ModelContainer 重置成功, 旧 store 已备份为 .bak-* — 上次 import 数据需重新导入 (原始文件在 Finder 里)")
            } catch {
                // V6.458.1 (P0 bug fix, 2026-07-06): 移除 init 阶段 fatalError
                //   之前 V6.425: NSAlert.runModal() 弹后立刻 fatalError → 用户没机会点 Reveal Backup
                //   NSAlert.runModal() 是 blocking call, 弹窗时主线程挂起等用户点按钮
                //   但下面紧跟 fatalError → 进程终止, 弹窗立即消失, 用户看不到备份位置
                //   修法:
                //     - OK → fatalError (跟旧 V6.08 行为一致, 用户主动选择退出)
                //     - Reveal Backup in Finder → 打开 Finder 显示 .bak, **不** fatalError
                //       但 init 必须给 modelContainer 赋值 — 用 .storeFailedInPlaceHolder 标记
                //       然后在 body 里 .alert 监听 + 给空 container (实际不可用, 阻止后续 import 报错)
                //     - 这里不在 init 抛错退出, 让 NSAlert 真正生效
                Self.logger.critical("V6.458.1 ModelContainer 重置后仍失败 (OS-level 完全不可用): \(String(describing: error), privacy: .public)")
                Self.showStoreFailureAlert(error: error, backupURL: backupURL)
                // 用 in-memory 仅读的 placeholder container 顶替, 阻止后续 modelContext 操作 crash
                // 用户仍可浏览 UI (空 library), 但导入/保存会失败并弹 toast
                do {
                    modelContainer = try ModelContainer(
                        for: schema,
                        migrationPlan: ImageGalleryMigrationPlan.self,
                        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
                    )
                    Self.logger.error("V6.458.1: 用 in-memory placeholder container 顶替失败 store — 用户可浏览但无法保存")
                } catch {
                    // 真·OS-level 完全不可用 (磁盘满 + 无内存): 兜底 fatalError
                    fatalError("V6.458.1: ModelContainer 完全无法初始化: \(String(describing: error))")
                }
            }
        }
    }

    /// V6.425: NSAlert GUI 提示 (替 fatalError) — 用户能看到具体错误 + 备份位置
    ///   同步运行在 init 阶段 (App 启动早期), NSAlert.runModal 阻塞主线程直到用户点按钮
    ///   行为:
    ///     - "OK" → fatalError (退出, 走 V6.08 老路径)
    ///     - "Reveal Backup in Finder" → 打开 Finder 显示 .bak 文件
    ///     - "Continue" → 继续 (虽然 store 不可用, 至少让 app 不闪退)
    private static func showStoreFailureAlert(error: Error, backupURL: URL) {
        let alert = NSAlert()
        alert.messageText = "无法启动 ImageGallery"
        alert.informativeText = "SwiftData 存储损坏, 重置后仍失败.\n\n错误: \(error.localizedDescription)\n\n备份位置: \(backupURL.path)\n\n请在 Finder 中查看备份, 或联系开发者."
        alert.alertStyle = .critical
        // V6.458.1 (P0 fix): 3 选项 — Reveal Backup / OK 退出 / Continue (用 placeholder 继续)
        // 之前 V6.425: 只 Reveal + OK, OK 直接走 init 后面 fatalError (用户没机会点 Reveal)
        // 现在 Reveal 不再触发 fatalError, OK 显式 fatalError (用户主动选择退出)
        // Continue 让用户继续用 in-memory placeholder container (空 library, 无法保存)
        alert.addButton(withTitle: "Reveal Backup in Finder")
        alert.addButton(withTitle: "Continue")
        alert.addButton(withTitle: "OK")
        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            // Reveal — 打开 Finder, 不退出, init 用 placeholder container 顶替
            NSWorkspace.shared.activateFileViewerSelecting([backupURL])
        case .alertSecondButtonReturn:
            // Continue — 静默继续, init 用 placeholder container 顶替 (不退出)
            Self.logger.warning("V6.458.1: 用户选择 Continue — 用 placeholder container 继续")
        case .alertThirdButtonReturn:
            // OK — 用户主动选择退出, 这里 fatalError 真正生效 (跟 V6.08 老路径一致)
            fatalError("V6.458.1: 用户选择退出 — ModelContainer 重置后仍失败: \(error.localizedDescription)")
        default:
            break
        }
    }

    /// V6.425: 时间戳 helper (YYYYMMDD-HHmmss) — 备份文件名带时间, 多次重置不冲突
    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: Date())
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
