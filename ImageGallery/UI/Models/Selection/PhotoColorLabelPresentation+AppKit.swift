//
//  PhotoColorLabelPresentation+AppKit.swift
//  ImageGallery
//
//  色标的 AppKit 呈现：色块颜色、色块绘制与菜单项标题。
//  名称与顺序在 Domain/Selection/PhotoColorLabelPresentation.swift。
//

import AppKit

extension PhotoColorLabelPresentation.Label {
    /// 色标颜色；「无色标」用白色，由 `showsEmptyFill` 决定是否填充。
    var color: NSColor {
        switch value {
        case nil: return .white
        case "red": return .systemRed
        case "orange": return .systemOrange
        case "yellow": return .systemYellow
        case "green": return .systemGreen
        case "blue": return .systemBlue
        case "pink": return .systemPink
        case "purple": return .systemPurple
        default: return .white
        }
    }
}

extension PhotoColorLabelPresentation {
    /// 网格、列表和可点击的色标使用 14 pt，菜单附件使用 12 pt。
    /// `showsEmptyFill: false` 时「无色标」只画空心方框（网格与列表共用），
    /// 填白会在浅色画布上变成一块抢眼的白色小方块。
    static func swatch(
        for value: String?,
        dimension: CGFloat = 12,
        border: NSColor = .separatorColor,
        borderWidth: CGFloat = 1,
        showsEmptyFill: Bool = true
    ) -> NSImage {
        let color = labels.first(where: { $0.value == value })?.color ?? .white
        let image = NSImage(size: NSSize(width: dimension, height: dimension))
        image.lockFocus()
        let fillRect = NSRect(x: 1, y: 1, width: dimension - 2, height: dimension - 2)
        if value != nil || showsEmptyFill {
            color.setFill()
            fillRect.fill()
        }
        border.setStroke()
        let path = NSBezierPath(rect: fillRect.insetBy(dx: borderWidth / 2, dy: borderWidth / 2))
        path.lineWidth = borderWidth
        path.stroke()
        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    /// AppKit 菜单项标题：色块附件 + 两个空格 + 名称。
    static func menuTitle(for value: String?, attachmentSize: CGFloat = 12) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.image = swatch(for: value)
        attachment.bounds = NSRect(x: 0, y: -1, width: attachmentSize, height: attachmentSize)
        let result = NSMutableAttributedString(attachment: attachment)
        result.append(NSAttributedString(string: "  " + name(for: value)))
        return result
    }
}
