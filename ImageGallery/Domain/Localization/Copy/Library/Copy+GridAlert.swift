//
//  Copy+GridAlert.swift
//  ImageGallery
//
//  Grid status, alerts, selection toasts, and rotation feedback copy.
//

import Foundation

extension Copy.Library {
    static let gridViewTitleAll = String(localized: "gridViewTitleAll", defaultValue: "全部素材")
    // status: "X 张 · Y" (%lld + %@) + " · 已筛选 (X)" suffix
    static func statusCountAndSize(_ count: Int, size: String) -> String {
        String.localizedStringWithFormat(String(localized: "statusCountAndSize", defaultValue: "%lld 张 · %@"), count, size)
    }
    static func statusFilteredSuffix(_ activeCount: Int) -> String {
        String.localizedStringWithFormat(String(localized: "statusFilteredSuffix", defaultValue: " · 已筛选 (%lld)"), activeCount)
    }
    static func confirmPermanentDeletion(_ count: Int) -> String {
        if count == 1 {
            return String(localized: "confirmPermanentSingle", defaultValue: "永久删除选中的 1 项素材？")
        }
        return String.localizedStringWithFormat(
            String(localized: "confirmPermanentMany", defaultValue: "永久删除选中的 %lld 项素材？"), count
        )
    }

    static func alertDeleteNPhotos(_ n: Int) -> String {
        if n == 1 {
            return String(localized: "alertDeleteSingleItem", defaultValue: "将 1 项移到「最近删除」？")
        }
        return String.localizedStringWithFormat(
            String(localized: "alertDeleteNPhotos", defaultValue: "将 %lld 项移到「最近删除」？"), n
        )
    }
    // duplicates alert: "发现 X 张已存在 / Y 张新文件" (%lld + %lld)
    static func duplicatesFoundBreakdown(_ existing: Int, newCount: Int) -> String {
        String.localizedStringWithFormat(String(localized: "duplicatesFoundBreakdown", defaultValue: "发现 %lld 张已存在 / %lld 张新文件"), existing, newCount)
    }
    // 选空 toast (3 类)
    static let toastSelectShareFirst = String(localized: "toastSelectShareFirst", defaultValue: "请先选择要分享的图片")
    static let toastSelectRotateFirst = String(localized: "toastSelectRotateFirst", defaultValue: "请先选择要旋转的图片")
    static let toastSelectSpeakFirst = String(localized: "toastSelectSpeakFirst", defaultValue: "请先选择要朗读的图片")
    // rotate toast + undo
    static func toastRotatingProgress(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRotatingProgress", defaultValue: "正在旋转 %lld 张图片..."), count)
    }
    static func toastRotated(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRotated", defaultValue: "已旋转 %lld 张图片"), count)
    }
    static func toastRotationIncomplete(_ succeeded: Int, failed: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRotationIncomplete", defaultValue: "已旋转 %lld 张，%lld 张未完成。请检查文件后重试。"), succeeded, failed)
    }
    static let toastRotationHistoryFailed = String(localized: "toastRotationHistoryFailed", defaultValue: "无法切换旋转版本，历史记录已保留。请确认文件可用后重试。")
    static func toastUndoRotate(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastUndoRotate", defaultValue: "已撤销旋转 %lld 张"), count)
    }
    static func undoRotate(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoRotate", defaultValue: "旋转 %lld 张照片"), count)
    }

}
