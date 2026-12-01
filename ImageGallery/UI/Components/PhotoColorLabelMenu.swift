//
//  PhotoColorLabelMenu.swift
//  ImageGallery
//
//  AppKit 色标菜单：网格单元按钮、网格右键菜单与列表列按钮共用同一份
//  菜单构造，选中状态、色块与切换动作因此不会在三个入口之间漂移。
//

import AppKit

@MainActor
enum PhotoColorLabelMenu {
    static func makeMenu(
        selection: PhotoSelectionColorLabel,
        target: AnyObject,
        action: Selector
    ) -> NSMenu {
        let menu = NSMenu()
        for label in PhotoColorLabelPresentation.labels {
            let item = NSMenuItem(title: label.name, action: action, keyEquivalent: "")
            item.target = target
            item.representedObject = label.value
            item.state = selection == .shared(label.value) ? .on : .off
            item.attributedTitle = PhotoColorLabelPresentation.menuTitle(for: label.value)
            menu.addItem(item)
        }
        return menu
    }
}
