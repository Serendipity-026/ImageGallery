//
//  SettingsCategoryTests.swift
//  ImageGalleryTests
//
//  V5.58-2: SettingsCategory enum 单元测试
//  V6.39.0: 更新 — 5 → 7 cases (新增 trash/language/shortcuts, accent 移除搬到 appearance 内)
//  V6.90.0: 更新 — 7 → 5 cases (合并 .trash 到 .library, .shortcuts 到 .general)
//  V6.166.5: 更新 — 5 → 5 cases 但 case 名重命名
//    旧: general / appearance / library / language / about
//    新: general / library / `import` / thumbnail / advanced (V6.300 重构, 跟功能 1-1 映射)
//  V6.318: 5 → 4 cases — import 并入 library, thumbnail 改为 viewing
//  浏览器扩展设置: 3 → 4 cases — 新增 .browser (Safari 扩展状态 + Chromium 加载入口)
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
struct SettingsCategoryTests {

    @Test func allCases_containsFiveCases() {
        #expect(SettingsCategory.allCases.count == 5)
    }

    @Test func allCases_includesAllExpectedCategories() {
        #expect(SettingsCategory.allCases.contains(.general))
        #expect(SettingsCategory.allCases.contains(.library))
        #expect(SettingsCategory.allCases.contains(.viewing))
        #expect(SettingsCategory.allCases.contains(.browser))
        #expect(SettingsCategory.allCases.map(\.rawValue).contains("intelligence"))
    }

    @Test func browser_isLastCase() {
        #expect(SettingsCategory.allCases.last == .browser)
    }

    @Test func title_returnsChineseLabel() {
        #expect(SettingsCategory.general.title == TestCopy.string("settingsCategoryGeneral"))
        #expect(SettingsCategory.library.title == TestCopy.string("settingsCategoryLibrary"))
        #expect(SettingsCategory.viewing.title == TestCopy.string("settingsCategoryViewing"))
        #expect(SettingsCategory.browser.title == TestCopy.string("settingsCategoryBrowser"))
    }

    @Test func normalized_mapsRemovedCategoriesToMergedDestinations() {
        #expect(SettingsCategory.normalized(rawValue: "import") == .library)
        #expect(SettingsCategory.normalized(rawValue: "thumbnail") == .viewing)
        #expect(SettingsCategory.normalized(rawValue: "advanced") == .library)
        #expect(SettingsCategory.normalized(rawValue: "unknown") == .general)
    }

    @Test func icon_returnsNonEmptySFSymbolName() {
        for category in SettingsCategory.allCases {
            #expect(!category.icon.isEmpty, "\(category) 的 icon 应非空")
            #expect(category.icon.allSatisfy { $0.isLetter || $0 == "." || $0.isNumber },
                    "\(category) 的 icon '\(category.icon)' 应是 SF Symbol 字符")
        }
    }

    @Test func rawValue_isUniqueIdentifier() {
        let rawValues = SettingsCategory.allCases.map { $0.rawValue }
        let uniqueCount = Set(rawValues).count
        #expect(rawValues.count == uniqueCount, "rawValue 应唯一, 实际: \(rawValues)")
    }

    @Test func id_matchesRawValue() {
        for category in SettingsCategory.allCases {
            #expect(category.id == category.rawValue)
        }
    }
}
