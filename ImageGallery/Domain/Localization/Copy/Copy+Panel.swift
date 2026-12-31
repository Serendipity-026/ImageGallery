//
//  Copy+Panel.swift
//  ImageGallery
//
//  Detail panel, status bar, settings panel, and inspector copy.
//

import Foundation

extension Copy.Panel {
    // MARK: - 详情面板
    static func photoPosition(current: Int, total: Int) -> String { String.localizedStringWithFormat(String(localized: "photoPosition", defaultValue: "%lld / %lld"), current, total) }
    static func photoPosition1Indexed(current: Int, total: Int) -> String { String.localizedStringWithFormat(String(localized: "photoPosition1Indexed", defaultValue: "%lld / %lld"), current, total) }
    static func imageDimensions(width: Int, height: Int) -> String { String.localizedStringWithFormat(String(localized: "imageDimensions", defaultValue: "%lld × %lld"), width, height) }
    static let renameHint = String(localized: "renameHint", defaultValue: "给图片一个新名字（不包含扩展名）")
    static let tagLabel = String(localized: "tagLabel", defaultValue: "标签")
    static let addTagHint = String(localized: "addTagHint", defaultValue: "点击 + 添加标签")
    static let deletePhotoConfirm = String(localized: "deletePhotoConfirm", defaultValue: "图片将从图库中移除，文件也会被永久删除。")
    static let emptyRecycleBinConfirm = String(localized: "emptyRecycleBinConfirm", defaultValue: "「最近删除」中的所有素材将被永久删除。此操作无法撤销。")
    static let emptyRecycleBinConfirmTitle = String(localized: "emptyRecycleBinConfirmTitle", defaultValue: "清空「最近删除」？")
    static let permanentlyDeleteWarning = String(localized: "permanentlyDeleteWarning", defaultValue: "将永久删除所选素材。此操作无法撤销。")
    static func recycleBinCount(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "recycleBinCountOne", defaultValue: "「最近删除」中有 1 项素材")
        }
        return String.localizedStringWithFormat(String(localized: "recycleBinCount", defaultValue: "「最近删除」中有 %lld 项素材"), count)
    }

    // MARK: - 状态栏
    static func totalCount(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "totalCountOne", defaultValue: "1 张")
        }
        return String.localizedStringWithFormat(String(localized: "totalCount", defaultValue: "%lld 张"), count)
    }
    static func selectedCount(_ count: Int) -> String { String.localizedStringWithFormat(String(localized: "selectedCount", defaultValue: "已选 %lld 项"), count) }
    static let statusSeparator = String(localized: "statusSeparator", defaultValue: "·")
    static func daysRemaining(_ days: Int) -> String { String.localizedStringWithFormat(String(localized: "daysRemaining", defaultValue: "%lld"), days) }

    // MARK: - 设置面板
    static let viewModeGrid = String(localized: "viewModeGrid", defaultValue: "网格")
    static let viewModeList = String(localized: "viewModeList", defaultValue: "列表")
    static let recycleBinSubtitle = String(localized: "recycleBinSubtitle", defaultValue: "删除的图片会先进入最近删除，超过下面设置的天数后会被自动永久删除。")
    static func thumbnailSizeLabel(_ size: Int) -> String { String.localizedStringWithFormat(String(localized: "thumbnailSizeLabel", defaultValue: "%lld"), size) }
    // MARK: - 大图 Inspector 面板
    // PhotoInfoInspectorView 4 分组 + label
    static let inspectorSectionBasic = String(localized: "inspectorSectionBasic", defaultValue: "基础信息")
    static let inspectorSectionImage = String(localized: "inspectorSectionImage", defaultValue: "图片信息")
    static let inspectorSectionLocation = String(localized: "inspectorSectionLocation", defaultValue: "文件位置")
    static let inspectorSectionAlbum = String(localized: "inspectorSectionAlbum", defaultValue: "整理")
    static let inspectorSectionEditable = String(localized: "inspectorSectionEditable", defaultValue: "照片信息")
    static let inspectorLabelNote = String(localized: "inspectorLabelNote", defaultValue: "备注")
    static let inspectorNotePlaceholder = String(localized: "inspectorNotePlaceholder", defaultValue: "添加备注…")
    static let inspectorNoteAccessibilityHint = String(localized: "inspectorNoteAccessibilityHint", defaultValue: "备注会自动保存，也可以通过搜索找到这项素材")
    static let inspectorLabelFilename = String(localized: "inspectorLabelFilename", defaultValue: "文件名")
    static let inspectorLabelImported = String(localized: "inspectorLabelImported", defaultValue: "导入时间")
    static let inspectorLabelFileSize = String(localized: "inspectorLabelFileSize", defaultValue: "文件大小")
    static let inspectorLabelDimensions = String(localized: "inspectorLabelDimensions", defaultValue: "尺寸")
    static let inspectorLabelColorSpace = String(localized: "inspectorLabelColorSpace", defaultValue: "色彩空间")
    static let inspectorLabelPath = String(localized: "inspectorLabelPath", defaultValue: "路径")
    static let inspectorLabelFolder = String(localized: "inspectorLabelFolder", defaultValue: "文件夹")
    static let inspectorLabelTags = String(localized: "inspectorLabelTags", defaultValue: "标签")
    static let inspectorLabelRating = String(localized: "inspectorLabelRating", defaultValue: "评分")
    static let inspectorLabelOrientation = String(localized: "inspectorLabelOrientation", defaultValue: "方向")
    static let inspectorSectionEXIF = String(localized: "inspectorSectionEXIF", defaultValue: "EXIF")
    static let inspectorLabelCamera = String(localized: "inspectorLabelCamera", defaultValue: "相机")
    static let inspectorLabelLens = String(localized: "inspectorLabelLens", defaultValue: "镜头")
    static let inspectorLabelFocalLength = String(localized: "inspectorLabelFocalLength", defaultValue: "焦距")
    static let inspectorLabelAperture = String(localized: "inspectorLabelAperture", defaultValue: "光圈")
    static let inspectorLabelShutter = String(localized: "inspectorLabelShutter", defaultValue: "快门")
    static let inspectorLabelISO = String(localized: "inspectorLabelISO", defaultValue: "感光度")
    static let inspectorLabelTakenAt = String(localized: "inspectorLabelTakenAt", defaultValue: "拍摄时间")
    static let inspectorNoTags = String(localized: "inspectorNoTags", defaultValue: "无标签")
    static let inspectorHelpToggle = String(localized: "inspectorHelpToggle", defaultValue: "显示 / 隐藏详情面板 (I)")
    static let inspectorCloseLabel = String(localized: "inspectorCloseLabel", defaultValue: "关闭详情面板")
}
