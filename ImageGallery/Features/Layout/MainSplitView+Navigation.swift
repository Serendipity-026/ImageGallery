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
//  V6.96.33 (P5+1 hotfix #24): 删 V6.96.15 自加 sidebar toggle button
//   bug: NavigationSplitView .navigation placement 在 macOS 12+ SwiftUI 自动注入 1 个 sidebar.leading 系统级 toggle
//        (跟 NSToolbar 联动, 跟 View > Toggle Sidebar 菜单项同步)
//        V6.96.15 又自加 1 个 sidebar.leading button 直接 toggle @AppStorage("showSidebar")
//        2 个 button 视觉完全一样 (都是 sidebar.leading icon), 用户实测「2 个 sidebar 按钮」撞车
//   修: 删自加那个, 保留 system 自动注入那个
//     - 单一来源: NavigationSplitView columnVisibility -> @AppStorage 双向同步 (MainSplitView L256-264 已做)
//     - 状态路径减半: 删 1 条 binding 通路, bug surface 减半
//     - Photos 真版范式: Photos.app / Finder / Mail toolbar sidebar toggle 都是 NavigationSplitView system 注入, 0 自加
//   保留 Copy.a11yToolbarSidebar / a11yToolbarHideSidebar / a11yToolbarShowSidebar 3 个 i18n key 不删
//     (V6.95.53 "30 个 a11y 字面量统一走 i18n" 收口产物, 未来 system toggle a11y 自定义可复用)
//   navigationSection 内部从 3 ToolbarItem 降到 2 ToolbarItem (back+forward HStack / nav->selection Divider)
//   0 行为变化 (system toggle 走 columnVisibility, 跟原 @AppStorage 双向同步路径一致)
//   0 业务代码改动 (MainSplitView 的 .onChange(of: sidebarColumnVisibility) 同步逻辑 0 改)
//
//  V6.96.34 (P0 toolbar style system): 删 2 冗余 .font (back / forward button)
//   之前: 2 个 button 写 .font(.system(size: LayoutMetrics.toolbarIcon)) 是 dead code (ToolbarButtonStyle 覆盖)
//   改: 删冗余, 走 ToolbarButtonStyle 内部 .font(.system(size: ToolbarIconStyle.size, weight: .regular))
//   0 业务逻辑改动
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    // V6.154: private → internal — Navigation extension 跨 file 调 (V6.143 抽 file 漏)
    func navigationSection() -> some ToolbarContent {
        // V6.96.33 (P5+1 hotfix #24): 删 V6.96.15 自加 sidebar toggle ToolbarItem
        //   sidebar toggle 由 NavigationSplitView .navigation placement 系统自动注入 1 个 (跟 NSToolbar + View 菜单 Toggle Sidebar 同步)
        //   之前 V6.96.15 (P0-1) 自加的 1 个重复 button 已删 — 修「2 个 sidebar 按钮」撞车
        //   toolbar 视觉:  [system sidebar toggle] [back] [forward] | [selection] | ... — 1 个 sidebar 按钮唯一
        //   状态: columnVisibility -> @AppStorage("showSidebar") 双向同步, MainSplitView.swift L256-264 已做, 0 改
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
            // V6.96.33 (P5+1 hotfix #24 follow-up): navigation 段顺序 = [system sidebar toggle] [back+forward]
            //   sidebar toggle 删了 (NavigationSplitView system 注入那个仍存在, 不在 navigationSection 里)
            //   back+forward 留单 ToolbarItem, .bounce(value: navTick) 跟原 .bounce(value: showSidebar) 路径无冲突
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
                    // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                    Label(Copy.toolbarBackLabel, systemImage: IconNames.chevronBackward)
                        .symbolEffect(.bounce.down, value: navTick)
                }
                .toolbarSymbolButton()
                .disabled(!canGoBack)
                .help(Copy.toolbarBackHelp)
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
                    // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                    Label(Copy.toolbarForwardLabel, systemImage: IconNames.chevronForward)
                        .symbolEffect(.bounce.down, value: navTick)
                }
                .toolbarSymbolButton()
                .disabled(!canGoForward)
                .help(Copy.toolbarForwardHelp)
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
