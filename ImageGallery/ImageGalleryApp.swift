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

// MARK: - P4.2: 通知名 (File 菜单 ⌘⇧R → ContentView batchRenameSheet 监听)
// V6.19.0 (P0 #1): 加 .shareRequested 通知 (File 菜单 ⌘⇧E → ContentView 弹 NSSharingServicePicker)
// V6.19.5 (P0 #16): 加 .newFolderRequested + .speakRequested (新文件夹菜单 + Speech 朗读)
extension Notification.Name {
    static let showBatchRenameSheet = Notification.Name("com.iridescent.ImageGallery.showBatchRenameSheet")
    static let shareRequested = Notification.Name("com.iridescent.ImageGallery.shareRequested")
    static let newFolderRequested = Notification.Name("com.iridescent.ImageGallery.newFolderRequested")
    static let speakRequested = Notification.Name("com.iridescent.ImageGallery.speakRequested")
    // V6.74.0: View 菜单 ⌘Y / ⌘[ / ⌘] 走 NotificationCenter (跟 .newFolderRequested 同 pattern)
    //   原 ToolbarController.shared.onQuickLook?() 等 closure 永远 nil (configureToolbar 早返没赋值)
    //   menu button 发通知, ContentView .onReceive 转给 model.grid.showQuickLook() / goPrev() / goNext()
    static let quickLookRequested = Notification.Name("com.iridescent.ImageGallery.quickLookRequested")
    static let navigatePrevRequested = Notification.Name("com.iridescent.ImageGallery.navigatePrevRequested")
    static let navigateNextRequested = Notification.Name("com.iridescent.ImageGallery.navigateNextRequested")
    // V6.94.1: Markup (PencilKit 标注) P0 #3 — Edit menu ⌘M 触发
    //   ContentView .onReceive 监听 → showingMarkup = true → 弹 MarkupSheet
    static let markupRequested = Notification.Name("com.iridescent.ImageGallery.markupRequested")
    // V6.95.50: box select 快捷键 (Edit menu ⌘A / ⌘D)
    //   ContentView .onReceive 监听 → 全选 / 取消全选
    static let selectAllRequested = Notification.Name("com.iridescent.ImageGallery.selectAllRequested")
    static let deselectAllRequested = Notification.Name("com.iridescent.ImageGallery.deselectAllRequested")
    // V6.96.11: sort direction toggle 快捷键 (View menu ⇧⌘S)
    //   ContentView .onReceive 监听 → model.toggleSortDirection() (asc ↔ desc)
    //   跟 .shareRequested / .markupRequested 同 pattern (menu button → notification → ContentView)
    static let sortToggleRequested = Notification.Name("com.iridescent.ImageGallery.sortToggleRequested")
}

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
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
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
    //   0 业务代码改动, 0 视觉/行为变化
    var body: some Scene {
        // V3.5.D：WindowGroup 加 id 让 macOS 能稳定追踪窗口(用于 frame autosave)
        // 同时加 defaultSize 给首次启动一个合理尺寸
        WindowGroup(Term.library, id: "main") {
            ContentView(settings: sharedSettings)
                // V5.60-7: cheat sheet 挂在 WindowGroup root view——Scene 级不支持 .sheet
                // V6.95.53 (V-7 P4 高级 2): URL scheme handler
                //   注册 imagegallery:// URL scheme (pbxproj INFOPLIST_KEY_CFBundleURLTypes)
                //   外部 app (Finder Quick Action / Browser / Script) 可调 imagegallery://open?photoId=UUID
                //   行为: 解析 URL → 存 UserDefaults → ContentView onAppear 消费
                //   简化 V1: 只存储 pending photo ID, ContentView onAppear 时消费
                .onOpenURL { url in
                    AppDelegate.handleOpenURL(url)
                }
                .sheet(isPresented: $showShortcutsSheet) {
                    KeyboardShortcutsSheet()
                }
                // V6.12.16: App 语言——SettingsView picker 改 sharedSettings.appLanguage, 这里 .environment 注入 locale
                //   所有 SwiftUI Text / Formatter / String(localized:) 自动跟随
                //   V6.12.17 Copy 迁 NSLocalizedString 后, 整个 UI 文案会按选的语言显示
                .environment(\.locale, Locale(identifier: sharedSettings.appLanguage.localeId))
                // V6.95.2 (audit C24): 启动时 resolve 一次 bookmark, 缓存 path 给 SettingsView 显示
                //   .task 在 view 第一次出现时跑一次; @MainActor 默认
                .task {
                    sharedSettings.resolveImportLocationBookmarkIfNeeded()
                }
        }
        // V4.1.0 m: 默认 1280×800；contentMinSize 由 layout 决定
        //   侧栏 160pt + 工具栏 200pt + grid 400pt + 详情 320pt = 1080pt 横向最小
        //   纵向 toolbar 30 + 状态栏 24 + grid 200 = 254pt 最小
        //   13" MacBook (1280×800) 能完整用；更小屏幕 contentMinSize 会兜底
        .defaultSize(width: 1280, height: 800)
        .windowResizability(.contentMinSize)
        // V6.62: SwiftUI toolbar — NavigationSplitView 管理自己的工具栏
        // V4.8.0: 删 .windowToolbarStyle——NSToolbar 在 ContentView.configureNSToolbar
        //   直接设置 window.toolbarStyle = .unified（避免双重设置冲突）
        // V6.96.35 (阶段 3 P0-1, WindowGroup 化统一): 恢复 .windowToolbarStyle(.unified)
        //   V4.8.0 双重设置冲突的根因 (AppKit NSToolbar 直接设) 已随 V6.74.2 删 NSToolbar 消失
        //   改: 显式 .windowToolbarStyle(.unified) — macOS 13+ 标准 toolbar style
        //     - .unified: toolbar 跟 title bar 合并 1 行, 节省 28pt 纵向空间
        //     - macOS Photos 真版: 也是 .unified (toolbar 跟 title 同一行)
        //   0 风险: NSToolbar 已删, 0 双重设置冲突
        .windowToolbarStyle(.unified)
        .modelContainer(modelContainer)  // V3.6.7：显式 VersionedSchema 容器
        // V4.13.0: macOS 标准 ⌘, 行为——独立 Preferences 窗口（不是 sheet）
        //   之前 V3.5.D 用 NotificationCenter + sheet 弹在主窗口内——与 Photos/Finder
        //   标准 ⌘, 行为不符（标准是独立 Preferences window，无交通灯，title = app name）
        //   Settings scene (macOS 13+) 自动绑定 ⌘, + SettingsLink (macOS 14+)
        //   V5.59-3: 传 sharedSettings (与 ContentView/menu 同实例)——不再 scene-level 新建
        Settings {
            SettingsView(settings: sharedSettings)
        }
        // V6.96.35.2 (阶段 3 P0-3, Settings scene 化): 加 .defaultSize + .windowResizability
        //   之前: Settings scene 0 modifier, 第一次打开是 macOS default size (~ 480×300), 可 resize
        //   改: .defaultSize(width: 720, height: 480) + .windowResizability(.contentSize)
        //     - 720×480: macOS 13+ 标准 Settings 窗口 size (跟 System Settings 视觉接近)
        //     - .contentSize: window 固定 size, 跟 SettingsView SwiftUI layout 计算匹配
        //     - 不可 resize: 跟 macOS Sonoma+ System Settings / Photos / Music / Mail 真版一致
        //   0 业务代码改动 (SettingsView 0 改, scene 0 改)
        //   0 风险: Settings scene 独立 window, 不影响主窗口
        .defaultSize(width: 720, height: 480)
        .windowResizability(.contentSize)
        .commands {
            // V4.36.x: File 菜单——Open Recent（macOS 标准子菜单）
            //   显示最近 20 个导入的照片 URL
            //   点击 → NSWorkspace.activateFileViewerSelecting 在 Finder 中揭示
            // V6.62 (P4.13): 删空 CommandGroup(replacing: .newItem) { } (-3 LOC dead code) — 默认 New 已替换
            CommandGroup(after: .newItem) {
                // 标准的 "File > Open Recent" 位置
                Menu(Copy.openRecent) {
                    RecentPhotosMenu()
                }
                // V6.19.5 (P0 #16): 新文件夹 (菜单 + ⌘⇧N, Photos 范式)
                //   跟现有 ⌘N hidden button (ContentKeyboardShortcuts) 同路径 — 弹新建文件夹 alert
                //   V6.20.0 (code audit fix #1): 之前误调 model.createFolderFromAlert() (它 trim 空 name 早返) → silent failure
                //   现在走 NotificationCenter → ContentView+Lifecycle 设 model.showingNewFolderAlert = true (同 ⌘N)
                //   双 trigger 不冲突: ⌘N = hidden button (走 onNewFolder closure), ⌘⇧N = menu button (走 NotificationCenter)
                Button(Copy.newFolder) {
                    NotificationCenter.default.post(name: .newFolderRequested, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                // P4.2: 批量重命名 — ⌘⇧R
                //   走 NotificationCenter 通知 ContentView 弹 sheet (跟 V3.5.D .openSettingsRequested 同模式)
                //   ContentView+Lifecycle.batchRenameSheet 内 onReceive 监听
                Divider()
                Button(Copy.batchRenameTitle + "…") {
                    NotificationCenter.default.post(name: .showBatchRenameSheet, object: nil)
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                // V6.19.0 (P0 #1): 多图分享 — ⌘⇧E (跟 P4.2 批量重命名同 pattern)
                //   走 NotificationCenter → ContentView 弹 NSSharingServicePicker (AirDrop/Messages/Mail)
                //   单图分享走 cell context menu ShareLink (Photos.app 范式)
                Button(Copy.menuShare) {
                    NotificationCenter.default.post(name: .shareRequested, object: nil)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                // V6.39.1: File 菜单加 "清空回收站" — 跟 Settings page 同 path (NotificationCenter)
                //   destructive 操作不绑快捷键 (避免误触), 二次确认在 ContentView 走 confirmationDialog
                Divider()
                Button(Copy.menuEmptyTrash) {
                    NotificationCenter.default.post(name: .emptyTrashRequested, object: nil)
                }
                .help(Copy.menuEmptyTrashTooltip)
            }
            // V6.19.5 (P0 #16): Speech 朗读 — macOS 没有 .speech placement, 放 Edit 菜单用 .pasteboard 占位
            //   选 N 张 → 朗读 "已选 N 张照片, 第一张 <filename>" (zh-CN)
            //   AVSpeechSynthesizer 在 model.speakSelection() 实现
            CommandGroup(after: .pasteboard) {
                Divider()
                // 2026-06-29 (V6.95.50 box select 打磨): 全选 / 取消全选
                //   Photos / Finder 范式: ⌘A = 全选当前可见, ⌘D = 取消全选 (注: macOS 标准用 ⌘D 而非 ⌘⌫A)
                //   走 NotificationCenter 模式 (跟 .speakRequested 同), ContentView+Lifecycle 接
                //   V6.95.42 之前: 只有手动拖选, 没快捷键, 用户反馈"没拖选功能"
                //   修法: 补 ⌘A 全选 + ⌘D 取消选择, 让 box select (marquee) 跟快捷键双入口
                Button(Copy.menuSelectAll) {
                    NotificationCenter.default.post(name: .selectAllRequested, object: nil)
                }
                .keyboardShortcut("a", modifiers: [.command])
                Button(Copy.menuDeselectAll) {
                    NotificationCenter.default.post(name: .deselectAllRequested, object: nil)
                }
                .keyboardShortcut("d", modifiers: [.command])
                Divider()
                Button(Copy.menuStartSpeaking) {
                    NotificationCenter.default.post(name: .speakRequested, object: nil)
                }
                // V6.94.1: Markup (PencilKit 标注) — P0 #3
                //   Photos 真版 ⌘M 走 Edit menu, ContentView .onReceive 监听
                Button(Copy.markupMenu) {
                    NotificationCenter.default.post(name: .markupRequested, object: nil)
                }
                .keyboardShortcut("m", modifiers: [.command])
            }
            // V6.19.5 (P0 #16): Services 默认 submenu — macOS 自动接管 (系统 services, .systemServices placement)
            //   EmptyView — 留给系统 services 自动填充 (NSServices 注册的 providers)
            CommandGroup(replacing: .systemServices) {
                EmptyView()
            }
            // macOS 原生 View 菜单（在 View 菜单里加 Toggle 项）
            // V5.59-3: 3 Toggle + 3 Button 改用 $sharedSettings.X 替代已删的 3 userDefaults bindings
            CommandGroup(after: .sidebar) {
                Toggle(Copy.showSidebar, isOn: $sharedSettings.showSidebar)
                    // V6.58 (audit P1.7): ⌃⌘S → ⌘\ 避开 ⌘⇧S (sort) 撞 's' 字面冲突
                    .keyboardShortcut("\\", modifiers: [.command])
                // V6.95.1 (Part 6): 删 Toggle(Copy.showDetailPanel) + Toggle(Copy.showInfoPanel)
                //   主窗口详情列整体移除, ⌘I/⌘⌃D toggle 失去目标
                //   单图详情列由 ImmersivePhotoView 内置 (i 键 toggle 320pt 右列)
                // V4.37.1: ⌘Y 快速查看——macOS Finder/Photos 标准 Quick Look 入口
                //   与 toolbar .quickLook 按钮 + 空格键共用 ContentView.showQuickLook()
                //   disable 状态由 NSToolbar.validateToolbarItem 单选时启用控制
                QuickLookMenuItem()
                // V4.37.2: ⌘[ / ⌘] 上一张/下一张（macOS Quick Look / Finder Back/Forward 风格）
                //   复用 ContentView.goPrev/goNext（与 ←→ 方向键同路径，canPrev/canNext 边界检查共用）
                NavigateMenuItems()
                Divider()
                // V4.37.0: 视图切换（缩略图/列表/时间线）——macOS Photos / Finder View > View As 风格
                //   用 ⌥1/⌥2/⌥3 避开 ContentKeyboardShortcuts 占用的 ⌘1-6（侧边栏 section 切换）
                //   Photos.app 用 ⌘1-5 是因为它没有多 section 侧边栏
                Button {
                    sharedSettings.viewModeRaw = ViewMode.grid.rawValue
                } label: {
                    Text(Copy.viewModeGridFull)
                }
                .keyboardShortcut("1", modifiers: .option)
                Button {
                    sharedSettings.viewModeRaw = ViewMode.list.rawValue
                } label: {
                    Text(Copy.viewModeListFull)
                }
                .keyboardShortcut("2", modifiers: .option)
                Button {
                    sharedSettings.viewModeRaw = ViewMode.timeline.rawValue
                } label: {
                    Text(Copy.viewModeTimelineFull)
                }
                .keyboardShortcut("3", modifiers: .option)
                // V6.96.11 (P1-3 polish): View 菜单加 "切换排序方向" 项 — ⇧⌘S 快捷键
                //   Photos / Finder 真版: View 菜单有 sort by section (含 direction toggle 项)
                //   我们之前 V3.5.D 引入 sort 概念但菜单缺 sort 项 — 只 toolbar popover 可改
                //   修: 加菜单项走 .sortToggleRequested notification, ContentView 监听
                //   shortcut: ⇧⌘S (V6.58 audit P1.7 注释已预留 — 'S' 留作 sort, ⌃⌘S → ⌘\ 让位)
                //   label: "切换排序方向" — 中文明确语义 (跟 toolbar .popover "排序" 项区分)
                Divider()
                Button {
                    NotificationCenter.default.post(name: .sortToggleRequested, object: nil)
                } label: {
                    Text("切换排序方向")
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])
            }
            // V6.22.6 (Bug 4): 删 SettingsLink CommandGroup
            //   macOS 14+ Settings scene (L221) 自动在 app menu 加 "设置…" + 绑 ⌘, — 不需要显式 SettingsLink
            //   之前同时存在 → 2 个 "设置…" 菜单项 (AppleScript 验证)
            //   撤回 V4.13.0 误加的 SettingsLink block
            // V4.7.0 NEW: Undo/Redo Edit menu 集成
            //   CommandGroup(replacing: .undoRedo) 替换系统默认 Undo/Redo（macOS 标准位置）
            //   之前 ⌘Z/⌘⇧Z 由 ContentKeyboardShortcuts.swift 里的 hidden Button 处理
            //   现在用 .keyboardShortcut 绑到菜单项——系统接管，原 hidden Button 移除
            CommandGroup(replacing: .undoRedo) {
                UndoRedoMenuButtons()
            }
            // V5.60-7: ⌘? 弹 cheat sheet——macOS 14+ CommandGroup(replacing: .help) 标准
            //   Help 菜单是系统默认菜单, macOS 自动接管 ⌘? shortcut
            //   加 Button("Keyboard Shortcuts…") 替代无操作
            // V6.64.2: 加 Divider + Reveal Crash Logs 项 — 让用户附 log 给 bug report
            CommandGroup(replacing: .help) {
                Button(Copy.keyboardShortcutsMenu) {
                    showShortcutsSheet = true
                }
                Divider()
                Button(Copy.helpRevealCrashLogs) {
                    CrashReporter.revealLogsInFinder()
                }
            }
}
    }
}
