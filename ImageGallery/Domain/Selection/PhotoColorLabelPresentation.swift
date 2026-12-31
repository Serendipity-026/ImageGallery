//
//  PhotoColorLabelPresentation.swift
//  ImageGallery
//
//  照片色标的唯一展示源：菜单文案、名称与顺序。
//  色块颜色、色块绘制与菜单项标题留在 UI 层
//  （UI/Models/Selection/PhotoColorLabelPresentation+AppKit.swift），
//  避免 Domain import AppKit。
//

import Foundation

@MainActor
enum PhotoColorLabelPresentation {
    struct Label: Identifiable, Equatable {
        /// `Photo.colorLabel` 持久化的值；`nil` 表示无色标。
        let value: String?
        let name: String

        var id: String { value ?? "none" }
    }

    /// 菜单与检查器的展示顺序：无色标在前，随后是七个色标。
    static let labels: [Label] = [
        Label(value: nil, name: String(localized: "colorLabelNone", defaultValue: "无色标")),
        Label(value: "red", name: String(localized: "colorLabelRed", defaultValue: "红色")),
        Label(value: "orange", name: String(localized: "colorLabelOrange", defaultValue: "橙色")),
        Label(value: "yellow", name: String(localized: "colorLabelYellow", defaultValue: "黄色")),
        Label(value: "green", name: String(localized: "colorLabelGreen", defaultValue: "绿色")),
        Label(value: "blue", name: String(localized: "colorLabelBlue", defaultValue: "蓝色")),
        Label(value: "pink", name: String(localized: "colorLabelPink", defaultValue: "粉红色")),
        Label(value: "purple", name: String(localized: "colorLabelPurple", defaultValue: "紫色")),
    ]

    static func name(for value: String?) -> String {
        labels.first(where: { $0.value == value })?.name ?? labels[0].name
    }
}
