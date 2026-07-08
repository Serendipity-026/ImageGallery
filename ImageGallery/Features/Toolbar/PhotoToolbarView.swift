//
//  PhotoToolbarView.swift
//  ImageGallery
//
//  V6.126.2: 抽 toolbarContent (V6.95.12 toolbar 装配 — 6 section + 3 visible Divider) 到独立 file
//    跟 V6.119-125 范式平行 — extension 跨 file 抽 func 范式 (跟 V6.124 bodyContent 同 pattern)
//    0 业务改动, 1 @ToolbarContentBuilder func 抽走
//    范式: header 加 extension MainSplitView { ... }, 抽段只含 func (含 @ToolbarContentBuilder + 闭合 }),
//          段末尾 } 同时关闭 func 和 extension (跟 V6.123.1 修法 2 一致)
//
//  V6.271 (UI refactor 14/?): 搬 MainSplitView+Toolbar.swift → Toolbar/PhotoToolbarView.swift (新目录)
//    + 删除 MainSplitToolbar.swift 主 file (25 行, 几乎空, V6.150 范式收口), 头注释并入本 file
//    + 拆 moreMenuSection → MoreToolbarMenu.swift (49 行, 用户要求独立 file)
//    + 11 个 toolbar file 重命名 + 搬目录 (跟用户要求 10 个 file 范式一致, 不强制 1:1)
//    范式: 现有 11 file 已 V6.143 / V6.150 拆好, 这次纯搬运 0 业务改动 (cargo cult 反模式)
//
//  V6.271 并入 V6.150 拆 4 file 范式说明 (原 MainSplitToolbar.swift 头注释):
//    V6.106 (R-2 方案 A) 起点: 从 MainSplitView.swift 抽 chrome 共享 — 4 type 1 file (251 行)
//    V6.150 拆 4 file (本 file 收口):
//      - Toolbar/PhotoToolbarView.swift (本 file, ~70 行): 头 + 关联字段 + toolbarContent() 装配
//      - Toolbar/PhotoToolbarButtonStyle.swift (147 行): EnvironmentValues ext + ToolbarButtonStyle + Button.toolbarSymbolButton ext
//      - Toolbar/ToolbarAction.swift (60 行): ToolbarAction (14 callback 集合)
//      - Toolbar/PhotoToolbarFloating.swift (45 行): FloatingToolbarModifier (ViewModifier 玻璃浮动 toolbar)
//    V6.271: MainSplitToolbar.swift 主 file 删 (25 行, 几乎空, 头并入本 file)
//
//  关联字段 (V6.271):
//    - 8 个 section func 都在 10 个 extension file (Toolbar/ 目录) 抽走了:
//      navigationSection (MainSplitView+Navigation.swift, 不搬) / selectionSection (PhotoToolbarSelection.swift)
//      / deleteSection (PhotoToolbarDelete.swift) / previewSection (PhotoToolbarPreview.swift)
//      / layoutSection (ThumbnailToolbarButton.swift) / filterSection (PhotoToolbarFilter.swift)
//      / moreMenuSection (MoreToolbarMenu.swift, V6.271 新拆) / progressSection (ImportToolbarButton.swift, V6.283 删 importSection)
//    - 0 visible Divider (V6.262.1 / V6.264 删了, 段间走 SwiftUI native 8pt segment gap)
//    - 调用方: ContentView+MainSplitPane.swift 注入 MainSplitView, 走 .toolbar { toolbarContent() }
//
import Foundation
import SwiftUI

extension MainSplitView {
    /// V6.166.32 (P0 大图 toolbar 上提, 2026-07-07): 缩略图模式 toolbar (5 段原样)
    ///   视觉: [system sidebar toggle] [layout] [filter] [more] [import progress]
    @ToolbarContentBuilder
    func gridToolbarContent(isInDuplicatesMode: Bool) -> some ToolbarContent {
        // V6.459.9: 重复图模式 toolbar 显示 Merge button — caller 传 isInDuplicatesMode 进来
        // V6.166.31 (P0 toolbar fix, 2026-07-07): 删 navigationSection() 调用 + MainSplitView+Navigation.swift
        //   原 navigationSection 包含 [back] [forward] 2 button + nav→selection Divider, 整个 func 已删
        //   toolbar 顶层从 6 section 变 5 section: [system sidebar toggle] [layout] [filter] [more] [import]
        //   视觉段间走 SwiftUI native 8pt segment gap (跟 V6.264 范式一致)
        // V6.291 (P1 polish): 删 selectionSection (export button) — 用户要求移除
        //   之前 V6.96.14: 3 button 始终可见, selectionEmpty 时 disabled 灰化 + help "请先选中照片"
        //   V6.283 已删 delete + preview, 现在删 export
        //   行为: selectionEmpty 时 toolbar 0 selection 段 (跟 layout/filter/more 段一直可见范式一致)
        //   Export 业务保留: model.grid.batchExport() 仍可调 (后续 V6.292+ 加菜单/快捷键入口)
        // V6.283: 删 delete + preview 段 (用户要求移除 2 button, 走快捷键 ⌫/Space)
        // V6.262.1 (P0 #2 zoom 段去 Divider): 删 selection↔zoom 1pt×18pt Divider
        //   之前 V6.96.7: 加 Divider 让 zoom 段独立 cluster
        //   重新对比 Photos 真版 macOS Sonoma+ (2026-07-03 截图实测):
        //     Photos toolbar 视觉: [selection (share/delete/eye)] | 紧贴 [zoom (-/+)] | Divider | [filter/view]
        //     zoom 段是 selection 段 cluster 的一部分, 中间没 visible Divider
        //     段内 1pt×14pt Divider 已经在 [-]/[+] 中间 (layoutSection 内部 HStack Divider) 视觉分组
        //   改: 删 selection↔zoom 的 1pt×18pt Divider, zoom 段紧贴 selection 段
        //     - Photos 真版 1:1 范式
        //     - 视觉密度更紧凑, 16 button 排列更自然
        //   0 业务代码改动 (zoom 行为 0 改, segment separator 视觉规范 0 改)
        // V6.96.4: zoom 段移到 filter 段前面 — 视觉顺序: 选择 (左) → 缩放 (中左) → 视图 (中) → 导入 (右)
        layoutSection()
        // V6.264 (P1 toolbar 视觉分组续): 删 zoom↔filter 1pt×18pt Divider
        //   之前 V6.96.7: zoom 跟 filter 中间加 visible Divider 视觉分组
        //   跟 V6.262.1 (P0 #2) 删 selection↔zoom Divider 守则一致 — 段间 native 8pt SwiftUI segment gap
        //   Photos 真版 (macOS Sonoma+) 实测: 段间 0 visible Divider, 全部走 native segment gap
        //   删 Divider 让 toolbarContent 顶层 element 9 + 2 (preview Divider + previewSection) = 11 → 10
        //     满足 @ToolbarContentBuilder buildBlock 0-10 限制
        filterSection()
        // V6.453 (P2 polish rollback, 2026-07-06): 删 ratingFilterSection() — 6 评分 chip 段回退
        //   V6.446 加的 toolbar 评分 chip 段被用户取消, 用户选择走 FilterPanel 内 ratingSection (1 步: 点筛选 → popover → rating)
        //   toolbar 装配回到 V6.264 守则: filter 段后直跟 more 段, 中间 0 chip 段
        //   行为保留: filterState.minRating 字段 + FilterPanel ratingSection 完全保留, 评分过滤仍可用
        //   视觉: toolbar 从 5 段变 4 段 [nav | layout | filter | more], 节省 ≈ 6 chip × 28pt = 168pt 横向空间
        //   0 业务代码改动 — chip helper file 单独删除
        // V6.96.15 (P0-3): moreMenuSection — Photos 真版 toolbar 最右 ... 菜单
        //   Photos 真版: toolbar 末尾有 ellipsis.circle Menu button,装未暴露的操作
        //   我们这里: 4 个操作 — 旋转/在 Finder 中显示/标注/添加标签
        //   视觉: Menu button 用 systemImage: IconNames.ellipsisCircle,点击展开 menu
        // V6.394 (P2 #3 修正): 注释里 "ellipsis.circle" 字面量检测
        //   icon-frequency-scan.icon_orphan 检测
        //     (注释里字面量被 scanner 检测)
        //   修正
        //   修复 0 业务变化 (注释更新)
        //   行为: 走 ToolbarActions.onRevealInFinder / onRotateLeft / onRotateRight
        //         + onMarkup 复用 (跟 V6.94.1 P0 #3 同源)
        moreMenuSection()
        // V6.464 (P0 crash hardening, 2026-07-08): toolbar search 移到内容层。
        // SwiftUI/AppKit toolbar bridge 对 search item 有系统保留标识，启动恢复时仍可能复用旧搜索项。
        // V6.459.9 (Photos 真版重复图, 2026-07-07): 重复图模式显示 Merge button
        if isInDuplicatesMode {
            ToolbarItem(id: "imageGallery.mergeDuplicates", placement: .primaryAction) {
                Button {
                    toolbarActions.onMergeDuplicates()
                } label: {
                    Label(Copy.toolbarMergeDuplicates, systemImage: IconNames.checkmarkCircle)
                }
                .accessibilityLabel(Copy.toolbarMergeDuplicates)
                .help(Copy.toolbarMergeDuplicatesHelp)
                .toolbarSymbolButton()
            }
        }
        // V6.289 (P1 polish): 删 progressSection 段 — 工具栏 100% 无 import UI
        //   之前 V6.283 删了 importSection (import button), 但 progressSection (导入进度条) 保留
        //   progressSection 在 import 时才显示 (L23 if importProgress > 0), 平时不占 toolbar 槽位
        //   用户要求: 工具栏完全无 import UI — 删 progressSection, import 进度走 toast / window title
        //   替代入口 (用户仍可导入):
        //     - ⌘O 快捷键 (AppleScript "open" cmd / File 菜单 Open)
        //     - 拖入图片到 grid (drag-drop)
        //     - File 菜单 "Import..." (NSOpenPanel)
        //     - 空 grid 状态 "导入图片" CTA 按钮
        // V6.283: 删 importSection 调用 (用户要求移除 import button, 走 ⌘O / drag-drop)
    }

    /// V6.166.32 (P0 大图 toolbar 上提, 2026-07-07): 大图模式 toolbar
    ///   视觉: [system sidebar toggle] | [♡ favorite] [☆ rating] [📁 reveal] [ⓘ inspector] [✕ close]
    ///   共 5 段: 1 个 system 自动注入 sidebar toggle + 4 个大图专用 button + 1 个 close
    ///   缩略图控制 (layout/filter/more/import) 整个隐藏 — 大图不需缩略图控制
    ///   副 toolbar (PhotoDetailToolbarView) 整 file 删 — 节省 38pt 高度
    ///   行为: caller 传 actions, button 调对应 closure, 走 notification 桥到大图页
    ///   跟 Photos 真版范式一致 (Photos 大图时 toolbar 切换成大图专用 controls)
    @ToolbarContentBuilder
    func immersiveToolbarContent(actions: ImmersiveToolbarActions) -> some ToolbarContent {
        // V6.459.6 (P0 toolbar 精简, 2026-07-07): 删 filename ToolbarItem — 用户要求大图工具栏移除文件名
        //   之前 V6.166.32: filename 从副 toolbar 上提 (placement: .navigation), 显示当前大图文件名
        //   修: 删整个 ToolbarItem, immersiveToolbarContent 从 6 段 → 5 段 (♡ ☆ 📁 ⓘ ✕)
        //   视觉: 大图工具栏更精简, 跟 Photos 真版接近 (Photos 真版大图工具栏无文件名)
        //   0 行为变化: actions.currentFilename 字段保留 (caller 端 ImmersiveToolbarActions 仍有该字段)
        //               未来若需要恢复显示, 把下面这段 ToolbarItem 解开注释即可
        // 1. 收藏 ♡
        ToolbarItem(id: "imageGallery.immersiveFavorite", placement: .primaryAction) {
            Button {
                actions.onFavorite()
            } label: {
                Label(Copy.toolbarFavoriteLabel, systemImage: IconNames.heart)
            }
            .accessibilityLabel(Copy.toolbarFavoriteLabel)
            .help(Copy.toolbarFavoriteHelp)
            .toolbarSymbolButton()
        }
        // 3. 评分 ☆ (Menu) — V6.166.33.2: Menu 不是 Button, 改用 .menuStyle(.borderlessButton)
        //   之前 .toolbarSymbolButton() 编译错: "Value of type 'some View' has no member 'toolbarSymbolButton'"
        //     .toolbarSymbolButton() 是 extension Button 定义, Menu 不继承
        //   修: 删 .toolbarSymbolButton(), 改 .menuStyle(.borderlessButton) 让 menu 在 toolbar 视觉跟其他 button 一致
        ToolbarItem(id: "imageGallery.immersiveRating", placement: .primaryAction) {
            Menu {
                ForEach(0...5, id: \.self) { rating in
                    Button {
                        actions.onRating(rating)
                    } label: {
                        if rating == 0 {
                            Text(Copy.toolbarRatingClear)
                        } else {
                            Text(String(repeating: "★", count: rating))
                        }
                    }
                }
            } label: {
                Label(Copy.toolbarRatingHelp, systemImage: IconNames.star)
                    .toolbarMenuButton()
            }
            .accessibilityLabel(Copy.toolbarRatingHelp)
            .help(Copy.toolbarRatingHelp)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .focusable()
            .focusEffectDisabled(false)
        }
        // 4. Reveal in Finder 📁
        ToolbarItem(id: "imageGallery.immersiveRevealInFinder", placement: .primaryAction) {
            Button {
                actions.onRevealInFinder()
            } label: {
                Label(Copy.revealInFinder, systemImage: IconNames.folder)
            }
            .accessibilityLabel(Copy.revealInFinder)
            .help(Copy.revealInFinder)
            .toolbarSymbolButton()
        }
        // 5. ⓘ Inspector toggle
        ToolbarItem(id: "imageGallery.immersiveInspector", placement: .primaryAction) {
            Button {
                actions.onToggleInspector()
            } label: {
                Label(Copy.toolbarInspectorLabel, systemImage: IconNames.infoCircle)
            }
            .accessibilityLabel(Copy.toolbarInspectorLabel)
            .help(Copy.toolbarInspectorLabel)
            .toolbarSymbolButton()
        }
        // 6. ✕ Close — V6.P0.1 (Phase 0 工具栏打磨, 2026-07-07): placement .primaryAction → .confirmationAction
        //   macOS HIG + Photos 真版 toolbar placement 语义:
        //     - .navigation (sidebar toggle / back / forward)
        //     - .primaryAction (most actions: favorite, rating, reveal, inspector)
        //     - .confirmationAction (destructive / close / done — 远离 primary, 视觉终止)
        //   之前 V6.166.32: 5 个 immersive button 全 .primaryAction, 堆在 toolbar 右侧 cluster
        //   改: ✕ 走 .confirmationAction, 跟其他 4 个 primaryAction 视觉分隔
        //     SwiftUI macOS 14+ .confirmationAction 渲染在最右, 跟 .primaryAction 留 8pt native gap
        //   0 业务代码改动 (action / shortcut / label 全部保留)
        ToolbarItem(id: "imageGallery.immersiveClose", placement: .confirmationAction) {
            Button {
                actions.onDismiss()
            } label: {
                Label(Copy.toolbarCloseLabelPhoto, systemImage: IconNames.xmark)
            }
            .accessibilityLabel(Copy.toolbarCloseLabelPhoto)
            .help(Copy.toolbarCloseLabelPhoto)
            .keyboardShortcut(.cancelAction) // Esc 键
            .toolbarSymbolButton()
        }
    }

}
