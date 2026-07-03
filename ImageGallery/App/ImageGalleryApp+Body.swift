//
//  ImageGalleryApp+Body.swift
//  ImageGallery
//
//  V6.132.2: 抽 ImageGalleryApp.bodyContent (var body: some Scene) 到独立 file
//    跟 V6.119-131 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 / V6.126.3 / V6.127.3 / V6.128.3 / V6.130.2 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (App protocol requirement)
//    范式: App protocol 的 body: some Scene 跟 View protocol 的 body: some View 同范式 — 都能抽 computed var bodyContent
//
//  关联字段:
//    - @NSApplicationDelegateAdaptor (主 file) — AppDelegate 注入
//    - @State sharedSettings / showShortcutsSheet (主 file property wrapper) — body 调
//    - sharedSettings.X 多个 @Observable 属性 (主 file) — body .commands menu 改
//    - modelContainer (主 file) — WindowGroup root .modelContainer(...)
//    - init() ModelContainer 启动 (主 file) — V3.6.7 + V6.95.16.10 V2 schema
//    - AppDelegate.handleOpenURL (AppDelegate+URLScheme.swift) — V6.142 抽
//    - V6.96.35.2 Settings scene 固定 size + V6.96.35 windowToolbarStyle 范式 (V6.155 恢复 197 行)
//

import Foundation
import SwiftUI
import SwiftData
import AppKit

extension ImageGalleryApp {
    @SceneBuilder var bodyContent: some Scene {
        // V3.5.D：WindowGroup 加 id 让 macOS 能稳定追踪窗口(用于 frame autosave)
        // 同时加 defaultSize 给首次启动一个合理尺寸
        WindowGroup(Term.library, id: "main") {
            // V6.288 (P0 真根因 fix): 传 modelContainer.mainContext 给 ContentView.init
            //   之前 V5.52-3: ContentView 用 @Environment(\.modelContext), 等 .task 注入
            //   V6.287 log: .task 在 NSOpenPanel 弹后不触发, modelContext 一直 nil, import 静默挂死
            //   修法: init 阶段直接传 ModelContext, ContentViewModel.modelContext 立即有值
            ContentView(settings: sharedSettings, modelContext: modelContainer.mainContext)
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
                // V6.12.16: App 语言——SettingsView picker 改 sharedSettings.language, 这里 .environment 注入 locale
                //   所有 SwiftUI Text / Formatter / String(localized:) 自动跟随
                //   V6.12.17 Copy 迁 NSLocalizedString 后, 整个 UI 文案会按选的语言显示
                // V6.215: $sharedSettings.language 是 Binding<String>, 直接用 .language 当 BCP 47 localeId
                // V6.235 A.12 hotfix: UserSettings 真属性是 language: String (V6.131 P1-1, 跟 Language picker 配对),
                //   已经是 BCP 47 格式 (Language.rawValue = "zh-Hans" / "en" 等), 直接做 localeId 用
                //   原 appLanguage.appLanguage.localeId 是 V6.12.16 注释遗留, 实际 UserSettings 无此字段 (V6.131 后改名 language)
                .environment(\.locale, Locale(identifier: sharedSettings.language))
                // V6.95.2 (audit C24): 启动时 resolve 一次 bookmark, 缓存 path 给 SettingsView 显示
                //   .task 在 view 第一次出现时跑一次; @MainActor 默认
                .task {
                    // V6.215: resolveImportLocationBookmarkIfNeeded 是 instance func 不是 property, 不加 $
                    // V6.235 A.12 hotfix: V6.169.1 搬 stored 时 method 误删, 已在 Settings+Bookmark.swift 补回; 调用要去 $ 加 ()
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
        // V6.294 (P1 polish): .unified → .unifiedCompact — 让每个 segment 独立圆角矩形 grouped background
        //   之前 V6.96.35: .windowToolbarStyle(.unified) — macOS 13+ 标准 toolbar style
        //     - .unified: 整个 toolbar 跟 title bar 合并 1 行, 但所有 button 聚 1 个大圆角矩形
        //     - V6.292 / V6.293 试 placement 改 / 拆 2 ToolbarItem — 都没用, SwiftUI 仍聚 1 大圆角矩形
        //   修法: .unified → .unifiedCompact (macOS 14+ SwiftUI API)
        //     - 每个 segment 独立 1 圆角矩形 grouped background (跟 iOS / iPadOS Photos 范式一致)
        //     - segment 间 8pt native SwiftUI gap
        //     - zoom 段、filter 段、sort 段、view mode 段、more 段各自 1 圆角矩形
        //     - 视觉: [navigation | zoom | filter | sort | view | more] 6 独立圆角矩形, 段间 8pt gap
        //   Photos 真版 macOS Sonoma+ 实测: .unified 范式 (1 大圆角矩形) — 但我们用 .unifiedCompact 更细粒度分组
        //   0 业务代码改动 (其他 toolbar / .toolbarSoloCluster() / .toolbarSymbolButton() 0 改)
        .windowToolbarStyle(.unifiedCompact)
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
                // V6.290 (P1 polish): File > Import... — 顶部菜单栏加导入入口
                //   之前 V6.283 删 toolbar import button, V6.289 删 toolbar progressSection
                //   替代入口: ⌘O 快捷键 + drag-drop + File 菜单 Open (NSWorkspace) + 空 grid CTA
                //   现在: 加 File > Import... 菜单项 (Photos 真版范式 — File menu 都有 Import...)
                //   ⌘O 跟 PhotoGridEmptyState V6.21.4 CTA 同 shortcut — 统一快捷键
                //   通知 .importRequested → ContentView+LifecycleHooks 调 model.importVM.startImport()
                Button(Copy.importAction + "…") {
                    NotificationCenter.default.post(name: .importRequested, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command])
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
                    // V6.260.3 (P1 工具栏 窗口打磨 #13): 加 ⌘B 副快捷键 — 跟 macOS Finder 习惯一致
                    //   之前: 0 ⌘B binding, 习惯 macOS Finder 的用户没肌肉记忆
                    //   Photos.app 真版用 ⌘⌃S, 但 Finder 用 ⌘B (Hide Toolbar / Show Sidebar 之类)
                    //   ⌘B 跟 ⌘\ 同 Toggle, 双快捷键兼容两种用户习惯
                    //   SwiftUI 同一 Toggle 允许多个 .keyboardShortcut, 1 触发切同 binding
                    //   0 业务代码改动 (showSidebar binding 不变, 切换行为 100% 等价)
                    .keyboardShortcut("b", modifiers: [.command])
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
