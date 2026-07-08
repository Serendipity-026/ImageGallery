//
//  PopoverItemFactory+Segment.swift
//  ImageGallery
//
//  V6.160.2: 抽 段 3-5 (segment 全部) → 独立 file
//    - 段 3 (makeSegmentRow): segment row 容器 (NSStackView)
//    - 段 4 (makeIconOnlySegmentItem): icon-only segment item (形状/评分, 16pt icon)
//    - 段 5 (applySegmentStyle): 74 行最大段 — apply segment 视觉 (active/inactive + 动画 + bg layer)
//    - 跟 V6.156 / V6.157 范式一致: 纯 enum extension 段抽到独立 file
//    - 主 file 202 → 95 (-107 行, -53%)
//    - 业务 0 改动, .makeSegmentRow / .makeIconOnlySegmentItem / .applySegmentStyle 调用不变
//

import AppKit

extension PopoverItemFactory {
    // MARK: - 3. segment row 容器

    /// V4.42.0: 单行 segment——形状段 3 个 icon-only 按钮
    static func makeSegmentRow() -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = PopoverStyle.segmentGap
        stack.distribution = .fillEqually
        stack.alignment = .centerY
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }

    // MARK: - 4. icon-only segment item（形状/评分）

    /// V4.36.x #1 + V4.68.0 彻底修: icon-only segment item
    ///   - V4.68.0: isBordered = false 完全去掉 bezel
    ///   - V4.69.0: iconTintOverride 参数——评分段 ⭐ 创建时直接传 .systemYellow
    ///   - V5.5: iconSize 参数——形状段 15pt → 22pt 让 aspect ratio 可见
    static func makeIconOnlySegmentItem(
        icon: String,
        isActive: Bool,
        iconTintOverride: NSColor? = nil,
        iconSize: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> NSButton {
        let button = ClosureButton(title: "", action: action)
        // V4.68.0 彻底修: isBordered = false 完全去掉 bezel 渲染
        button.isBordered = false
        button.bezelStyle = .recessed  // 保留 isBordered=false 时无作用，但 hover/active 视觉仍 work
        applySegmentStyle(button, isActive: isActive, text: nil, symbolName: icon, iconTintOverride: iconTintOverride, iconSize: iconSize)
        return button
    }

    // MARK: - 5. apply segment style

    /// V4.41.1 + V4.62.0 + V4.68.0 + V4.69.0 + V4.72.0 + V5.5 精修
    ///   - active: accent bg + 白字/icon
    ///   - inactive: 透明 bg + labelColor icon
    ///   - V4.69.0: paletteColors 链式——评分 ⭐ gold baked
    ///   - V4.72.0: itemFontSize 12pt（item 不是段头）
    ///   - V5.5: iconSize 参数——形状段 15pt → 22pt 让 aspect ratio 可见
    static func applySegmentStyle(
        _ button: NSButton,
        isActive: Bool,
        text: String?,
        symbolName: String? = nil,
        iconTintOverride: NSColor? = nil,
        iconSize: CGFloat? = nil
    ) {
        // 1. 文字：active 白 / inactive labelColor
        if let text = text {
            let color = isActive ? PopoverStyle.activeTextAppKit : PopoverStyle.inactiveTextAppKit
            button.attributedTitle = NSAttributedString(
                string: text,
                attributes: [
                    .foregroundColor: color,
                    .font: NSFont.systemFont(ofSize: PopoverStyle.itemFontSize, weight: .medium)
                ]
            )
        } else {
            button.attributedTitle = NSAttributedString()
        }

        // 2. icon: paletteColors (V4.69.0 评分 gold) + contentTintColor 路径
        if let symbol = symbolName {
            let usePalette = iconTintOverride != nil
            let sizeConfig = NSImage.SymbolConfiguration(
                pointSize: iconSize ?? PopoverStyle.iconFontSize,
                weight: .medium
            )
            let finalConfig: NSImage.SymbolConfiguration
            if usePalette {
                // V6.176.7: 兜底色 — 防御 usePalette=true 但 override 之后被改 nil (不可能在同 sync scope 但 ?? 更稳)
                let palette: [NSColor] = isActive ? [.white] : [iconTintOverride ?? .secondaryLabelColor]
                let paletteConfig = NSImage.SymbolConfiguration(paletteColors: palette)
                // V6.166.34.4: NSImage.SymbolConfiguration.applying 返回 Self (non-optional), 删 ??
            //   之前: applying(...) ?? sizeConfig — Swift 6 strict 报 "Left side of nil coalescing operator '??' has non-optional type"
            //   修: 直接 = (NSImage.SymbolConfiguration.applying 永远返回配置, 不会 nil)
            //   行为兼容: applying 返回的 config 是 sizeConfig + palette 合并, 跟原 ?? sizeConfig 视觉一致
            finalConfig = sizeConfig.applying(paletteConfig)
            } else {
                finalConfig = sizeConfig
            }
            let img = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(finalConfig)
            button.image = img
            // V5.5: scaleProportionallyDown 保 aspect ratio——形状段 22pt 时 rectangle.fill
            //   vs rectangle.portrait.fill 视觉差异可见（之前 15pt 时 5px 差异看不出来）
            button.imageScaling = .scaleProportionallyDown
            button.imagePosition = .imageOnly
            if usePalette {
                button.contentTintColor = nil
            } else {
                let iconColor = isActive ? PopoverStyle.activeTextAppKit : PopoverStyle.inactiveTextAppKit
                button.contentTintColor = iconColor
            }
        } else {
            button.image = nil
        }

        // 3. 背景：V4.68.0 layer 渲染——CALayer 绕过 bezel
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = PopoverStyle.stateTransitionDuration
        button.wantsLayer = true
        button.layer?.backgroundColor = isActive
            ? PopoverStyle.activeBackgroundAppKit.cgColor
            : NSColor.clear.cgColor
        button.layer?.cornerRadius = PopoverStyle.itemCornerRadius
        button.bezelColor = isActive ? PopoverStyle.activeBackgroundAppKit : .clear
        NSAnimationContext.endGrouping()
    }}
