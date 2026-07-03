//
//  DateSectionHeader.swift
//  ImageGallery
//
//  V6.126 (R-13 a11y P2 P2-11): 加 .accessibilityValue 朗读折叠/展开状态
//    复用 SidebarSectionHeader Copy key (a11ySectionExpanded / Collapsed) — 0 新增
//    跟 V6.122 P0-a / V6.123 P0-b / V6.124 P0-c / V6.125 P1 / V6.126 P2-8/9/10/12 i18n 收口同 pattern
//    0 业务逻辑改动
//
//  V4.37.0: 日期分组表头（Photos.app 风格）
//    主 grid 按 importedAt 分段：今天 / 昨天 / 本周 / 本月 / X 月 / X 年
//    段头不吸顶（让照片流连续），只做视觉分组标记
//
//  V5.18: 视觉对齐 Photos.app 真版
//    - 标题字号 .title3 semibold → system 24pt bold（Photos "Today" 头视觉权重）
//    - 删 .background(.red) DEBUG 残留
//    - 顶 padding Spacing.sm → Spacing.lg（段间更舒展，与 Photos 一致）
//    - 计数右侧继续保留（ImageGallery 增强；Photos 无 count）
//
//  V5.21: count 颜色 secondary → primary + 字重 medium (深背景上对比度)
//    - 之前 count "637 张图片" 在深背景下偏淡，截图 29 几乎看不清
//    - 仍比 label 字号小 (callout vs system 24pt)——不抢 label 视觉权重
//
//  V5.56: Key Photo——段头左侧加代表图缩略图 (80x80, 加载 latest non-trashed photo from group)
//    - 镜像 Photos.app 真版: 段头左侧 1 张小图, 标识该日期组
//    - 代表图 selection: ContentViewModel.representativePhoto(for: DateGroup) (按 importedAt 最新非 trashed)
//
//  设计要点：
//  - 标题 24pt bold + primary 色，Photos.app 段落视觉权重
//  - 计数 callout primary medium 右侧（V5.21 加深——深背景可见性）
//  - 顶 16pt 底 4pt padding，让段头与上一段照片明显分隔
//  - 整行可点击（toggle 该日期段的"详情/隐藏"——V4.37.0 暂不实现，仅占位）
//
//  V6.95.16 (V-5 T9): Date section 段头点击折叠 — Photos Days 视图范式
//    - 加 isCollapsed state + chevron icon (▸ / ▾) — 视觉锤明确
//    - onTapGesture 整行 toggle 折叠
//    - 折叠时整段 photos 用 .transition(.opacity) 隐藏 (parent PhotoGridView 控制)
//    - DateSectionHeader 只负责显示 isCollapsed + 发 toggle 信号, 不管 photos 隐藏
//      (parent ForEach 跳过 collapsed group 的 masonryRowsView)
//    - collapsed 状态在 PhotoGridView 持有 (@State), 不持久化 (session 状态)
//

import SwiftUI

struct DateSectionHeader: View {
    let label: String
    let count: Int
    // V5.56: Key Photo 代表图 (optional——空时 fallback text-only header)
    let representative: Photo?

    /// V5.56 简版 init——保持向后兼容 (没 representative 时不显示缩略图, 不可折叠)
    init(label: String, count: Int) {
        self.label = label
        self.count = count
        self.representative = nil
        self.isCollapsed = false
        self.onToggle = nil
    }

    /// V5.56 主 init——传 representative photo
    /// V6.95.16 (V-5 T9): 加 isCollapsed + onToggle — 段头可点击折叠
    init(label: String, count: Int, representative: Photo?, isCollapsed: Bool = false, onToggle: (() -> Void)? = nil) {
        self.label = label
        self.count = count
        self.representative = representative
        self.isCollapsed = isCollapsed
        self.onToggle = onToggle
    }

    // V6.95.16 (V-5 T9): 折叠状态 + toggle 回调
    //   isCollapsed 由 parent (PhotoGridView) 持有, 这里只读 + 显示
    //   onToggle 发信号让 parent 切换 collapsedGroups Set
    let isCollapsed: Bool
    let onToggle: (() -> Void)?

    @State private var loadedImage: NSImage?
    @State private var loadFailed: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: Spacing.sm) {
            // V6.95.16 (V-5 T9): 折叠 chevron — ▸ 展开 / ▾ 折叠
            //   Photos Days 视图真版: 段头左侧小箭头, 点击 toggle 折叠
            //   9pt 字号 + secondary 色, 不抢 label/count 视觉权重
            //   onTapGesture 在整个 HStack (行), 不在 chevron 单独, 整行可点
            Image(systemName: isCollapsed ? IconNames.chevronRight : IconNames.chevronDown)
                .font(Typography.sectionChevron)
                .foregroundStyle(.secondary)
                .frame(width: 12)
            // V5.56: 代表图缩略图 (左侧 32x32 + 6pt corner radius)
            if let photo = representative {
                Group {
                    if let img = loadedImage {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: LayoutMetrics.buttonMd, height: LayoutMetrics.buttonMd)
                            .clipShape(RoundedRectangle(cornerRadius: Radius.md))
                    } else if loadFailed {
                        // 加载失败: 灰底占位
                        RoundedRectangle(cornerRadius: Radius.md)
                            .fill(.quaternary)
                            .frame(width: LayoutMetrics.buttonMd, height: LayoutMetrics.buttonMd)
                    } else {
                        // 加载中: 简单灰底占位 (V5.56)
                        RoundedRectangle(cornerRadius: Radius.md)
                            .fill(.quaternary)
                            .frame(width: LayoutMetrics.buttonMd, height: LayoutMetrics.buttonMd)
                    }
                }
                .task(id: photo.id) {
                    loadFailed = false
                    loadedImage = nil
                    let img = await ImageLoader.loadImageAsync(
                        at: photo.fileURL,
                        maxPixelSize: 80  // V5.56: 32pt × 2.5x retina = 80px
                    )
                    if img == nil {
                        loadFailed = true
                    } else {
                        loadedImage = img
                    }
                }
            }
            Text(label)
                // V5.18: title3 semibold → system 24pt bold（对齐 Photos.app "Today" 视觉权重）
                // V5.27: 24pt bold → 15pt medium——macOS Photos Library 节奏
                // V5.31: 15pt medium → 13pt regular——更 sutil (Photos Days 视图段头实际 ~13pt)
                //   24pt 切碎 grid, 15pt 仍偏'重', 13pt regular 是 Photos 真版
                .font(Typography.dateCaption)
                .foregroundStyle(.primary)
            Spacer()
            // V5.21: count "637 张图片" 颜色 secondary → primary + 字重 medium
            //   之前 secondary 在深背景上偏淡，截图 29 几乎看不清
            //   仍 callout 字号（比 label 15pt 小）——不抢 label 视觉权重
            Text(Copy.dateSectionCount(count))
                .font(Typography.body.weight(.medium))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // V5.18: 顶 padding Spacing.sm → Spacing.lg (16pt)，段间舒展
        .padding(.top, Spacing.lg)
        // V5.18: 加 4pt 底 padding，让段头与下方照片之间留 4pt 微隙
        //   （之前无底 padding，段头紧贴 grid——Photos 实际有微隙）
        // V6.95.18 (V-5 P2 T12): 段间 separator — 段头底部加 1pt hairline
        //   Photos.app Sonoma+ Days 视图真版: 段间有非常细的分隔线 (类似 Finder list view)
        //   1pt line + .tertiary 色 — sutil 不抢 label 视觉
        //   段头底部 padding 调到 8pt, 让 separator 跟段头有微隙
        .padding(.bottom, Spacing.sm)
        .overlay(alignment: .bottom) {
            // V6.95.18: 1pt hairline separator — 段间分隔
            //   .tertiary 是 macOS 系统级三级色, 在 light/dark mode 都 sutil
            //   跨段宽 (maxWidth: .infinity) — 跟 grid 边界对齐
            Rectangle()
                .fill(.tertiary)
                .frame(height: 1)
                .frame(maxWidth: .infinity)
        }
        // V6.95.16 (V-5 T9): 整行可点击折叠 — contentShape 让空白也响应
        //   onToggle 由 parent 传 closure, 段头不持有折叠状态
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle?()
        }
        .help(isCollapsed ? Copy.dateSectionExpand : Copy.dateSectionCollapse)  // V6.95.16: tooltip 解释
        // V6.95.53 (V-7 P3 a11y 3): DateSectionHeader a11y 收口
        //   VoiceOver 导航: 段头是 .isHeader trait, 跳读时独立单位 (跟 SidebarSectionHeader 一致)
        //   折叠 hint: 告诉用户点 = 折叠/展开
        //   .combine: 避免 chevron + label + count 分开念
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\\(label), \(count) 张")
        .accessibilityAddTraits(.isHeader)
        // V6.126 (R-13 a11y P2 P2-11): 加 .accessibilityValue 朗读折叠状态
        //   之前: 折叠/展开状态只在 hint 里 (用户必须触屏才知道当前状态)
        //   现在: label = 名字 + count, value = 当前状态, hint = tap 动作 — 3 维度分开
        //   跟 SidebarSectionHeader 走相同 a11y 字符串 (a11ySectionExpanded / Collapsed) — 0 新增 Copy key
        //   Photos 真版 a11y 范式: 段头能听到 "今天, 12 张, 已展开"
        .accessibilityValue(isCollapsed ? Copy.a11ySectionCollapsed : Copy.a11ySectionExpanded)
        .accessibilityHint(isCollapsed ? Copy.dateSectionExpand : Copy.dateSectionCollapse)
    }
}

#Preview {
    let photo = Photo(
        filename: "key.jpg",
        fileURL: URL(fileURLWithPath: "/tmp/V556_key.jpg"),
        fileSize: 1000,
        width: 100,
        height: 100
    )
    return VStack(alignment: .leading, spacing: 0) {
        DateSectionHeader(label: "今天", count: 12, representative: photo)
        DateSectionHeader(label: "昨天", count: 8)
        DateSectionHeader(label: "本周", count: 47, representative: photo)
        DateSectionHeader(label: "本月", count: 128)
        DateSectionHeader(label: "5 月", count: 64, representative: photo)
        DateSectionHeader(label: "2024 年", count: 250)
    }
    .padding(.horizontal)
    .frame(width: 600)
}
