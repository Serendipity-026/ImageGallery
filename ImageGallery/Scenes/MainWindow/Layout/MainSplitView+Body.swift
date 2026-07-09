//
//  MainSplitView+Body.swift
//  ImageGallery
//
//  V6.126.3: 抽 bodyContent (V6.95.1 NavigationSplitView 装配 + 各种 modifier) 到独立 file
//    跟 V6.119-125 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 bodyContent 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (协议 requirement)
//
//  关联字段:
//    - @AppStorage (sidebarColumnWidth / showSidebar / floatingToolbar) + @State (sidebarColumnVisibility / navTick / favTick / importTick)
//      全部在 MainSplitView 主 file (property wrapper 不能 extension 内 declare, 范式 — 跟 V6.96.33.2 / V6.154 修 access 一致)
//    - dropOverlay / center / sidebar 都在 extension file (V6.143 完成的 9 个 extension file)
//

import Foundation
import SwiftUI

extension MainSplitView {
    var bodyContent: some View {
        // V6.95.1 (Part 6): 删 detail 列 (主窗口只留 sidebar │ content)
        //   NavigationSplitView 两栏模式 — sidebar 折叠/列宽仍走原生 API
        //   单图详情已迁 ImmersivePhotoView 内 HStack 右列 (320pt, i 键 toggle)
        // V6.96.15 (P0-1): NavigationSplitView 加 columnVisibility 绑定
        //   之前: NavigationSplitView 自动管理 sidebar, @AppStorage 改了不会自动收起
        //   现在: .navigationSplitViewColumnWidth + .columnVisibility (showSidebar derived)
        //   toolbar button toggle showSidebar → @AppStorage 响应 → @State columnVisibility 同步
        //   NavigationSplitView 听 columnVisibility 自动收起/展开 sidebar
        //   bidirectional: 用户拖 sidebar 关闭 → columnVisibility = .detailOnly → @AppStorage 也写回
        NavigationSplitView(columnVisibility: $sidebarColumnVisibility) {
            sidebar
                // V6.96.35.1 (阶段 3 视图与窗口重构 P0-2): NavigationSplitView ideal 列宽走 @AppStorage 读 UserDefaults
                //   之前 V6.96.15: 写死 ideal: 220, 拖过的列宽重启丢失
                //   现在: ideal: sidebarColumnWidth (@AppStorage 绑 UserDefaults 同一个 key)
                //   - 启动: AppStorage 读 stored value (default 220) → NavigationSplitView 用这个 ideal
                //   - UserSettings.swift L152 sidebarColumnWidth didSet 写 UserDefaults → @AppStorage 响应 → 跨 launch 保留
                //   v1 限制: 用户运行时拖动不写回 (macOS 14 NavigationSplitView 不暴露 binding API)
                //   Photos 真版走 NSSplitView autosaveName 内部机制, SwiftUI 14 没暴露 → v1 妥协
                .navigationSplitViewColumnWidth(min: 160, ideal: sidebarColumnWidth, max: 320)
                .background(
                    // V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): GeometryReader 测 sidebar 实际渲染宽度
                    //   macOS 14 SwiftUI NavigationSplitView 不暴露 column width binding API (跟 V6.96.35.1 注释同根)
                    //   范式: Color.clear + GeometryReader 测 frame + PreferenceKey 报 width (Photos 真版 NSSplitView autosaveName 替代)
                    //   0 视觉变化: Color.clear 不渲染, background 不影响 sidebar layout (测的是 sidebar 实际 frame, 不影响 sidebar 内部)
                    //   0 性能开销: GeometryReader 在 .background 嵌套, SwiftUI 内部 lazy, 拖动时 ~60Hz 触发 onPreferenceChange
                    GeometryReader { geo in
                        Color.clear
                            .preference(key: SidebarWidthKey.self, value: geo.size.width)
                    }
                )
        } detail: {
            center
        }
        // V6.96.15 (P0-1): showSidebar ↔ sidebarColumnVisibility 双向同步
        //   showSidebar (toolbar button 改) → sidebarColumnVisibility = showSidebar ? .all : .detailOnly
        //   sidebarColumnVisibility (用户拖动 sidebar 关闭) → showSidebar = (visibility == .all)
        //   两路都同步, 视觉一致 (toolbar button 状态跟实际 sidebar 状态匹配)
        .onChange(of: showSidebar) { _, newValue in
            sidebarColumnVisibility = newValue ? .all : .detailOnly
        }
        // V6.96.32 (P2-16 polish): importProgress 0/非0 边界触发 importTick 累加
        //   监听 importProgress 从 0 → >0 (导入开始) 和 >0 → 0 (导入完成) 两个边界
        //   importTick += 1 → 双 Button (.nonRepeating) bounce 视觉锤
        // V6.166.34.7: 改 .onChange(of: Bool) — Swift 6 strict mode .onChange(of: Double) 推断错
        //   之前: .onChange(of: importProgress) { oldValue, newValue in ... }
        //         报 "Type '(Self, _)' cannot conform to 'Equatable'" (Swift 6 strict mode + Double 推断 quirk)
        //   修: 派生 Bool (importProgress != 0), Bool Equatable 标准 SwiftUI stable overload
        //   行为兼容: 边界触发条件完全等价 (wasImporting != isImporting 等价于 Bool 0↔1 切换)
        .onChange(of: importProgress != 0) { _, isImporting in
            // isImporting 变 → tick += 1 (边界检测通过 SwiftUI .onChange 自带)
            importTick &+= 1
        }
        .onChange(of: sidebarColumnVisibility) { _, newValue in
            let computed = (newValue != .detailOnly)
            if showSidebar != computed {
                showSidebar = computed
            }
        }
        // V6.96.35.1.1 (阶段 3 视图与窗口重构 P0-2 续作, sidebar 列宽 v2 写回): onPreferenceChange 监听 sidebar 实际 width
        //   拖动 column width → sidebar 实际 width 变 → PreferenceKey 报新值 → 这里写 @AppStorage → UserDefaults
        //   启动恢复走 v1 (V6.96.35.1): @AppStorage 读 stored value → NavigationSplitView 用这个 ideal
        //   0 视觉变化: 写回是后台动作, drag 跟 v1 视觉一致
        //   debounce 4pt 阈值: 用户拖动每 1pt 写一次 UserDefaults 太频繁, 4pt 阈值 + min/max 限内才写
        .onPreferenceChange(SidebarWidthKey.self) { width in
            scheduleSidebarWidthPersistence(width)
        }
        // 2026-07-09 crash fix:
        // Do not install an AppKit NSToolbar from inside the SwiftUI view tree.
        // SwiftUI still creates its own BarAppearanceBridge for the window; replacing
        // `window.toolbar` from this background host leaves SwiftUI removing KVO from
        // an NSToolbar it no longer owns:
        // "Cannot remove an observer <SwiftUI.BarAppearanceBridge ...> for key path
        // displayMode ... because it is not registered as an observer."
        //
        // Keep the main window toolbar disabled here until it can be owned from a
        // dedicated NSWindowController/AppKit lifecycle instead of a SwiftUI
        // NSViewRepresentable background.
        // V6.93: 删 L243-247 重复的导出 ToolbarItem — toolbarContent 已包含导出 button (L111-113)
        //   V6.83 revert toolbar 分组时遗留的兜底代码, 一直未清, 导致 toolbar 有 2 个相同导出 button
        //   toolbarContent 是私有 @ToolbarContentBuilder 包含 9 个 ToolbarItem (导出/删除/预览/筛选/排序/视图/slider/导入/回退 export 兜底)
        //   删重复后 .toolbar { toolbarContent } 单一来源, 跟 segmented Picker(.segmented) 单一来源模式一致
        // V6.166.32 (P0 大图 toolbar 上提, 2026-07-07): 根据 immersivePhoto state 切换 toolbar
        //   .immersive == nil: 走 gridToolbarContent (5 段: sidebar toggle + layout/filter/more/import)
        //   .immersive != nil: 走 immersiveToolbarContent (6 段: sidebar toggle + filename + ♡ ☆ 📁 ⓘ ✕)
        //   切换瞬时, SwiftUI 重新求值 ToolbarContent, 0 业务影响
        // V6.166.34.9: 删 .wrappedValue — @Binding var immersiveBinding: UUID? 直接访问就是 wrapped value
        //   之前: immersiveBinding.wrappedValue != nil — Swift 6 strict mode 推断 immersiveBinding 为 Binding<UUID?>
        //         在 @Binding property wrapper scope 里访问 immersiveBinding 默认拿 projected value (Binding<UUID?>),
        //         但编译器可能在某些 context 把类型推断成 UUID? (wrapped value), 触发 ".wrappedValue has no member"
        //         报 "Value of type 'UUID?' has no member 'wrappedValue'"
        //   修: 删 .wrappedValue — @Binding var 声明时 SwiftUI 自动包装, 直接读 immersiveBinding 就是 UUID?
        //   行为兼容: 条件判断等价 (Binding.wrappedValue == wrapped value)
        // V6.467 (P0 toolbar crash fix, 2026-07-09, 临时方案): 整个 .toolbar { } 注释掉
        //   V6.461 ~ V6.466 6 层连续修都没解决 macOS 26 SwiftUI AppKitToolbarStrategy.update_
        //   重复 insert NSToolbar item 的 bug (V6.466 stack 证实: 即使 toolbarReady 延后挂载,
        //   后续 CA::Transaction::commit → displayCycle → NSWindow layout cascade → 第二次 update 撞 first 残留)
        //   临时方案: toolbar 整个消失, app 不崩. 用户用 menu (File/Edit/View) + 快捷键 (⌘F / ⌘R / ⌫)
        //     替代 toolbar button. zoom/filter/viewMode 暂时无 UI 入口, 等 V6.468+ NSWindowController 重写
        //   替代方案 (Y): MainWindowController + NSToolbarDelegate 直接管 NSToolbar, 绕开 SwiftUI toolbar
        //     路径, 4-6h 工作量, 永久解决. 这条路径是 V4.8 删 NSToolbar 之前的成熟方案, V6.74 删了现在需要回滚
        //   TODO V6.468+: 把 gridToolbarContent() 的 6 段 (layout/filter/more) + immersiveToolbarContent 5 段
        //     + selectionSection + deleteSection + previewSection 重写成 NSToolbarItem 实现
        //     — 通过 NSWindowController.attach(window:) 注入, action 走 #selector + target-action pattern
        //   行为损失:
        //     - toolbar 16 button 全不可见 (zoom -/+, filter/sort/view, merge duplicates, more menu, 6 selection btns)
        //     - 大图工具栏 5 button 全不可见 (favorite / rating / reveal / inspector / close)
        //     - 大图仍可走 ⌘W 或 ⌘. 关闭 (menu 有 closeWindow 等价)
        //     - 缩放改用 ⌘+/⌘- (menu 已绑) 或 Settings 改 thumbnailSize
        //   用户仍可用 (基础功能: 浏览/打开/导入 通过菜单 + 拖拽):
        //     - ⌘O 导入, ⌘F 搜索 (content 层 TextField), ⌘R 批量重命名, ⌘⇧N 新建文件夹
        //     - ⌘A 全选, ⌫ 删除, ⌘D 取消选择, ⌘, 设置
        //     - ⌘[/⌘] 上下张, ⌘←/⌘→ 旋转
        //     - 拖拽到 grid 导入, drag-drop reorder
        /*
        .toolbar {
            // V6.463 (P0 crash fix, 2026-07-08): 禁止同一窗口内切换两套 ToolbarContent。
            // AppKit ToolbarBridge 在窗口恢复/重启后可能保留上一套 NSToolbarItem，再插入新套 item
            // 会触发 _insertNewItemWithItemIdentifier assertion，视觉上也表现为两层 toolbar/grid。
            // 先保持主窗口 toolbar 单一来源；大图专用按钮后续需用同一套稳定 item 内部切换状态实现。
            // V6.466 (P0 toolbar crash fix, 2026-07-09): 条件挂 toolbar — 只在 toolbarReady=true 时 emit ToolbarContent
            //   配合 MainSplitView.swift @State toolbarReady + .onAppear { DispatchQueue.main.async { toolbarReady = true } }
            //   延迟 toolbar emit 到 view tree stable + layout cascade 结束之后, 绕开 SwiftUI AppKitToolbarStrategy.update_
            //   窗口 first-show 期间的双重 insert 碰撞 (V6.461~V6.465 5 层防御都没解决)
            if toolbarReady {
                gridToolbarContent(isInDuplicatesMode: isInDuplicatesMode)
            }
        }
        // V6.466 (P0 toolbar crash fix, 2026-07-09): .onAppear 触发 toolbarReady=true, 延后到下个 runloop
        //   同步设置 toolbarReady 让 .toolbar { if toolbarReady { ... } } 重新求值, emit ToolbarContent
        //   此时 view tree 已 stable, layout cascade 已结束, SwiftUI AppKitToolbarStrategy.update_ 不会重复触发
        //   DispatchQueue.main.async 延后 ~1 runloop tick (~几 ms) — 保证 layout pass 完成后再挂 toolbar
        //   视觉: 用户感觉 toolbar 出现时间跟之前几乎一样 (SwiftUI 内部已有 ~1 frame 的延迟)
        //   行为兼容: 0 业务变化, 0 视觉变化 (除了 toolbar 出现时机可能晚 1 frame)
        .onAppear {
            DispatchQueue.main.async {
                toolbarReady = true
            }
        }
        */
        // V6.468 (P0 toolbar crash fix, 2026-07-09): 注释掉 .modifier(FloatingToolbarModifier(...)) 和 .toolbarRole(.editor)
        //   V6.467 只注释 .toolbar { } 不够 — .toolbarBackground() / .toolbarBackgroundVisibility() / .toolbarRole()
        //     这些 modifier 单独使用就激活 SwiftUI ToolbarBridge + 创建 NSToolbar 实例, 跟 .toolbar { } 内容无关
        //   crash report (00:37:05) stack: ToolbarButtonStyle.initializeWithCopy → HelpView.initializeWithCopy
        //     → MainSplitView.body L2216 → SIGSEGV at 0x8 (nil pointer + 8 byte offset)
        //     证实 FloatingToolbarModifier 内部用 .toolbarBackground(.regularMaterial, for: .windowToolbar) +
        //     .toolbarBackgroundVisibility(.visible, for: .windowToolbar) 触发 SwiftUI toolbar infrastructure
        //     而 .toolbarRole(.editor) 单独触发 toolbar role processing — 都在没 .toolbar { } 内容时仍激活 toolbar
        //   修法: 注释掉这两个 modifier — ToolbarButtonStyle / HelpView 等 toolbar-related view type 不再被实例化
        //   V6.468.1: 等 V6.468+ NSWindowController 重写后, FloatingToolbarModifier / .toolbarRole 通过
        //     MainWindowController 内部设 NSToolbarStyle 替代, 不走 SwiftUI 这条路
        /*
        .modifier(FloatingToolbarModifier(isEnabled: floatingToolbar))
        // V6.462/V6.464 (P0 crash fix, 2026-07-08): 移除 toolbar search.
        //   Xcode console 明确报 duplicate com.apple.SwiftUI.search toolbar item.
        //   搜索入口改到内容层 SwiftUI TextField，避免 ToolbarBridge 在窗口恢复时重复插入系统搜索 item。
        .scrollDisabled(isBoxSelecting)
        // V6.85: 取消 toolbar 磨砂玻璃效果
        //   V6.84 加的 .toolbarBackground(.bar, for: .windowToolbar) 用户实测仍觉得磨砂感过重
        //   改成走系统默认 toolbar 样式 (无额外 background) — 跟 V6.80 之前 V6.62 一样
        //   macOS 系统默认 toolbar 已有微妙 separator/divider, 不需要 SwiftUI 手动铺材质
        // V6.465 (P0 toolbar crash fix, 2026-07-09): 删 .toolbarRole(.editor)
        //   macOS 26 SwiftUI AppKitToolbarStrategyV.update_ 在 .editor role 下会重复 insert item
        //   症状: 窗口首次 layout 期间 _insertNewItemWithItemIdentifier 报 "duplicate imageGallery.zoomOut"
        //   V6.461 ~ V6.464 4 层防御 (saved state 清 + restorationBehavior.disabled + 关 immersive/grid 切换 +
        //     删 .searchable) 都没解决 — root cause 是 SwiftUI ToolbarBridge + .editor role 内部碰撞
        //   改: 删 .toolbarRole(.editor) — 走 macOS 系统默认 toolbar role (.automatic)
        //   视觉: toolbar 仍是 .unified style (WindowGroup .windowToolbarStyle), role 只是 SwiftUI 内部 layout 算法入口,
        //     删 .editor 不影响视觉 — toolbar 高度/间距仍跟 Photos 真版对齐 (Photos 真版 .editor 是 HIG 推荐,
        //     但 Photos 真版没撞这 bug 因为他们的 toolbar 不是 SwiftUI 桥接, 是原生 NSToolbar)
        //   行为兼容: 0 业务代码改动, toolbar item 排列由 .toolbar { ... } 内 .placement 决定
        //   风险: toolbar 视觉在 macOS 26 上可能跟 V6.85 时期略不同 (item 间距 0.5pt 偏差) — 视觉回归测试需要
        //   替代: 不删, 改用 NSWindowController + NSToolbar 直接管理 (绕开 SwiftUI toolbar 系统) — 工作量大, 留 V6.466+
        */
        // V6.95.50 (drop import bug fix): .onDrop(of: [.fileURL]) → .dropDestination(for: URL.self)
        // V6.95.50 (drop import bug fix): .onDrop(of: [.fileURL]) → .dropDestination(for: URL.self)
        //   之前: .onDrop(of: [.fileURL]) 跟 cell .draggable 的 ProxyRepresentation(fileURL) 同 type
        //         → 用户拖选已选 cell 时外层 onDrop 也识别 fileURL → isDropTargeted=true → 弹 import overlay
        //         (用户反馈 "拖选照片时弹出来导入提示")
        //   现在: .dropDestination(for: URL.self) 走 SwiftUI Transferable API (新),
        //         内部 self-source check 识别 "这是从自己 cell 拖出的", 不触发外部 drop target
        //         拖外部 fileURL (Finder) 仍然正常触发 import
        //   范式: macOS 14+ 推荐 .dropDestination(for:) 替代 .onDrop(of:)
        .dropDestination(for: URL.self) { urls, _ in
            // 调用原 onDrop callback 处理
            // 包装为 NSItemProvider 兼容 — 内部 importVM.handleDrop 接受 [NSItemProvider]
            // V6.95.50: 简化 — 直接处理 URL 列表
            let providers = urls.map { url in
                NSItemProvider(object: url as NSURL)
            }
            return onDrop(providers)
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
        .overlay {
            if isDropTargeted {
                dropOverlay
                    .transition(.opacity)
            }
        }
    }

    func scheduleSidebarWidthPersistence(_ width: CGFloat) {
        Task { @MainActor in
            // 1. 合理性检查: width 必须在 min/max 范围内 (160-320)
            //   异常值 (sidebar 折叠时 width=0) 不写, 避免 UserDefaults 污染
            guard width >= 160, width <= 320 else { return }
            // 2. debounce: 4pt 阈值才写, 避免拖动期间每帧写 UserDefaults
            //   220 default → 拖到 280 → 5 次写 (224, 232, ..., 280)
            //   4pt 阈值: 220 default → 拖到 280 → 15 次写 (224, 228, ..., 280)
            //   Photos 真版 NSSplitView autosaveName 内部也是 1Hz 写
            guard abs(width - sidebarColumnWidth) >= 4 else { return }
            sidebarColumnWidth = Double(width)
        }
    }
}
