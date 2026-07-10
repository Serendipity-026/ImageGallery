//
//  MainSplitView+Body.swift
//  ImageGallery
//
//  V6.126.3: 抽 bodyContent (V6.95.1 NavigationSplitView 装配 + 各种 modifier) 到独立 file
//    跟 V6.119-125 范式平行 — extension 跨 file 抽 computed var bodyContent 范式 (跟 V6.124 bodyContent 同 pattern)
//    0 业务改动, var body 抽走, 主 file 留 1-line wrapper { bodyContent } (协议 requirement)
//
//  关联字段:
//    - @AppStorage (sidebarColumnWidth / showSidebar) + @State (sidebarColumnVisibility / navTick / favTick / importTick)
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
        // Keep window toolbar ownership out of this SwiftUI view tree; SwiftUI's
        // AppKit toolbar bridge can duplicate restored NSToolbarItems on launch.
        // See V6.461/V6.464 crash hardening notes in ImageGalleryApp+Body.swift.
        // Accept Finder file drops while avoiding self-drag import feedback.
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
