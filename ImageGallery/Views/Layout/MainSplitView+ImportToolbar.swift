//
//  MainSplitView+ImportToolbar.swift
//  ImageGallery
//
//  V6.143 (UI refactor 6/?): MainSplitView toolbar 拆 4 file 之四
//  原位置 MainSplitView.swift L682-851 (170 行 = 87+49+21+分隔)
//  3 @ToolbarContentBuilder funcs:
//    - importSection (L683-768): 主操作 (.primaryAction) — 分享/收藏/导入
//    - moreMenuSection (L777-824): ... 菜单 — 旋转/在 Finder 中显示/标注
//    - progressSection (L832-851): 进度条 — 只在 importProgress > 0 时渲染
//  V6.95.16.14: progressSection 放 filterSection 跟 importSection 之间 (跟 V6.95.53.10 buildBlock 拆解范式一致)
//  V6.96.10 (P0-2 + P0-3): primaryAction 段 1 → 3 button (share/favorite/import)
//  V6.96.15 (P0-3): moreMenuSection — Photos 真版 toolbar 最右 ... 菜单
//  跟 V6.128 / V6.141 / V6.142 范式一致 (抽 extension 到独立 file, 全 file 迁移 0 业务代码改动)
//
//  V6.96.34 (P0 toolbar style system): cancel-import 改 Button(role: .destructive) + 删 4 冗余 .font
//   之前: 4 个 button 写 .font(.system(size: LayoutMetrics.toolbarIcon)) 是 dead code (ToolbarButtonStyle 覆盖)
//     cancel-import button 写 .symbolRenderingMode(.hierarchical) + .foregroundStyle(.red) 也被覆盖
//   改: 删 4 个冗余 .font, cancel-import button 改 Button(role: .destructive) + 删冗余 renderingMode + fg
//     ToolbarButtonStyle 走 native role 路径, destructive 时 idle 走 .red
//   0 业务逻辑改动
//
//  V6.96.34.5 (P2-1 polish): share / cancel-import bounce trigger 接 importTick (修 V6.96.32 dead code)
//   bug: V6.96.32 (P2-16) 设计 importTick 跟踪 importProgress 0/非0 边界次数
//     MainSplitView.swift L275 .onChange 累加 importTick
//     V6.96.32 设计文档: "双 Button (.nonRepeating) bounce 视觉锤 — 开始/完成都给用户即时反馈"
//   问题: V6.96.34 + 之前抽 file 时漏接, ImportToolbar 4 个 button 0 订阅 importTick
//     -> importTick 累加了但无消费者, V6.96.32 设计的"开始/完成 bounce 视觉锤" 实际 0 生效
//   修: share + cancel-import button 订阅 importTick, 边界时 bounce 1 次
//     视觉锤: 用户点 import -> share + cancel-import 同时 bounce 一下, "导入开始" 强化
//            用户点 cancel -> cancel-import bounce 一下, "导入完成/取消" 强化
//   0 业务逻辑改动 (importTick 已经在 MainSplitView 累加, 0 改), 0 性能影响
//   跟 V6.96.34.4 filter 范式一致 (trigger 同步 .environment(\\.toolbarToggled))
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func importSection() -> some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            // V6.96.10 (P0-2): 分享 button — 弹 NSSharingServicePicker
            //   icon: square.and.arrow.up (跟 selection 段导出同 icon 但语义不同 — 导出是 save to disk,分享是 system share sheet)
            //   Photos 真版: share 在右 cluster 跟 import 同段
            //   这里用 square.and.arrow.up (跟 selection 段导出视觉对齐,统一导出/分享 icon)
            Button { toolbarActions.onShare() } label: {
                // V6.96.31 (P2-15 polish): 分享 button 加 .symbolEffect(.bounce) 视觉锤
                //   1-shot action, 无 toggle 状态 — 走 V6.96.26 more menu 同模式
                //   .nonRepeating 首次 bounce — 视觉锤强化"分享操作已触发"
                //   share sheet 弹起有 system 动画, button bounce 跟 sheet 同步
                // V6.95.53.23 (P5+1 hotfix #23): 分享 icon 改 arrowshape.turn.up.forward.fill
                //   修工具欄"重複 share 按鈕"bug (跟 selection 段 export 同 square.and.arrow.up icon)
                //   之前: share 用 square.and.arrow.up,跟 export (L530) 同 icon — 用戶視覺"2 個 share 按鈕"
                //   修: share 改 arrowshape.turn.up.forward.fill (跟 iOS ShareLink 同款)
                //     export 保留 square.and.arrow.up (save to disk 語義)
                //     視覺差異: arrowshape (筆直向上箭頭) vs square.and.arrow.up (方框+箭頭) — 完全不同
                //   行為 0 改: 點擊仍調 toolbarActions.onShare() 彈 NSSharingServicePicker
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                // V6.96.34.5: bounce trigger 改 importTick, 订阅 V6.96.32 设计的 importProgress 0/非0 边界
                //   之前 .nonRepeating 无 value — 按钮每次 redraw (任何 state 变化) 都 bounce, 太频繁且语义脱节
                //   修: value: importTick — 仅 importProgress 边界时 bounce 1 次
                //     视觉锤: 用户点 import -> share + cancel-import 同时 bounce 一下, "导入开始" 强化
                //   0 业务逻辑改动 (importTick 已经在 MainSplitView L275 累加)
                Label(Copy.toolbarShareLabel, systemImage: IconNames.arrowshapeTurnUpForwardFill)
                    .symbolEffect(.bounce.down, value: importTick)
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty)
            .help(Copy.toolbarShareHelp)
            .accessibilityLabel(Copy.a11yToolbarShare)

            // V6.96.10 (P0-2): 收藏 button — 把选中照片评分设为 5 (Photo.isFavoriteComputed 语义)
            //   icon: heart / heart.fill 跟 selected 状态联动 (Photos 真版 heart toggle)
            //   selected 状态: isToggleFavorite = selection 全是 favorite (>=5 stars)
            //   Photos 真版: 收藏 button 在 sidebar 段 + 工具栏,跟 isFavorite 双向联动
            //   toggle: 当前全是 favorite → 全部设为 0;否则全部设为 5
            // V6.96.10 (P0-2 polish): 收藏 button 用 outline heart (跟 Photos 真版 toolbar love icon 一致)
            //   选中态 (rating 5) 视觉锤走 sidebar 段 / 菜单 / 角标 — toolbar 极简不画 fill 切换
            //   ContentView onFavorite 内部判 allFavorited toggle 行为
            Button {
                toolbarActions.onFavorite()
                // V6.96.31: favorite toggle 触发 favTick +1 — 视觉锤 feedback
                favTick &+= 1
            } label: {
                // V6.96.31: 收藏 button 加 .symbolEffect(.bounce) 视觉锤
                //   favorite 有 toggle 语义, 走 V6.96.28 navTick 同模式 (累加 trigger)
                //   value: favTick — 每次 toggle 触发 bounce
                //   Photos 真版: heart icon bounce on toggle (Sonoma+ 实测)
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                Label(Copy.toolbarFavoriteLabel, systemImage: IconNames.heart)
                    .symbolEffect(.bounce.down, value: favTick)
            }
            .toolbarSymbolButton()
            .disabled(selectionEmpty)
            .help(Copy.toolbarFavoriteHelp)
            .accessibilityLabel(Copy.a11yToolbarFavorite)

            // V6.95.16.14 (用户反馈 hotfix): 取消导入按钮变进度条
            //   之前: importProgress > 0 时按钮 label 改 ProgressView + 百分比文字 (V6.95.4 V-2.5)
            //   问题: 按钮 label 切换让导入按钮位置/宽度变化, 视觉跳变, 工具栏不整齐
            //   修: 按钮永远显示 Label icon (跟其他 toolbar 按钮一致), 进度条独立到 progressSection
            // V6.96.10 (P0-3): import button 进度跑时变 xmark.circle (Photos 真版取消 button)
            //   icon: square.and.arrow.down (idle) ↔ xmark.circle.fill (importing)
            //   action: idle → onImport, importing → onImportCancel
            //   视觉锤: 用户看到 button 变 xmark 就知道"现在能取消"
            if importProgress > 0 {
                // V6.96.34: cancel-import 改 Button(role: .destructive) — 走 native destructive role 路径
                //   之前: 写 .symbolRenderingMode(.hierarchical) + .foregroundStyle(.red) 在 Button label 内部
                //     被 ToolbarButtonStyle 整体覆盖 (V6.95.4 注释说 "monochrome 在 toolbar 看起来更实, hierarchical 偏灰")
                //     实际渲染走 .monochrome + .primary (覆盖后)
                //   修: 改 Button(role: .destructive), SwiftUI Configuration.role 拿 role
                //     ToolbarButtonStyle.makeBody 内部读 role, destructive 时 idle 走 .red
                //   删冗余 .font / .symbolRenderingMode / .foregroundStyle (3 个 dead code, 走 ToolbarButtonStyle 内部)
                //   视觉对比: 之前 (xmark 走 .primary, 跟 share/favorite 同色) -> 现在 (xmark idle 走 .red, 视觉锤强)
                // V6.96.34.5: cancel-import 订阅 importTick, 边界时 bounce 1 次
                //   修 V6.96.32 设计的"双 Button bounce 视觉锤" 实际 0 生效 dead code
                //   视觉: share + cancel-import 在 importProgress 0->>0 (开始) 跟 >0->0 (完成/取消) 时同时 bounce
                Button(role: .destructive) { toolbarActions.onImportCancel() } label: {
                    Label(Copy.toolbarCancelImportLabel, systemImage: IconNames.xmarkCircleFill)
                        .symbolEffect(.bounce.down, value: importTick)
                }
                .toolbarSymbolButton()
                .help(Copy.toolbarCancelImportHelp)
                .accessibilityLabel(Copy.a11yToolbarCancelImport)
            } else {
                Button { toolbarActions.onImport() } label: {
                    // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                    Label(Copy.toolbarImportLabel, systemImage: IconNames.squareAndArrowDown)
                }
                .toolbarSymbolButton()
                .help(Copy.toolbarImportHelp)
                .accessibilityLabel(Copy.a11yToolbarImport)
            }
        }
        // V6.95.1 (Part 6): 删 .primaryAction ⓘ 注释 — 详情面板已从主窗口整体移除
        //   单图详情列由 ImmersivePhotoView 内置 (i 键 toggle 320pt 右列)
        //   V6.95.16.14: 主窗口 toolbar 维持 8 项, 进度条单独段 (progressSection, 见下)
        //   V6.96.10: primaryAction 段从 1 button 升到 3 button (share/favorite/import)
    }

    @ToolbarContentBuilder
    func moreMenuSection() -> some ToolbarContent {
        ToolbarItem(placement: .automatic) {
            Menu {
                Button {
                    toolbarActions.onRotateLeft()
                } label: {
                    Label(Copy.toolbarRotateLeftLabel, systemImage: IconNames.rotateLeft)
                }
                .disabled(selectionEmpty)
                Button {
                    toolbarActions.onRotateRight()
                } label: {
                    Label(Copy.toolbarRotateRightLabel, systemImage: IconNames.rotateRight)
                }
                .disabled(selectionEmpty)
                Divider()
                Button {
                    toolbarActions.onRevealInFinder()
                } label: {
                    Label(Copy.revealInFinder, systemImage: IconNames.folder)
                }
                .disabled(selectionEmpty)
                Divider()
                Button {
                    toolbarActions.onMarkup()
                } label: {
                    Label(Copy.toolbarMarkupLabel, systemImage: IconNames.pencilTipCropCircle)
                }
                .disabled(selectionEmpty)
            } label: {
                // V6.96.26 (P2-10 polish): more menu button 加 .symbolEffect(.bounce) 视觉锤
                //   之前 V6.96.15 (P0-3): more menu 0 视觉锤, button 0 动画, .help 只有 "更多操作"
                //   Photos 真版 (macOS Sonoma+) Menu button: NSMenu 自身展开有 system 动画
                //     跟 filter/sort/view mode bounce 看似脱节, 但 Photos 真版 Menu button 0 bounce
                //   改: 加 .symbolEffect(.bounce.down) 无 value
                //     SwiftUI 首次 redraw 触发一次 bounce — 视觉锤强化"这里有更多操作"
                //     之后稳定 0 频繁 bounce (Menu button 不会频繁 redraw)
                //   性能: 0 开销 (首次 bounce 一次性触发)
                //   替代方案否决: ⇧⌘M 快捷键 — 需要额外 keyboardShortcut 绑定, 跨 menu/View 多处
                //     单 toolbar polish 加 1 个全 app 快捷键 scope 太大, 留 V1.1 单独 PR
                // V6.96.34: 删 .font (dead code, ToolbarButtonStyle 内部覆盖)
                Label(Copy.toolbarMoreLabel, systemImage: IconNames.ellipsisCircle)
                    .symbolEffect(.bounce.down, options: .nonRepeating)
            }
            .help(Copy.toolbarMoreHelp)
            .accessibilityLabel(Copy.a11yToolbarMore)
        }
    }

    @ToolbarContentBuilder
    func progressSection() -> some ToolbarContent {
        if importProgress > 0 {
            ToolbarItemGroup(placement: .secondaryAction) {
                HStack(spacing: Spacing.xs) {
                    ProgressView(value: importProgress)
                        .progressViewStyle(.linear)
                        .frame(width: 80)
                    // V6.95.4: 进度文字 12pt captionPlus + 等宽数字
                    //   11pt 偏小, 12pt 是 macOS 真版 toolbar 进度文字尺寸
                    Text("\(Int(importProgress * 100))%")
                        .font(Typography.captionPlus.monospacedDigit())
                        .foregroundStyle(Surface.textSecondary)
                }
                .help("导入进度 \(Int(importProgress * 100))%")
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Copy.a11yToolbarImportProgress)
                .accessibilityValue("\(Int(importProgress * 100))%")
            }
        }
    }
}
