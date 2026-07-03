//
//  OptionListPopoverController+ItemView.swift
//  ImageGallery
//
//  V6.158.1: 抽 private final class OptionItemView<T> → 独立 file
//    - 内部 generic NSView subclass 存 item (NSView.tag 是 readonly)
//    - V5.80 加 selectionBackgroundLayer 引用 + layout override
//    - V5.97 加 iconView/labelView/checkmarkView 引用 (refreshSelectionVisuals 用)
//    - 跟 V6.156 / V6.157 范式一致: 顶层类型整块抽到独立 file
//    - 主 file 262 → 237 (-25 行, -10%)
//    - 业务 0 改动, internal (跟主 class 同 file access) OptionItemView 不变
//

import AppKit

/// V5.77: 内部 generic NSView subclass 存 item (NSView.tag 是 readonly)
/// V5.80: 加 selectionBackgroundLayer 引用 + layout override 更新 bg frame
/// V5.97: 加 iconView/labelView/checkmarkView 引用——refreshSelectionVisuals() 需更新视觉
///   之前 makeOptionItem 里这些是 let 局部变量, handleItemClick 改 currentItem 后没人通知重绘
final class OptionItemView<T: OptionListItem>: NSView {  // V6.169.12: internal — +Lifecycle / +Testing 跨 file 引用  // access-scan: ignore nsobject_mainactor_missing AppKit NSView 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效 (V6.199.5)
    let item: T
    /// V5.80: 选中背景层 (6% accent bg) 引用——在 layout() 时更新 frame
    var selectionBackgroundLayer: CALayer?
    /// V5.97: 视觉引用——让 refreshSelectionVisuals() 能即时切换 4 个视觉 (bg/icon/label/checkmark)
    var iconView: NSImageView?
    var labelView: NSTextField?
    var checkmarkView: NSTextField?

    init(item: T) {
        self.item = item
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError("not implemented") }

    /// V5.80: layout 时更新 bg layer frame——inset 2pt 边距 + 4pt 圆角
    override func layout() {
        super.layout()
        selectionBackgroundLayer?.frame = bounds.insetBy(dx: 2, dy: 2)
    }
}
