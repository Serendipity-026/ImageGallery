//
//  PhotoColorLabelPresentation.swift
//  ImageGallery
//
//  照片色标的唯一展示源：菜单文案、色块颜色、色块绘制与菜单项标题。
//  网格单元、网格右键菜单、列表列与检查器都从这里取色标定义，避免同一个
//  色标在不同界面出现不同名称、不同尺寸或不同描边。
//

import AppKit

@MainActor
enum PhotoColorLabelPresentation {
    struct Label: Identifiable, Equatable {
        /// `Photo.colorLabel` 持久化的值；`nil` 表示无色标。
        let value: String?
        let name: String
        let color: NSColor

        var id: String { value ?? "none" }
    }

    /// 菜单与检查器的展示顺序：无色标在前，随后是七个色标。
    static let labels: [Label] = [
        Label(value: nil, name: String(localized: "colorLabelNone", defaultValue: "无色标"), color: .white),
        Label(value: "red", name: String(localized: "colorLabelRed", defaultValue: "红色"), color: .systemRed),
        Label(value: "orange", name: String(localized: "colorLabelOrange", defaultValue: "橙色"), color: .systemOrange),
        Label(value: "yellow", name: String(localized: "colorLabelYellow", defaultValue: "黄色"), color: .systemYellow),
        Label(value: "green", name: String(localized: "colorLabelGreen", defaultValue: "绿色"), color: .systemGreen),
        Label(value: "blue", name: String(localized: "colorLabelBlue", defaultValue: "蓝色"), color: .systemBlue),
        Label(value: "pink", name: String(localized: "colorLabelPink", defaultValue: "粉红色"), color: .systemPink),
        Label(value: "purple", name: String(localized: "colorLabelPurple", defaultValue: "紫色"), color: .systemPurple),
    ]

    static func name(for value: String?) -> String {
        labels.first(where: { $0.value == value })?.name ?? labels[0].name
    }

    /// 网格单元里的色块更接近缩略图，使用 14 pt 与 `secondaryLabelColor` 描边；
    /// 菜单和检查器统一用 12 pt 与 `separatorColor`。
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
