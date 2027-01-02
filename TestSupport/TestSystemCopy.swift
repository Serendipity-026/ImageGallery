//
//  TestSystemCopy.swift
//  ImageGallery
//
//  Expected titles for macOS-provided menus and controls. AppKit localizes
//  these from the process language, not from Localizable.xcstrings, so they
//  live here as a small explicit table instead of in the generated catalogue.
//

import Foundation

enum TestSystemCopy: String, CaseIterable, Sendable {
    case fileMenu
    case settingsMenuItem
    case windowMenu
    case servicesMenuItem
    case copyMenuItem
    case moreToolbarItems

    /// Title in the active test language.
    var text: String { text(in: TestLanguage.active) }

    func text(in language: TestLanguage) -> String {
        switch self {
        case .fileMenu:
            switch language {
            case .zhHans: return "文件"
            case .zhHant: return "檔案"
            case .en: return "File"
            }
        case .settingsMenuItem:
            switch language {
            case .zhHans: return "设置…"
            case .zhHant: return "設定…"
            case .en: return "Settings…"
            }
        case .windowMenu:
            switch language {
            case .zhHans: return "窗口"
            case .zhHant: return "視窗"
            case .en: return "Window"
            }
        case .servicesMenuItem:
            switch language {
            case .zhHans: return "服务"
            case .zhHant: return "服務"
            case .en: return "Services"
            }
        case .copyMenuItem:
            switch language {
            case .zhHans: return "拷贝"
            case .zhHant: return "拷貝"
            case .en: return "Copy"
            }
        case .moreToolbarItems:
            switch language {
            case .zhHans: return "更多工具栏项"
            case .zhHant: return "更多工具列項目"
            case .en: return "More Toolbar Items"
            }
        }
    }
}
