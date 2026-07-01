//
//  Copy+Core.swift
//  ImageGallery
//
//  Copy enum 核心微文案 (Actions + Sidebar + FilterImport 段)
//  V6.41 (UI refactor): 从 Copy.swift 抽出 — 1 抽 134 行 (1-indexed 20-153)
//
//  抽走段 (3 个 MARK group):
//   - 动作结果 (imported / exported / movedToRecycleBin / copiedToPasteboard / 7 func)
//   - 错误 (3 段式: storageError / pendingPhotoNotFound / importFailed / 7 func+let)
//   - 空态 (含引导: emptyLibrary / emptyRecycleBin / selectAPhoto / 5+ let)
//   - 详情面板 (photoPosition / 2 func)
//   - 状态栏 (statusBarXxx 6 let)
//   - 设置面板 (settingsXxx 3 let + 1 func)
//   - 侧栏 / 按钮 (sidebarXxx / newXxx / addXxx 7 let)
//   - V6.14.3 侧栏 label i18n 化 (sidebarSectionXxx 8 let + emptyNoTags / emptyNoTagsHint)
//   - 筛选 (clearAllFilters 1 let)
//   - 拖拽导入 (dropReleaseToImport / dropSupportedTypes 2 let)
//   - Confirm 对话框 (deletePhotosConfirm / newFolderPrompt / newFolderHint 3)
//   - 重复图清理 (duplicatesXxx 4 func+let)
//   - 上下文菜单 (clearRating 1 let)
//   - 计数 / 辅助 (photoCount / yearLabel / daysBadge / sidebarCount / dateSectionCount / autoDeleteAfterDays 6 func)
//
//  范式: enum Copy extension (跟 struct extension 同范式, static let/func 跨 file 调 OK)
//   - 跟 V6.96.33.2 MainSplitView+Navigation 抽 navTick 范式一致
//   - 0 业务逻辑改动, 0 调用方变化 (Copy.imported 等直接访问 OK)
//
//  V5.50-2 + V5.50-3 + V5.50-4: 微文案字典 (microcopy dictionary)——所有用户可见字符串统一来源
//  V6.95.16 (V-5 T6): 失败态重试文案 + tooltip
//  V6.95.50: 段名独立保留 (sidebarSectionFolders 跟 sidebarSectionAlbums 区分)
//  V6.37.9 printf 修复: copiedToPasteboard 用 printf 而非 Swift 字面拼接
//

import Foundation

extension Copy {
    // MARK: - 动作结果
    static func imported(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "imported", defaultValue: "已导入 %lld 张图片"), count) }
    static func importedPartial(inserted: Int, failed: Int) -> String { String.localizedStringWithFormat(String(localized: "importedPartial", defaultValue: "已导入 %lld 张，%lld 张失败"), inserted, failed) }
    static func exported(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "exported", defaultValue: "已导出 %lld 张图片"), count) }
    static func movedToRecycleBin(_ count: Int, retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "movedToRecycleBin", defaultValue: "已移到回收站（%lld 天后永久删除）"), count, retentionDays) }
    static func movedDuplicates(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "movedDuplicates", defaultValue: "已移到回收站 %lld 张重复图"), count) }
    static func recycledBinEmptied(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "recycledBinEmptied", defaultValue: "已清空回收站（%lld 张）"), count) }
    static func copiedToPasteboard(_ count: Int) -> String {
        // V6.37.9 printf 修复: 原 'count == 1 ? ... : ...\\(count) ...' 是 Swift 字面拼接 — i18n 盲点
        //   英文 "Copied 1 photo" / "Copied 2 photos" 复数变化不在 zh 体现, 但 word order 仍可调整
        String.localizedStringWithFormat(String(localized: "copiedToPasteboard", defaultValue: "已复制 %lld 张图片"), count)
    }

    // MARK: - 错误 (3 段式)
    static let storageError = String(localized: "storageError", defaultValue: "无法保存图片到图库。请检查磁盘空间，或在「系统设置 → 隐私与安全 → 完整磁盘访问权限」中授权 ImageGallery，然后重试。")
    // V6.95.53 (V-7.5 扩展): URL scheme open 找不到 photo — 简短提示 (跟 macOS Photos "Open URL" 失败对齐)
    static let pendingPhotoNotFound = String(localized: "pendingPhotoNotFound", defaultValue: "未找到指定照片。可能在回收站或当前筛选外。")
    static func importFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "importFailed", defaultValue: "导入失败：%@"), filename) }
    static func exportFailed(_ filename: String) -> String { String.localizedStringWithFormat(String(localized: "exportFailed", defaultValue: "导出失败：%@"), filename) }
    static func moveToRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "moveToRecycleBinFailed", defaultValue: "移到回收站失败：%@"), error) }
    static func emptyRecycleBinFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "emptyRecycleBinFailed", defaultValue: "清空回收站失败：%@"), error) }
    static let batchRatingFailed = String(localized: "batchRatingFailed", defaultValue: "批量评分失败")
    static func recycleBinOperationFailed(_ error: String) -> String { String.localizedStringWithFormat(String(localized: "recycleBinOperationFailed", defaultValue: "回收站操作失败：%@"), error) }

    // MARK: - 空态 (含引导)
    static let emptyLibrary = String(localized: "emptyLibrary", defaultValue: "图库还是空的")
    static let emptyLibraryHint = String(localized: "emptyLibraryHint", defaultValue: "把图片拖到这里，或点击 ⌘O 导入")
    static let emptyRecycleBin = String(localized: "emptyRecycleBin", defaultValue: "回收站是空的")
    static let selectAPhoto = String(localized: "selectAPhoto", defaultValue: "选择一张图片")
    static let selectAPhotoHint = String(localized: "selectAPhotoHint", defaultValue: "← → 切换 · ⌘+点击 多选 · ⌥+拖动 框选")
    static let thumbnailLoadFailed = String(localized: "thumbnailLoadFailed", defaultValue: "加载失败")
    // V6.95.16 (V-5 T6): 失败态重试文案 + tooltip
    //   "重新加载" 表达"可点击重试", Photos 真版范式
    static let thumbnailRetry = String(localized: "thumbnailRetry", defaultValue: "重新加载")
    // V6.95.16: 失败态 hover tooltip — 解释重试动作
    static let thumbnailRetryHelp = String(localized: "thumbnailRetryHelp", defaultValue: "点击重新加载此图片")

    // MARK: - 详情面板
    static func photoPosition(current: Int, total: Int) -> String { String.localizedStringWithFormat(String(localized: "photoPosition", defaultValue: "%lld / %lld"), current, total) }
    static func photoPosition1Indexed(current: Int, total: Int) -> String { String.localizedStringWithFormat(String(localized: "photoPosition1Indexed", defaultValue: "%lld / %lld"), current, total) }
    static func imageDimensions(width: Int, height: Int) -> String { String.localizedStringWithFormat(String(localized: "imageDimensions", defaultValue: "%lld × %lld"), width, height) }
    static let renameHint = String(localized: "renameHint", defaultValue: "给图片一个新名字（不包含扩展名）")
    static let tagLabel = String(localized: "tagLabel", defaultValue: "标签")
    static let addTagHint = String(localized: "addTagHint", defaultValue: "点击 + 添加标签")
    static let deletePhotoConfirm = String(localized: "deletePhotoConfirm", defaultValue: "图片将从图库中移除，文件也会被永久删除。")
    static let emptyRecycleBinConfirm = String(localized: "emptyRecycleBinConfirm", defaultValue: "回收站里的所有照片将被永久删除，无法恢复。")
    // V6.09: confirmationDialog title 入库——之前 ContentView+BatchDialogs:58 hardcoded
    static let emptyRecycleBinConfirmTitle = String(localized: "emptyRecycleBinConfirmTitle", defaultValue: "确定要清空回收站吗？")
    static func recycleBinCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "recycleBinCount", defaultValue: "回收站有 %lld 张"), count) }

    // MARK: - 状态栏
    static func totalCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "totalCount", defaultValue: "%lld 张"), count) }
    static func selectedCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "selectedCount", defaultValue: "已选 %lld 张"), count) }
    static let statusSeparator = String(localized: "statusSeparator", defaultValue: "·")
    static func daysRemaining(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "daysRemaining", defaultValue: "%lld"), days) }

    // MARK: - 设置面板
    static let viewModeGrid = String(localized: "viewModeGrid", defaultValue: "网格")
    static let viewModeList = String(localized: "viewModeList", defaultValue: "列表")
    static let viewModeTimeline = String(localized: "viewModeTimeline", defaultValue: "时间线")
    static let recycleBinSubtitle = String(localized: "recycleBinSubtitle", defaultValue: "删除的图片会先进入回收站，超过下面设置的天数后会被自动永久删除。")
    static func thumbnailSizeLabel(_ size: Int) -> String { String.localizedStringWithFormat(String(localized: "thumbnailSizeLabel", defaultValue: "%lld"), size) }

    // MARK: - 侧栏 / 按钮
    static let newFolder = String(localized: "newFolder", defaultValue: "新建文件夹")
    static let newTag = String(localized: "newTag", defaultValue: "新建标签")
    static let folderNamePlaceholder = String(localized: "folderNamePlaceholder", defaultValue: "文件夹名称")
    static let cancel = String(localized: "cancel", defaultValue: "取消")
    static let create = String(localized: "create", defaultValue: "创建")
    static let confirm = String(localized: "confirm", defaultValue: "确定")
    static let delete = String(localized: "delete", defaultValue: "删除")

    // MARK: - V6.14.3: 侧栏 label i18n 化
    //   之前 SidebarView 12 个 hardcoded 中文 ("全部"/"待整理"/"重复图"/"最近 7 天" 等)
    //   走 String(localized:defaultValue:) xcstrings 模式
    //   未来 zh-Hant 真翻译 (V6.15) 只需 xcstrings 加翻译, 代码不动
    // 智能文件夹 row label
    static let sidebarAll = String(localized: "sidebarAll", defaultValue: "全部")
    static let sidebarUnfiled = String(localized: "sidebarUnfiled", defaultValue: "待整理")
    static let sidebarDuplicates = String(localized: "sidebarDuplicates", defaultValue: "重复图")
    static let sidebarRecent7Days = String(localized: "sidebarRecent7Days", defaultValue: "最近 7 天")
    static let sidebarLargeFiles = String(localized: "sidebarLargeFiles", defaultValue: "大图（>5MB）")
    static let sidebarRecentlyDeleted = String(localized: "sidebarRecentlyDeleted", defaultValue: "回收站")
    // section header
    // 2026-06-29 (B1-B6 改造 V6.95.50): sidebar 段重命名
    //   "我的图馆" → "图库" (跟 Photos 真版一致)
    //   "我的文件夹" → "相簿" (跟 Photos 真版一致)
    //   新增 "更多项目" 段 (收纳: 待整理/重复图/最近7天/大图/最近删除)
    // V6.95.50: 删 sidebarSectionLibrary "图库" — B1-B6 改造后 0 引用
    //   SidebarView 5 段 → 3 段扁平化 (图馆 + 智能文件夹 + 我的文件夹 + 标签 → 图馆 + 智能文件夹 + 相簿)
    //   "图库" 段名跟我的图馆 (我的图馆/我的图片) 视觉撞名, 整段已删
    // V6.95.50: 新增 "更多项目" 段 (Photos 真版范式)
    static let sidebarMoreItems = String(localized: "sidebarMoreItems", defaultValue: "更多项目")
    // V6.95.50: 新增 "相簿" 段 (智能文件夹 + 我的文件夹 合并段名)
    static let sidebarSectionAlbums = String(localized: "sidebarSectionAlbums", defaultValue: "相簿")
    // V6.23 (Bug fix): 智能文件夹独立 section — 之前跟"我的图馆"合并, "+" 在 Library header 语义错位
    //   Photos.app 范式: Smart Albums 独立 section, 跟 Library 平级; Folders/Tags 也是独立 section
    static let sidebarSectionSmartFolders = String(localized: "sidebarSectionSmartFolders", defaultValue: "智能文件夹")
    static let sidebarSectionFolders = String(localized: "sidebarSectionFolders", defaultValue: "我的文件夹")  // V6.95.50: 段名独立保留, 跟 sidebarSectionAlbums (相簿 段) 区分
    static let sidebarSectionTags = String(localized: "sidebarSectionTags", defaultValue: "标签")
    static let sidebarSectionRecycleBin = String(localized: "sidebarSectionRecycleBin", defaultValue: "最近删除")
    // 标签 section 空态
    static let emptyNoTags = String(localized: "emptyNoTags", defaultValue: "还没有标签")
    static let emptyNoTagsHint = String(localized: "emptyNoTagsHint", defaultValue: "新建一个标签，给照片打上分类标记")

    // MARK: - 筛选
    static let clearAllFilters = String(localized: "clearAllFilters", defaultValue: "清除全部")

    // MARK: - 拖拽导入
    static let dropReleaseToImport = String(localized: "dropReleaseToImport", defaultValue: "松开导入")
    static let dropSupportedTypes = String(localized: "dropSupportedTypes", defaultValue: "支持图片文件 / 文件夹")

    // MARK: - Confirm 对话框 (V5.50-4 补充)
    static func deletePhotosConfirm(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "deletePhotosConfirm", defaultValue: "选中的图片会移到回收站，%lld 天后自动永久清除。可在回收站中恢复。"), retentionDays) }
    static let newFolderPrompt = String(localized: "newFolderPrompt", defaultValue: "为新文件夹命名")
    static let newFolderHint = String(localized: "newFolderHint", defaultValue: "选\"跳过\"避免重复导入。")

    // MARK: - 重复图清理 (V5.50-4 补充)
    static func duplicatesFoundGroups(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "duplicatesFoundGroups", defaultValue: "发现 %lld 组重复"), count) }
    static func duplicatesCleanable(_ count: Int, size: String) -> String { String.localizedStringWithFormat(String(localized: "duplicatesCleanable", defaultValue: "可清理 %lld 张 · %@"), count, size) }
    static let duplicatesNone = String(localized: "duplicatesNone", defaultValue: "暂无重复图")
    static func duplicatesExplanation(retentionDays: Int) -> String { String.localizedStringWithFormat(String(localized: "duplicatesExplanation", defaultValue: "每组保留导入时间最近的一张，其他移到回收站（%lld 天后自动永久清除）"), retentionDays) }

    // MARK: - 上下文菜单 (V5.50-4 补充)
    static let clearRating = String(localized: "clearRating", defaultValue: "清除评分")

    // MARK: - 计数 / 辅助 (V5.50-4 补充)
    static func photoCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "photoCount", defaultValue: "%lld"), count) }
    static func yearLabel(_ year: String) -> String { year }
    static func daysBadge(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "daysBadge", defaultValue: "%lld"), days) }
    static func sidebarCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "sidebarCount", defaultValue: "%lld"), count) }
    static func dateSectionCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "dateSectionCount", defaultValue: "%lld 张"), count) }
    static func autoDeleteAfterDays(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "autoDeleteAfterDays", defaultValue: "%lld 天后自动永久清除"), days) }

}
