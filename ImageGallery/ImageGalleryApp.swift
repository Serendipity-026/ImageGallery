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
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    // V3.7.1: frame 持久化 4 个 key
    // V6.95.1 (audit C22): 改走 UserDefaultsKeys 集中常量, 改 key 字符串只改一处
    private static let sizeWKey = UserDefaultsKeys.windowSizeWidth
    private static let sizeHKey = UserDefaultsKeys.windowSizeHeight
    private static let posXKey = UserDefaultsKeys.windowPosX
    private static let posYKey = UserDefaultsKeys.windowPosY
    // V6.95.0: observer token — DistributedNotificationCenter.addObserver 需配对 removeObserver
    //   retained as ivar so applicationWillTerminate 能 unregister
    private var accessibilityObserverToken: NSObjectProtocol?

    // V6.94.0: -uitest-reset-store 在 applicationWillFinishLaunching 处理 (早于 init)
    //   必须在 ImageGalleryApp.init() 之前删 SwiftData store + WAL files,
    //   否则 ModelContainer 第一次 try 命中旧文件句柄, 删文件会被拒
    func applicationWillFinishLaunching(_ notification: Notification) {
        // V6.94.0: 不调 super.perform — NSObject 没有默认 applicationWillFinishLaunching 实现
        //   (NSApplicationDelegate 是 protocol, 协议方法默认实现就是空)
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-reset-store") {
            // V6.94.0: 用 ModelConfiguration 默认 url (跟 ImageGalleryApp.init 同一路径) — 单一真相源
            let config = ModelConfiguration()
            try? FileManager.default.removeItem(at: config.url)
            // V6.94.0: 删 WAL files (.store-shm + .store-wal) — SQLite lock 残留
            try? FileManager.default.removeItem(at: config.url.appendingPathExtension("shm"))
            try? FileManager.default.removeItem(at: config.url.appendingPathExtension("wal"))
            NSLog("V6.94.0: reset SwiftData store at \(config.url) for XCUITest")
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // V6.22.10 (XCUITest): UI test launch arg 解析 — 在 setUp/tearDown 之前清 UserDefaults
        //   launch arg 在 appDidFinishLaunching 早期解析, 比 UserSettings init 早
        //   XCUITest 不能从 app 外部 reset UserDefaults, 必须 launch 时带 arg
        // V6.70: 删 -uitest-reset-onboarding 处理 — OnboardingView 取消
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-reset-all") {
            let domain = Bundle.main.bundleIdentifier ?? ""
            UserDefaults.standard.removePersistentDomain(forName: domain)
            NSLog("V6.22.10: reset UserDefaults domain=\(domain) for XCUITest")
        }

        // V6.64.2: 启动 crash reporter — 监听 uncaught exception + 5 POSIX signals
        //   早挂早保护 — applicationDidFinishLaunching 早期, 防 SwiftData init 崩没监听
        CrashReporter.install()

       NSApp.setActivationPolicy(.regular)
       NSApp.activate(ignoringOtherApps: true)

        // V6.XX: 减少动态效果——读取系统 accessibility 设置
        //   Animations 枚举检查 reduceMotionOverride 标志，开启时所有 token 返回 nil
        reduceMotionOverride = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // V6.95.0: 保存 observer token, applicationWillTerminate removeObserver 释放
        //   之前裸 addObserver 永不释放, 进程退出时由 OS 兜底, 但 hot-reload/开发
        //   反复启停会累积闭包持有 (memory: distributed-notification-leak)
        accessibilityObserverToken = DistributedNotificationCenter.default().addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            reduceMotionOverride = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        }

        // V3.7.1: 挂 NSWindowDelegate 到所有 window + 恢复 stored frame
        //   SwiftUI Scene 创建的 NSWindow 在 applicationDidFinishLaunching 之后
        //   用 DispatchQueue.main.async 延迟到下一个 runloop, 拿得到 NSApp.windows
        DispatchQueue.main.async { [weak self] in
            self?.attachToAllWindows()
        }
    }

    private func attachToAllWindows() {
        for window in NSApp.windows {
            attach(to: window)
        }
    }

    private func attach(to window: NSWindow) {
        // 防止重复挂同一个 delegate (避免循环)
        if window.delegate === self { return }
        window.delegate = self
        // 应用 stored frame (启动恢复)
        applyStoredFrameIfAny(to: window)
    }

    private func applyStoredFrameIfAny(to window: NSWindow) {
        let defaults = UserDefaults.standard
        // 4 个 key 都要有才认为 stored frame 有效 (避免用 defaultSize 数据意外恢复)
        guard let w = defaults.object(forKey: Self.sizeWKey) as? Double,
              let h = defaults.object(forKey: Self.sizeHKey) as? Double,
              let x = defaults.object(forKey: Self.posXKey) as? Double,
              let y = defaults.object(forKey: Self.posYKey) as? Double else {
            return
        }
        let frame = NSRect(x: x, y: y, width: w, height: h)

        // 验证 frame 合理:遍历所有屏幕(外接屏 + 主屏),任一屏 visible ≥ 30% 才恢复
        //   之前只验 NSScreen.main —— 外接显示器拔掉后,frame 落在已消失的屏幕上
        //   主屏可见性 0,被误判"不可见"丢弃 → 用户感觉窗口"消失"
        let visibleRatio: CGFloat = 0.3
        let isVisibleOnAnyScreen = NSScreen.screens.contains { screen in
            let intersection = frame.intersection(screen.visibleFrame)
            // 至少 30% 面积在屏幕 visible 区域 (macOS 可见 frame 排除 Dock/menu bar)
            guard intersection.width > 0, intersection.height > 0 else { return false }
            let visibleArea = intersection.width * intersection.height
            let frameArea = frame.width * frame.height
            return frameArea > 0 && visibleArea / frameArea >= visibleRatio
        }

        if isVisibleOnAnyScreen {
            window.setFrame(frame, display: true)
        } else {
            // 兜底:frame 几乎完全在所有屏幕外(常见于外接显示器切换)
            //   保留用户偏好尺寸,居中到主屏,避免窗口"消失"
            let primaryVisible = NSScreen.main?.visibleFrame ?? .zero
            let safeOrigin = NSPoint(
                x: primaryVisible.midX - frame.width / 2,
                y: primaryVisible.midY - frame.height / 2
            )
            let safeOriginClamped = NSPoint(
                x: max(primaryVisible.minX, min(safeOrigin.x, primaryVisible.maxX - frame.width)),
                y: max(primaryVisible.minY, min(safeOrigin.y, primaryVisible.maxY - frame.height))
            )
            let safeFrame = NSRect(origin: safeOriginClamped, size: frame.size)
            window.setFrame(safeFrame, display: true)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // V6.95.0: 释放 DistributedNotificationCenter observer (匹配 addObserver)
        if let token = accessibilityObserverToken {
            DistributedNotificationCenter.default().removeObserver(token)
            accessibilityObserverToken = nil
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    // MARK: - V3.7.1: NSWindowDelegate — 监听 window 变化 + 写 UserDefaults

    func windowDidResize(_ notification: Notification) {
        saveFrame(from: notification.object as? NSWindow)
    }

    func windowDidMove(_ notification: Notification) {
        saveFrame(from: notification.object as? NSWindow)
    }

    private func saveFrame(from window: NSWindow?) {
        guard let window else { return }
        let frame = window.frame
        let defaults = UserDefaults.standard
        defaults.set(frame.size.width, forKey: Self.sizeWKey)
        defaults.set(frame.size.height, forKey: Self.sizeHKey)
        defaults.set(frame.origin.x, forKey: Self.posXKey)
        defaults.set(frame.origin.y, forKey: Self.posYKey)
    }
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

    // V6.95.53 (V-7 P4 高级 2): URL scheme handler — 解析 imagegallery://open?photoId=UUID
    //   存储 pending photo ID 到 UserDefaults (跨重启)
    //   ContentView onAppear 时读 UserDefaults → 切 sidebar + 滚动 + 选中
    //   简化: 不用 NotificationCenter (避免多 scene 同步问题)
    @MainActor
    private static func handleOpenURL(_ url: URL) {
        guard url.scheme == "imagegallery" else { return }
        // 解析 host + query
        // imagegallery://open?photoId=UUID
        if url.host == "open",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let photoId = components.queryItems?.first(where: { $0.name == "photoId" })?.value {
            // V6.95.53: 持久化到 UserDefaults — ContentView onAppear 读
            UserDefaults.standard.set(photoId, forKey: "V6.95.53.pendingPhotoId")
            Logger.app.info("V6.95.53: imagegallery://open?photoId=\(photoId, privacy: .public) — pending")
        }
    }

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
                    Self.handleOpenURL(url)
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
        .modelContainer(modelContainer)  // V3.6.7：显式 VersionedSchema 容器
        // V4.13.0: macOS 标准 ⌘, 行为——独立 Preferences 窗口（不是 sheet）
        //   之前 V3.5.D 用 NotificationCenter + sheet 弹在主窗口内——与 Photos/Finder
        //   标准 ⌘, 行为不符（标准是独立 Preferences window，无交通灯，title = app name）
        //   Settings scene (macOS 13+) 自动绑定 ⌘, + SettingsLink (macOS 14+)
        //   V5.59-3: 传 sharedSettings (与 ContentView/menu 同实例)——不再 scene-level 新建
        Settings {
            SettingsView(settings: sharedSettings)
        }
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

// MARK: - 通知名（V3.5.D 新增）
//
// V4.15.0: 删 .openSettingsRequested + .focusSearchField 2 个通知名
//   .openSettingsRequested：V4.13.0 ⌘, 改 Settings scene 后已 0 调用方
//   .focusSearchField：V4.8.1 NSSearchField 接管后 0 调用方
//   （V3.5.D 旧实现：菜单 post .openSettingsRequested → ContentView 弹 sheet；
//    V3.6.23 旧实现：⌘F post .focusSearchField → ToolbarView 自绘搜索框聚焦）

// MARK: - V5.59-3: 删 Binding<Bool>(userDefaults:) extension helper
//   原 V3.5.18: 让 View 菜单 Toggle 绑定 UserDefaults key, 不在 App 里再 @AppStorage 一次
//   V5.59-3: 全部 menu items 改用 $sharedSettings.X (@Observable 自动广播)——helper 不再需要

// MARK: - V4.7.0 NEW: Undo/Redo Edit menu 按钮
//
// 接收 ContentView 通过 .focusedSceneValue 暴露的 undoManager。
// 菜单 label 动态显示最近一次 action 描述（"撤销 删除选中"、"重做 添加标签"等），
// 与 macOS Photos / Finder / TextEdit 风格一致。
//
// canUndo/canRedo 状态联动 disable——无 undo 栈时菜单项灰显。
//
// ⌘Z / ⌘⇧Z 快捷键绑在菜单项上（V4.7.0 之前是 ContentKeyboardShortcuts.swift
// 里的 hidden Button）。两边并存会双重触发——所以 hidden Button 已移除。
//
/// V4.36.x: 最近打开菜单——File > Open Recent
/// 显示 RecentPhotosStore 中的最近 20 个照片 URL
/// 点击 → 在 Finder 中揭示；空时显示"清空菜单"
/// V6.11: @ObservedObject + ObservableObject 包装 → @State + @Observable 直持
struct RecentPhotosMenu: View {
    @State private var store = RecentPhotosStore.shared

    var body: some View {
        Group {
            if store.urls.isEmpty {
                Text(Copy.noRecentFiles)
            } else {
                ForEach(Array(store.urls.enumerated()), id: \.element) { index, url in
                    Button {
                        store.revealInFinder(url)
                    } label: {
                        Text(Copy.recentFile(index: index + 1, filename: url.lastPathComponent))
                    }
                }
                Divider()
                Button(Copy.clearMenu) {
                    store.clear()
                }
            }
        }
    }
}

/// V4.37.1: 快速查看菜单项——⌘Y Quick Look
/// V6.74.0: 改走 NotificationCenter.quickLookRequested (取代 ToolbarController.shared.onQuickLook?() nil closure 死路径)
/// ContentView.showQuickLook 内部检查 singleSelectedPhoto——无选时是 no-op 不需要 disabled
struct QuickLookMenuItem: View {
    var body: some View {
        Button(Copy.quickLook) {
            NotificationCenter.default.post(name: .quickLookRequested, object: nil)
        }
        .keyboardShortcut("y", modifiers: .command)
    }
}

/// V4.37.2: 上一张/下一张菜单项——⌘[ / ⌘]
/// V6.74.0: 改走 NotificationCenter (取代 ToolbarController.shared.onPrev/onNext?() nil closure 死路径)
/// ContentView.goPrev/goNext 内部 canPrev/canNext 边界检查——无边界时是 no-op 不需要 disabled
struct NavigateMenuItems: View {
    var body: some View {
        Button(Copy.previousPhoto) {
            NotificationCenter.default.post(name: .navigatePrevRequested, object: nil)
        }
        .keyboardShortcut("[", modifiers: .command)
        Button(Copy.nextPhoto) {
            NotificationCenter.default.post(name: .navigateNextRequested, object: nil)
        }
        .keyboardShortcut("]", modifiers: .command)
    }
}

/// V6.62 (P4.14): 删 commented-out RecentPhotosStoreObservable class (-32 LOC dead code)
///   之前 V4.36.x 加, V6.11 升级 @Observable 后注释保留 — 现在直接删

struct UndoRedoMenuButtons: View {
    @FocusedValue(\.imageGalleryUndoManager) private var undoManager

    var body: some View {
        // 撤销——label 动态化（"撤销" + 最近 action 描述）
        Button(undoLabel) {
            undoManager?.undo()
        }
        .keyboardShortcut("z", modifiers: .command)
        .disabled(undoManager?.canUndo != true)

        // 重做——label 动态化（"重做" + 最近 action 描述）
        Button(redoLabel) {
            undoManager?.redo()
        }
        .keyboardShortcut("z", modifiers: [.command, .shift])
        .disabled(undoManager?.canRedo != true)
    }

    /// "撤销 <action>"——无 action 时仅 "撤销"
    private var undoLabel: String {
        guard let desc = undoManager?.undoDescription, !desc.isEmpty else { return Copy.undo }
        return Copy.undoWithAction(desc)
    }

    /// "重做 <action>"——无 action 时仅 "重做"
    private var redoLabel: String {
        guard let desc = undoManager?.redoDescription, !desc.isEmpty else { return Copy.redo }
        return Copy.redoWithAction(desc)
    }
}
