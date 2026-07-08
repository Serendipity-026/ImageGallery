//
//  Copy+GridAlert.swift
//  ImageGallery
//
//  V6.147.1: 抽 Copy V6.37.9 GridViewModel 状态 + Alert + 选空 toast + 旋转 toast/undo 段 → Copy+GridAlert.swift
//    V6.37.9 子段 1: GridViewModel 配对
//      - gridViewTitleAll (sidebar "全部照片" 段名)
//      - statusCountAndSize / statusFilteredSuffix (StatusBar 状态栏 "X 张 · Y · 已筛选 (X)")
//      - alertDeleteNPhotos (删除确认 alert "X 张图片")
//      - duplicatesFoundBreakdown (重复图 alert "X 张已存在 / Y 张新文件")
//      - 选空 toast 3 类 (share / rotate / speak)
//      - rotate toast 2 func + undoRotate 1 func (旋转反馈)
//    之前在 Copy+Workflow.swift (跟 V6.37.5-8 + V6.37.9 5 子段 同 file, V6.146.4 抽走 V6.37.5-8 后 V6.146.4 主 file 收口, 剩 V6.37.9 126 行 5 子段)
//    抽出理由: GridViewModel 配对的 status/alert/选空/旋转 都是"网格视图层反馈" — 跟 Markup+Speak+Undo (V6.147.2) + Restore+Batch+Export (V6.147.3) 主题归类
//    范式: enum Copy extension (跟 V6.146 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.gridViewTitleAll / Copy.statusXxx / Copy.alertXxx / Copy.toastSelectXxx / Copy.toastRotated / Copy.undoRotate 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - GridViewModel (Models/ViewModel) — gridViewTitleAll / statusXxx / alertXxx 配对
//    - StatusBar (Views/Layout) — statusXxx 配对
//    - ContentViewModel — toastSelectXxx / toastRotated / undoRotate 配对
//

import Foundation

extension Copy {
    static let gridViewTitleAll = String(localized: "gridViewTitleAll", defaultValue: "全部照片")
    // status: "X 张 · Y" (%lld + %@) + " · 已筛选 (X)" suffix
    static func statusCountAndSize(_ count: Int, size: String) -> String {
        String.localizedStringWithFormat(String(localized: "statusCountAndSize", defaultValue: "%lld 张 · %@"), count, size)
    }
    static func statusFilteredSuffix(_ activeCount: Int) -> String {
        String.localizedStringWithFormat(String(localized: "statusFilteredSuffix", defaultValue: " · 已筛选 (%lld)"), activeCount)
    }
    // delete alert: "X 张图片" (%lld)
    static func alertDeleteNPhotos(_ n: Int) -> String {
        String.localizedStringWithFormat(String(localized: "alertDeleteNPhotos", defaultValue: "%lld 张图片"), n)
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
    // V6.401 (P0 修复): 旋转中进度 toast — 大量图旋转时显示, 跟 Photos.app 真版 UX 对齐
    //   < 10 张不显示 (50ms 内完成)
    //   >= 10 张显示 '正在旋转 X 张...', 2s short duration, 结束被结果 toast 替换
    static func toastRotatingProgress(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRotatingProgress", defaultValue: "正在旋转 %lld 张图片..."), count)
    }
    static func toastRotated(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastRotated", defaultValue: "已旋转 %lld 张图片"), count)
    }
    static func toastUndoRotate(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "toastUndoRotate", defaultValue: "已撤销旋转 %lld 张"), count)
    }
    static func undoRotate(_ count: Int) -> String {
        String.localizedStringWithFormat(String(localized: "undoRotate", defaultValue: "旋转 %lld 张照片"), count)
    }

}
