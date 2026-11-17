//
//  QuickLookTogglePolicy.swift
//  ImageGallery
//
//  空格键是 Quick Look 的开关键：面板可见时同一按键关闭它，否则在选中项上打开。
//  与 Finder / Photos 的 toggle 语义一致，且可脱离 AppKit 单测。
//

/// 空格键对 Quick Look 面板应执行的动作。
nonisolated enum QuickLookToggleAction: Equatable, Sendable {
    case present
    case dismiss
    case ignore
}

nonisolated enum QuickLookTogglePolicy {
    /// - isPanelVisible: 面板当前是否可见
    /// - hasPreviewItems: 本次解析器是否给出了可预览项
    ///
    /// 关闭优先于打开：只要面板可见，空格一律关闭——即使当前选中集已清空，
    /// 用户仍应能用同一个键收起上一组预览。面板不可见时才看有无可预览项，
    /// 无项则忽略（等价于原来的空选中空格无操作）。
    static func action(
        isPanelVisible: Bool,
        hasPreviewItems: Bool
    ) -> QuickLookToggleAction {
        if isPanelVisible { return .dismiss }
        return hasPreviewItems ? .present : .ignore
    }
}
