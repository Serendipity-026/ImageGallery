//
//  PhotoGridEmptyState.swift
//  ImageGallery
//
//  V5.29: 空状态视图——从 PhotoGridView 拆出
//    6 个 empty 场景根据 filter 状态切换 icon/title/hint/CTA
//    V4.9.0: 区分 3 种 empty 场景,提供主 + 次 CTA
//      - 无图片 (首次启动) → 主"导入图片"
//      - 空相册/标签 → 主"导入图片" + 次"查看全部"
//      - 无搜索结果 → 主"清除搜索" + 次"查看全部"
//
//  V5.8: 砍"收藏"空状态——V5.7 砍 .favorites 侧边栏后 dead
//

import SwiftUI

// MARK: - CTA 配置

// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void callback, Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct PhotoGridEmptyCTA: @unchecked Sendable {  // V6.323: 持 () -> Void callback, @unchecked escape hatch
    let label: String
    var systemImage: String? = nil
    let onTap: () -> Void
}

// MARK: - 主视图

struct PhotoGridEmptyState: View {
    let searchText: String
    let folder: Folder?
    let tag: Tag?
    let filterUnfiled: Bool
    let filterDuplicates: Bool
    let filterRecent7Days: Bool
    let filterLargeFiles: Bool
    let filterInTrash: Bool
    let isFilterActive: Bool
    let onImport: () -> Void
    let onClearFilters: () -> Void
    // V6.08: 回收站空状态副提示需要 retentionDays (之前写死 defaultValue=30)
    let retentionDays: Int

    var body: some View {
        EmptyStateView(
            icon: icon,
            title: text,
            subtitle: hint,
            // V6.61: Surface.accentEmphasis → .accent (空状态视觉重做)
            //   .accent 让 EmptyStateView 自动派生 12% 圆形 backdrop + 全饱和 icon tint
            style: .accent,
            primaryAction: primaryAction.map {
                EmptyStateView.Action(
                    label: $0.label,
                    systemImage: $0.systemImage,
                    onTap: $0.onTap
                )
            },
            secondaryAction: secondaryAction.map {
                EmptyStateView.Action(
                    label: $0.label,
                    systemImage: $0.systemImage,
                    onTap: $0.onTap
                )
            },
            // V6.95.26 (V-6 P2 T13): 9 场景分 2 类 — 2 用 native, 7 用 custom
            //   T13 决策冗余: useNativeStyle=true 时 EmptyStateView 内部 style 派生 (圆形 backdrop + tint) 全没用到
            //   之前 6 场景统一 true, 跟 V6.61 custom 视觉锤脱节
            //   现在: 2 系统感场景 (首次启动 / 无搜索结果) 走 ContentUnavailableView
            //         7 app-特有场景 (filter/folder/tag/unfiled/duplicates/trash/recent/large) 走 V6.61 custom
            useNativeStyle: shouldUseNativeStyle,
            // V6.96.19 (P2-3 polish): 首启动 (showImport=true) 场景 backdrop 用 app icon
            //   强化产品识别度 — 用户第一次打开 app, 立刻知道是 ImageGallery
            //   无搜索结果场景用 SF Symbol (搜索是通用动作, 没必要 app icon)
            showAppIcon: showImport
        )
    }

    /// V6.95.26 (V-6 P2 T13): useNativeStyle 决策属性
    ///   - true: 系统 ContentUnavailableView 风格 (macOS 15+ 真版)
    ///     适用: 无图片 (首次启动) / 无搜索结果 — 2 场景
    ///     理由: 'app 还没内容' / '搜索无结果' 是系统感, 走 ContentUnavailableView
    ///   - false: V6.61 custom 圆形 backdrop 视觉锤
    ///     适用: filter 无匹配 / 空 folder / 空 tag / 空 unfiled / 空 duplicates / 空 trash / 空 recent7Days / 空 largeFiles — 7 场景
    ///     理由: app 特有功能, custom 视觉锤 + V6.61 圆形 backdrop 视觉重量更强
    private var shouldUseNativeStyle: Bool {
        // 1. 无搜索结果 — 走 native (系统感 '搜索无结果')
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty { return true }
        // 2. 无图片 (首次启动, 全 default) — 走 native ('app 还没内容')
        //   showImport 已经判定这个场景, 复用同一逻辑避免重复
        if showImport { return true }
        // 3. 其他 7 场景 — 走 V6.61 custom 圆形 backdrop
        return false
    }

    // MARK: - CTA 决策

    private var primaryAction: PhotoGridEmptyCTA? {
        // 无搜索结果 → "清除搜索" (通过 onClearFilters 触发: 清 searchText + 切回全部)
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            return PhotoGridEmptyCTA(
                label: Copy.clearSearch,
                systemImage: IconNames.xmarkCircle,
                onTap: { onClearFilters() }
            )
        }
        // 首次启动 (无任何 filter) → "导入图片"
        // V6.21.4 (audit fix #7): label 拼接而非 hardcoded "(⌘O)"
        //   之前 Copy.importActionWithShortcut = "导入图片 (⌘O)" 在 xcstrings 里 hardcode
        //   现在 caller 拼接: "\(importAction) (⌘O)" — 翻译时只翻译 "导入图片", ⌘O 永远正确
        if showImport {
            return PhotoGridEmptyCTA(
                label: "\(Copy.importAction) (⌘O)",  // 拼接主 CTA + 系统快捷键
                systemImage: IconNames.squareAndArrowDown,
                onTap: onImport
            )
        }
        return nil  // 其他场景无主 CTA (如回收站空、收藏空等)
    }

    private var secondaryAction: PhotoGridEmptyCTA? {
        // 无搜索结果 → "查看全部" (回到全部视图)
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            return PhotoGridEmptyCTA(
                label: Copy.viewAll,
                onTap: { onClearFilters() }
            )
        }
        // folder/tag 模式空 → "查看全部"
        if folder != nil || tag != nil {
            return PhotoGridEmptyCTA(
                label: Copy.viewAll,
                onTap: { onClearFilters() }
            )
        }
        // V6.21.4 (audit fix #6): 删副 CTA "拖入图片" 死按钮 — 之前 onTap: {} 点了没反应
        //   现在依赖 hintStartImport 文案 ("拖入图片，或点击'导入图片'开始添加") 包含 drag-drop 信息
        return nil
    }

    private var showImport: Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty && !filterUnfiled
            && folder == nil && tag == nil && !filterDuplicates
            && !filterInTrash  // V3.6 NEW: 回收站空状态不显示导入按钮
    }

    // MARK: - 文案决策

    private var icon: String {
        // V4.36.x: 工具栏筛选激活 → 漏斗 icon
        if isFilterActive { return "line.3.horizontal.decrease.circle" }
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty { return "magnifyingglass" }
        // V5.8: 砍"收藏"图标分支
        if filterUnfiled { return "tray" }
        if folder != nil { return "folder" }
        if tag != nil { return "tag" }
        if filterDuplicates { return IconNames.docOnDoc }
        if filterRecent7Days { return IconNames.clockArrowCirclepath }
        if filterLargeFiles { return "externaldrive" }
        if filterInTrash { return "trash" }  // V3.6 NEW
        return IconNames.photoOnRectangleAngled
    }

    private var text: String {
        // V4.36.x: 工具栏筛选激活但无匹配
        if isFilterActive { return Copy.emptyNoMatchFilter }
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty { return Copy.emptyNoMatchSearch }
        // V5.8: 砍"收藏"空状态文本
        if filterUnfiled { return Copy.emptyUnfiled }
        // V6.443.1 (P0 empty state polish, 2026-07-05): folder 空状态显示具体名
        //   之前 V5.29 用 Copy.emptyFolder ("这个文件夹还没有照片") — 不指明哪个文件夹
        //   改: 调 Copy.emptyFolderInName(folder.name) — Photos 真版空状态范式「这个 [位置] 还没有 [内容]」
        //   用户看到 "「旅行 2025」还没有照片" 立刻知道是哪个文件夹空
        if let folder { return Copy.emptyFolderInName(folder.name) }
        // V6.443.1: tag 空状态显示具体标签名 (含 # 前缀区分于普通文本)
        if let tag { return Copy.emptyTagInName(tag.name) }
        if filterDuplicates { return Copy.emptyDuplicates }
        if filterRecent7Days { return Copy.emptyRecent7Days }
        if filterLargeFiles { return Copy.emptyLargeFiles }
        if filterInTrash { return Copy.emptyRecycleBin }  // V3.6 NEW (Copy 已有)
        return Copy.emptyNoPhotosYet
    }

    private var hint: String {
        // V4.36.x: 提示调整筛选条件
        if isFilterActive { return Copy.hintFilterAdjust }
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty { return Copy.hintSearchOther }
        // V5.8: 砍"收藏"空状态提示
        if filterUnfiled { return Copy.hintMoveToFolder }
        if folder != nil { return Copy.hintAutoImportToFolder }
        if tag != nil { return Copy.hintAddTagInDetail }
        if filterDuplicates { return Copy.hintDuplicatesAuto }
        // V6.443.2 (P0 empty state polish, 2026-07-05): recent7Days 场景给专属 hint
        //   之前: 走 Copy.hintStartImport ("拖入图片...") — 错位, recent7Days 不需要拖入
        //   改: Copy.hintRecent7Days ("导入新照片后会按时间顺序自动出现在这里")
        if filterRecent7Days { return Copy.hintRecent7Days }
        // V6.443.2: largeFiles 场景给专属 hint (同上范式)
        if filterLargeFiles { return Copy.hintLargeFiles }
        if filterInTrash { return Copy.hintTrashAutoPurge(days: retentionDays) }  // V6.08: 不用 defaultValue
        return Copy.hintStartImport
    }
}
