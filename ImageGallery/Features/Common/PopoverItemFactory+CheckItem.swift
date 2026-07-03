//
//  PopoverItemFactory+CheckItem.swift
//  ImageGallery
//
//  V6.160.1: 抽 段 1-2 (checkbox item + 1 列 list) → 独立 file
//    - 段 1 (makeCheckItem): V4.36.x #5 + V4.58.0 checkbox item
//      统一 labelColor + cell.lineBreakMode = .byTruncatingMiddle 长名截断
//    - 段 2 (makeOneColumnCheckList): V4.63.0 1 列 checkbox 列表容器
//      distribution = .fill + spacing 2pt 紧凑 + 通用 generic (T: AnyObject, Button: NSButton)
//    - 跟 V6.156 / V6.157 / V6.158 范式一致: 纯 enum extension 段抽到独立 file
//    - 主 file 245 → 203 (-42 行, -17%)
//    - 业务 0 改动, 引用方 .makeCheckItem / .makeOneColumnCheckList 不变
//

import AppKit

extension PopoverItemFactory {
    // MARK: - 1. checkbox + label item

    /// V4.36.x #5 + V4.58.0: checkbox item
    ///   - 统一文字颜色 labelColor（不随 state 变）
    ///   - V4.58.0: cell.lineBreakMode = .byTruncatingMiddle 长名截断
    static func makeCheckItem(
        label: String,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> NSButton {
        let button = ClosureButton(title: label, action: action)
        button.setButtonType(.switch)
        button.state = isOn ? .on : .off
        button.isBordered = false
        // 统一文字颜色（不随 state 变）
        button.contentTintColor = .labelColor
        // V4.58.0: 中间省略号截断（macOS Photos 风格——长文件夹名截中间"旅行照..."）
        button.cell?.lineBreakMode = .byTruncatingMiddle
        button.cell?.truncatesLastVisibleLine = true
        return button
    }

    // MARK: - 2. 1 列 checkbox list 容器

    /// V4.63.0: 1 列 checkbox 列表
    ///   - distribution = .fill 子 view 撑满 VStack 宽度
    ///   - spacing 2pt 1 列时 row 间距紧凑
    static func makeOneColumnCheckList<T: AnyObject, Button: NSButton>(
        items: [T],
        itemBuilder: (T) -> Button
    ) -> NSView {
        let vStack = NSStackView()
        vStack.orientation = .vertical
        vStack.alignment = .leading
        vStack.distribution = .fill  // V4.63.0: 子 view 撑满 VStack 宽度
        vStack.spacing = 2  // V4.63.0: 1 列时 row 间距 2pt 紧凑
        vStack.translatesAutoresizingMaskIntoConstraints = false
        for item in items {
            vStack.addArrangedSubview(itemBuilder(item))
        }
        return vStack
    }}
