//
//  ThumbnailToolbarButton.swift
//  ImageGallery
//
//  V6.143 (UI refactor 6/?): MainSplitView toolbar 拆 4 file 之三
//  原位置 MainSplitView.swift L579-672 (94 行)
//  1 @ToolbarContentBuilder func: layoutSection
//  V6.95.16.14: 缩略图大小 slider
//  跟 V6.128 / V6.141 / V6.142 范式一致 (抽 extension 到独立 file, 全 file 迁移 0 业务代码改动)
//
//  V6.96.33.1 (P5+1 hotfix #24.1): 改 zoom 段 icon chevron.left/right -> minus.magnifyingglass/plus.magnifyingglass
//   bug: toolbar nav 段 (back/forward) 用 chevron.backward/forward, zoom 段 (缩小/放大) 用 chevron.left/right
//        2 对 chevron 在 24x24 pt 渲染下视觉几乎一样 (chevron.backward vs chevron.left 弧度差 <= 1px, 眼睛分辨不出)
//        用户实测「2 对同款 chevron」, 视觉撞车
//   修: zoom 段 icon 改 Photos 真版范式 minus.magnifyingglass / plus.magnifyingglass
//     - 跟 nav 段 chevron 视觉完全不撞 (无方向歧义: chevron 偏 navigation, +/-, 偏 zoom)
//     - Photos.app / Preview / QuickTime zoom control 全部用 +/- (Photos 真版 Sonoma+ 实测)
//     - Photos 真版 toolbar 范式
//   同步改:
//     - font .system(size: 11, weight: .semibold) -> .system(size: 12, weight: .regular)
//       Photos 真版 zoom icon 是 12pt regular, 跟其他 toolbar icon (size: LayoutMetrics.toolbarIcon) 字重统一
//     - bounce 注释更新: 之前 "chevron.left bounce.left 反向 / chevron.right bounce.right 同向" 改成 minus/plus 语义
//   0 业务代码改动 (button action 0 改, shortcut .symbolEffect trigger value: thumbnailSize 0 改)
//   toolbar 视觉: [...selection 3 btn...] | [minus] [+] | [...filter 4 btn...] | [import 3 btn]
//   视觉验证: 4 个 chevron (nav back/forward) + 2 个 +/- (zoom) = 6 个独立 icon, 0 撞车
//
//  V6.96.34 (P0 toolbar style system): zoom 段 .font/.frame 改用 ToolbarIconStyle 常量
//   之前 V6.96.33.1 (hotfix #24.1): zoom 段硬编码 .font(.system(size: 12, weight: .regular)) + .frame(width: 24, height: 24)
//     跟其他 14 个 button 走 .font(.system(size: 15)) + .frame(width: 28, height: 28) 不统一
//   改: zoom 段走 ToolbarIconStyle.size (15) + ToolbarIconStyle.frame (28) 跟其他 14 个 button 对齐
//     Photos 真版 NSToolbar standardItemHeight 28pt, 跟 14 个 button 视觉尺寸像素级一致
//   0 业务代码改动 (button action 0 改, .symbolEffect trigger value: thumbnailSize 0 改)
//   视觉: zoom 段 24×24 -> 28×28 (跟其他段 default 28pt 对齐), 14 个 button + 2 个 zoom button = 16 个 button 全部 28×28
//
//  V6.96.34.6 (P0 toolbar style system 收口, 阶段 2.x polish): 删 zoom 段 Capsule 浮岛背景
//   之前 V6.96.3: zoom 段外加 Capsule().fill(.quaternary.opacity(0.6)) + .padding(.h, 2) + .padding(.v, 2)
//     当时为了让 zoom 段视觉权重提升 (50% → 60% opacity), 跟其他 5 段 (nav/selection/view/filter/import) 区分
//   bug: 1 个段用 capsule 浮岛, 其他 5 段都靠段间 1pt × 18pt Divider (overlay tertiary 0.3) 视觉分组
//     toolbar 6 段视觉规范不统一 — 1 段用 capsule 浮岛, 5 段用 Divider separator
//   Photos 真版 (macOS Sonoma+): 0 个段用 capsule 浮岛, 全用 1pt × 18pt Divider 段间 separator
//   改: 删 capsule 浮岛 + 删 .padding(.h, 2) + 删 .padding(.v, 2) + 合并双重 HStack wrapping 成 1 层 HStack
//     - 段内 [-]/[+] 之间的 1pt × 14pt Divider (overlay tertiary 0.4) 保留 → 段内仍视觉分组
//     - 段间 selection↔zoom 跟 zoom↔filter 的 1pt × 18pt Divider (overlay tertiary 0.3) 保留 → 段间仍视觉分组
//     - 段前 16pt Color.clear spacer ToolbarItem (V6.96.5) 保留 → 段前空隙
//   视觉: 6 段视觉规范完全统一, 全部走 1pt Divider 段间 separator
//     14 button + 2 zoom button = 16 button 全部 28×28 frame + 15pt regular (ToolbarIconStyle 统一)
//     toolbar 视觉: [nav] | [selection] | [zoom] | [view+filter] | [import+share+cancel]
//   0 业务代码改动 (button action 0 改, .symbolEffect trigger value: thumbnailSize 0 改, .help() 0 改)
//   风险 (中等, 已评估): user 可能视觉依赖 capsule 作为「zoom 段边界」心理暗示 — Photos 真版无 capsule, HIG 一致
//   视觉验证: 删 capsule 后 zoom 段 button 间距跟其他段 button 间距一致, 段内 1pt Divider 自带 [-]/[+] 分组
//

import SwiftUI

extension MainSplitView {
    @ToolbarContentBuilder
    func layoutSection() -> some ToolbarContent {
        // V6.266: zoom 段 .primaryAction placement — SwiftUI 自动加圆角矩形 grouped background
        //   跟 selection/preview/import 段 1:1
        // V6.282: layout 段 .primaryAction → .automatic + .toolbarSoloCluster()
        ToolbarItem(placement: .automatic) {
            // V6.96.3 (P0-1.2 polish): zoom 段独立 visual group — 加 visible vertical separator
            //   V6.96.2 用 8pt Spacer 用户实测"看不到",8pt 空隙太窄
            //   V6.96.1 用 50% capsule fill 也不够明显
            //   Photos 真版 view options 跟 selection 段: 中间有 1pt vertical Divider
            //     18pt 高 (跟 toolbar 内部可视高度一致),tertiary 30% opacity
            //   改: 替换 8pt Spacer → visible Divider 1pt × 18pt
            //     + spacer 加大到 6pt (separator 跟 zoom 浮岛呼吸)
            //     + capsule fill 50% → 60% (进一步视觉权重)
            //   视觉对比:
            //     - 前: [selection 3 btn]   [ - ] │ [ + ]   [import]   (8pt 不可见)
            //     - 后: [selection 3 btn]  │  [ - ] │ [ + ]  [import]  (显式 separator)
            //   Photos 真版段间 separator: Divider().frame(width: 1, height: 18).overlay(.tertiary.opacity(0.3))
            // V6.96.3 fix: let density 提到外层 HStack scope,供 .help() / .accessibilityValue() 访问
            let density = ThumbnailDensity.nearest(to: thumbnailSize)
            // V6.96.5: 段前 0pt padding — 视觉空隙由独立 spacer ToolbarItem 负责 (在 toolbarContent 里)
            //   V6.96.3 用了 leading visible Divider 跟 selection 段视觉冲突
            //   V6.96.4 改用 .padding(.leading, 12) 但 SwiftUI 经常 strip 掉
            //   V6.96.5 改用独立 16pt Color.clear ToolbarItem (在 toolbarContent 里,见上)
            // V6.96.34.6: 删外层 HStack wrapping + 删 .padding(.h, 2) + .padding(.v, 2) + Capsule 浮岛
            //   合并双重 HStack -> 1 层 HStack, 直接平铺 [-]/[+] button + 段内 1pt Divider
            //   跟其他 5 段 (selection/view/filter/import/nav) 视觉规范完全统一
            //   1 个段走 1 层 HStack (selection 段也是 1 层 HStack), toolbar 6 段结构对齐
            // V6.263 (P1 toolbar 视觉分组): zoom 段改 HStack(spacing: 4) + 删段内 1pt×14pt Divider
            //   之前: HStack(spacing: 0) + 段内 Divider — Photos 真版 zoom 段 2 button 之间 4pt 紧贴
            //     1pt×14pt Divider 是历史 V6.96.7 段内分组残留, 实际 2 button 已经够 visual cluster
            //   现在: HStack(spacing: 4) — 跟 selection 段 / import 段 (V6.96.10) 4pt 范式统一
            //     段内 cluster 视觉: [-] [+] 4pt 紧贴
            //     段间 separator: 1pt×18pt Divider (V6.96.7 既有) 视觉分组
            //   0 业务代码改动, 0 视觉行为变化
            HStack(spacing: 4) {
                    // 左 button — smaller (Photos 真版: minus.magnifyingglass, 12pt regular)
                    // V6.96.33.1 (P5+1 hotfix #24.1): icon chevron.left -> minus.magnifyingglass
                    //   修「nav 段 chevron 跟 zoom 段 chevron 视觉撞车」— +/- 跟 chevron 视觉不撞
                    Button {
                        if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
                            thumbnailSize = prev.size
                        }
                    } label: {
                        // V6.96.30 (P2-14 polish): 缩小 button 加 .symbolEffect(.bounce.down)
                        //   缩小 = thumbnailSize 减小, bounce 视觉锤跟 nav back 段 (V6.96.28) 同模式
                        //   0 方向语义: 之前 chevron.left 注释说 "bounce.left 反向" 是 chevron 时代误解
                        //     实际 SwiftUI symbolEffect(.bounce.down) 不接方向参数, 视觉只有 down 弹一下
                        //   value: thumbnailSize — 缩放动作触发 bounce
                        // V6.96.34: 改 .font/.frame 用 ToolbarIconStyle (跟其他 14 个 button 统一)
                        //   之前 V6.96.33.1 (hotfix #24.1) 硬编码 12pt regular + 24x24 frame
                        //   改: ToolbarIconStyle.size (15) + ToolbarIconStyle.frame (28) 跟其他 button 对齐
                        //   视觉: zoom button 跟其他 14 个 button 视觉尺寸像素级一致
                        Image(systemName: IconNames.minusMagnifyingglass)
                            .font(.system(size: ToolbarIconStyle.size, weight: ToolbarIconStyle.weight))
                            .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
                            .contentShape(Rectangle())
                            .symbolEffect(.bounce.down, value: thumbnailSize)
                    }
                    .buttonStyle(.plain)
                    .toolbarSoloCluster()
                    .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
                    .help("缩小缩略图 (⌘-) · 当前 \(density.label) · \(Int(thumbnailSize)) pt")
                    .accessibilityLabel(Copy.a11yToolbarZoomOut)
                    // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
                    .accessibilityHint(Copy.a11yToolbarZoomOutHint)
                    .focusable()
                    .focusEffectDisabled(false)

                    // V6.263: 删段内 1pt×14pt Divider — 4pt cluster 已视觉分组
                    // 右 button — larger (Photos 真版: plus.magnifyingglass, 12pt regular)
                    // V6.96.33.1 (P5+1 hotfix #24.1): icon chevron.right -> plus.magnifyingglass
                    //   修「nav 段 chevron 跟 zoom 段 chevron 视觉撞车」— +/- 跟 chevron 视觉不撞
                    Button {
                        if let next = ThumbnailDensity.larger(than: thumbnailSize) {
                            thumbnailSize = next.size
                        }
                    } label: {
                        // V6.96.30: 放大 button 加 .symbolEffect(.bounce.down)
                        //   放大 = thumbnailSize 增大, bounce 视觉锤跟缩小对称
                        //   0 方向语义: 之前 chevron.right 注释说 "bounce.right 同向" 跟缩小按钮注释错位
                        //     实际 SwiftUI symbolEffect(.bounce.down) 不接方向参数
                        //   value: thumbnailSize — 缩放动作触发 bounce
                        // V6.96.34: 改 .font/.frame 用 ToolbarIconStyle (跟其他 14 个 button 统一)
                        Image(systemName: IconNames.plusMagnifyingglass)
                            .font(.system(size: ToolbarIconStyle.size, weight: ToolbarIconStyle.weight))
                            .frame(width: ToolbarIconStyle.frame, height: ToolbarIconStyle.frame)
                            .contentShape(Rectangle())
                            .symbolEffect(.bounce.down, value: thumbnailSize)
                    }
                    .buttonStyle(.plain)
                    .toolbarSoloCluster()
                    .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
                    .help("放大缩略图 (⌘+) · 当前 \(density.label) · \(Int(thumbnailSize)) pt")
                    .accessibilityLabel(Copy.a11yToolbarZoomIn)
                    // V6.95.53 (V-7 P3 a11y 1+2): 加 hint + focusable
                    .accessibilityHint(Copy.a11yToolbarZoomInHint)
                    .focusable()
                    .focusEffectDisabled(false)
            }
            // V6.96.5: 段前 0pt padding (改用独立 spacer ToolbarItem 加大视觉空隙)
            //   .padding(.leading, 12) 在 ToolbarItem 内可能被 SwiftUI 忽略 / 不生效
            //   改: 在 toolbarContent 里 selection 跟 zoom 中间插一个 Color.clear spacer (16pt)
            //   SwiftUI 会把它当成独立 ToolbarItem, 自动分配空间
            .help("缩略图大小 · \(density.label) · \(Int(thumbnailSize)) pt")
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Copy.a11yToolbarThumbnailSize)
            .accessibilityValue("\(density.label), \(Int(thumbnailSize)) pt")
        }
    }
}
