//
//  MainSplitView+Navigation.swift
//  ImageGallery
//
//  V6.96.x.1 (UI refactor 12/?): 抽 navigation section 到独立 file
//   原位置 MainSplitView.swift L182-281 (3 ToolbarItem: sidebar toggle / back+forward HStack / nav→selection Divider)
//   1 @ToolbarContentBuilder func: navigationSection
//   跟 V6.143 抽 6 toolbar section 到 4 file / V6.142 AppDelegate 拆 3 file 范式一致
//   toolbarContent() 顶层 items 从 12 降到 10 (navigationSection + 6 section + 3 divider + 1 Group, 都在 buildBlock C0...C9 限制内)
//   navigationSection 内部 3 ToolbarItem (sidebar toggle / back+forward HStack / nav→selection Divider)
//   0 业务代码改动, 0 视觉/行为变化
//   0 业务代码改动, 0 视觉/行为变化
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    // V6.154: private → internal — Navigation extension 跨 file 调 (V6.143 抽 file 漏)
    func navigationSection() -> some ToolbarContent {
        // V6.96.15 (P0-1): sidebar toggle button — Photos 真版 toolbar 最左
        //   Photos 真版: toolbar 第 1 个 button 是 sidebar.leading 图标,点 toggle 侧栏显隐
        //   我们之前: 只有 ⌘\ 快捷键 + View 菜单 Toggle,toolbar 上看不到 sidebar button
        //   修: 加 placement: .navigation 的 sidebar toggle button — 视觉一眼能找到
        //   SwiftUI 限制: macOS toolbar .navigation 位置在 .automatic 之前,系统自动跟 NSToolbar 联动
        //   系统级 toggle (跟 NavigationSplitView 自己管理的列宽一致) — 不用我们管 binding
        //   icon: sidebar.leading (跟 macOS 真版 Sonoma+ 完全一致)
        //   shortcut hint: "显示/隐藏边栏 (⌘\\)" 跟 menu 同步
        // V6.96.15 (P0-1): 用 SwiftUI @AppStorage 直接读 UserDefaults 跟 View 菜单 Toggle 同步
        //   MainSplitView 没接 settings binding,直接 @AppStorage("showSidebar") 是最简单方案
        //   ContentView 把 SharedSettings 注入 environment,这里读 UserDefaults 跟 menu 同步
        //   未来如果引入全局 @Environment UserSettings,可改成更优雅的注入方式
        ToolbarItem(placement: .navigation) {
            Button {
                showSidebar.toggle()
            } label: {
                // V6.96.27 (P2-11 polish): sidebar toggle button 加 .symbolEffect(.bounce) 反馈
                //   之前 V6.96.15 (P0-1): sidebar toggle button 点击 toggle showSidebar, 0 视觉锤
                //     NavigationSplitView 自身有 slide 动画 (0.3s), 但 toolbar button 0 反馈
                //   Photos 真版 (macOS Sonoma+) sidebar toggle: 按钮 icon 不 bounce
                //     但 Photos 真版侧栏 slide 时 toolbar 区域有微妙 column 变化提示
                //   改: 加 .symbolEffect(.bounce.down, value: showSidebar)
                //     showSidebar 变化触发 bounce — 视觉锤强化"侧栏已切换"
                //     跟 V6.96.23 filter / V6.96.24 sort / V6.96.25 view mode 同模式 (P2 polish 4 段统一)
                //   性能: 0 开销 (showSidebar binding 变化时触发, 单次 bounce)
                Label("边栏", systemImage: "sidebar.leading")
                    .font(.system(size: LayoutMetrics.toolbarIcon))
                    .symbolEffect(.bounce.down, value: showSidebar)
            }
            .toolbarSymbolButton()
            .help(showSidebar ? "隐藏边栏 (⌘\\)" : "显示边栏 (⌘\\)")
            .accessibilityLabel(Copy.a11yToolbarSidebar)
            // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
            .accessibilityHint(showSidebar ? Copy.a11yToolbarHideSidebar : Copy.a11yToolbarShowSidebar)
            .focusable()
            .focusEffectDisabled(false)
        }
        // V6.96.17 (P0-2): back/forward buttons — Photos 真版 toolbar 左起第 1-2 个
        //   Photos 真版: sidebar toggle 右是 ⫷/⫸ 双按钮, 走 sidebar section 浏览历史
        //   之前: 完全没实现, 用户切 sidebar section 后无法回退
        //   修: 加 back/forward 2 button, 走 ContentViewModel.backStack/forwardStack
        //   backStack 空时 back disabled, forwardStack 空时 forward disabled
        //   icon: chevron.backward / chevron.forward (跟 Photos 真版 macOS 14+ 一致)
        //   快捷键: ⌘[ / ⌘] 跟 Safari/Finder 标准 back/forward 一致
        //   behavior: 通过闭包注入到 MainSplitView, MainSplitView 调 toolbarActions.onBack/onForward
        ToolbarItem(placement: .navigation) {
            // V6.96.17.1 (P2-12 follow-up): back/forward 合并单 ToolbarItem 内部 HStack 4pt gap
            //   之前 V6.96.17: 2 个独立 ToolbarItem(placement: .navigation), SwiftUI native 8pt gap
            //     视觉: [sidebar] [back]    [forward]  8pt+8pt=16pt 段内松, 跟 selection 段 4pt cluster 反向
            //   Photos 真版: navigation 段 (sidebar + back + forward) 视觉是 1 cluster, 内部 4-6pt
            //   修: 1 ToolbarItem 内 HStack(spacing: 4) — 跟 selection 段 (V6.96.11.1) 同 cluster 范式
            //   sidebar toggle 留独立 ToolbarItem — 它有 .bounce(value: showSidebar) 单独 trigger,
            //     跟 back/forward 的 .bounce(value: navTick) 不同, 合并会冲突
            HStack(spacing: 4) {
                Button {
                    toolbarActions.onBack()
                    // V6.96.28: back 触发 navTick +1 — 视觉锤 feedback
                    navTick &+= 1
                } label: {
                    // V6.96.28 (P2-12 polish): back button 加 .symbolEffect(.bounce.right) 反馈
                    //   chevron.backward (后退) 视觉方向 ←, bounce 跟方向同向 .bounce.right
                    //   value: navTick — navigate 动作触发 bounce
                    //   跟 V6.96.23/24/25/26/27 同模式 (P2 polish 5 段统一)
                    Label("后退", systemImage: "chevron.backward")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                        .symbolEffect(.bounce.down, value: navTick)
                }
                .toolbarSymbolButton()
                .disabled(!canGoBack)
                .help("后退 (⌘[)")
                .accessibilityLabel(Copy.a11yToolbarBack)
                // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
                .accessibilityHint(Copy.a11yToolbarBackHint)
                .focusable()
                .focusEffectDisabled(false)

                Button {
                    toolbarActions.onForward()
                    // V6.96.28: forward 触发 navTick +1 — 视觉锤 feedback
                    navTick &+= 1
                } label: {
                    // V6.96.28: forward button 加 .symbolEffect(.bounce.left) 反馈
                    //   chevron.forward (前进) 视觉方向 →, bounce 跟方向反向 .bounce.left
                    //   (前进 bounce 往左, 因为按钮 bounce 方向=弹回原位)
                    //   value: navTick — 跟 back 共享 trigger
                    Label("前进", systemImage: "chevron.forward")
                        .font(.system(size: LayoutMetrics.toolbarIcon))
                        .symbolEffect(.bounce.down, value: navTick)
                }
                .toolbarSymbolButton()
                .disabled(!canGoForward)
                .help("前进 (⌘])")
                .accessibilityLabel(Copy.a11yToolbarForward)
                // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
                .accessibilityHint(Copy.a11yToolbarForwardHint)
                .focusable()
                .focusEffectDisabled(false)
            }
        }
        // V6.95.53 (P4 dead code 清理): 删 V-7 P3 重复 modifier (L412-413 之前)
        //   重复 .help("前进 (⌘])") + .accessibilityLabel("前进") — 后者覆盖前者, 前面 2 行变 dead
        //   保留 L407-408 (改前) + L410-411 (V-7 新增 hint + focusable)
        // V6.96.20 (P2-4 polish): navigation (back/forward) → selection 段间 visible separator
        //   之前 V6.96.7: 只在 selection↔zoom / zoom↔filter 插了 1pt×18pt Divider
        //     navigation 段 (sidebar toggle / back / forward) 跟 selection 段视觉连续
        //     用户难分辨 "我看到的是 navigation 还是 selection"
        //   改: 在 forward button 后面, selection 段前面插 visible 1pt×18pt Divider
        //     跟 V6.96.7 既有 separator 同款 (.tertiary 0.35 opacity)
        //     视觉: [sidebar] [back] [forward] | [selection 3 btn] | [zoom] | [filter 4 btn] [more] | [import]
        //     5 段视觉边界 (前 2 段) — 跟 Photos 真版 5 段 toolbar 范式完全对齐
        //   性能: 1 frame 0 开销 (仅插入 1 个 ToolbarItem)
        ToolbarItem(placement: .automatic) {
            Divider()
                .frame(width: 1, height: 18)
                .overlay(.tertiary.opacity(0.35))
        }
    }
}
