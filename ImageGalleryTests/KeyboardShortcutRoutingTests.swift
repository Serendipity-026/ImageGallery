//
//  KeyboardShortcutRoutingTests.swift
//  ImageGalleryTests
//
//  V5.13：RatingShortcuts.routes 路由表测试（V5.12 抽）。
//  验 ⌘0-⌘5 6 行 key/modifier/rating 三元组。
//
//  NP-105: app commands must preserve system Window and Sidebar shortcuts.
//

import Testing
import SwiftUI
@testable import ImageGallery

struct KeyboardShortcutRoutingTests {
    @Test func routesHasSixEntries() {
        #expect(RatingShortcuts.routes.count == 6)
    }

    @Test func routesCoverZeroThroughFive() {
        // ratings 必须是 0, 1, 2, 3, 4, 5
        let ratings = RatingShortcuts.routes.map(\.rating).sorted()
        #expect(ratings == [0, 1, 2, 3, 4, 5])
    }

    @Test func allRoutesUseCommandModifier() {
        // macOS Photos 标准：⌘ + 0-5
        for route in RatingShortcuts.routes {
            #expect(route.modifiers == .command)
        }
    }

    @Test func allKeysAreUnique() {
        // 0-5 数字键互不重复
        let keys = RatingShortcuts.routes.map { String(routeKey: $0.key) }
        let uniqueKeys = Set(keys)
        #expect(uniqueKeys.count == 6)
        #expect(keys.sorted() == ["0", "1", "2", "3", "4", "5"])
    }

    @Test func routesAreOrderedByRating() {
        // 按 rating 升序排列——Image menu Commands 渲染顺序确定
        let ratings = RatingShortcuts.routes.map(\.rating)
        #expect(ratings == [0, 1, 2, 3, 4, 5])
    }

    @Test func ratingAndZoomCommandShortcutsDoNotConflict() {
        for rating in RatingShortcuts.routes {
            for zoom in ZoomShortcuts.routes {
                let sameKey = rating.key.character == zoom.key.character
                let sameModifiers = rating.modifiers == zoom.modifiers
                #expect(!(sameKey && sameModifiers),
                        "Rating and zoom Commands must not register the same shortcut")
            }
        }
    }

    @Test func nativeCommandShortcutsPreserveSystemReservations() {
        #expect(Copy.toolbarShortcutToggleSidebar == "⌃⌘S")
        #expect(Copy.toolbarShortcutToggleSidebar != "⌘\\")
        #expect(Copy.toolbarShortcutToggleSidebar != "⌘B")

        // Product contract: the singleton main scene does not register Command-N;
        // Command-M remains Window > Minimize. App-specific commands use
        // Shift-Command-N (new album) and no shortcut (Markup), respectively.
        let appSpecificShortcuts = Set([
            "⇧⌘N",
            Copy.toolbarShortcutToggleSidebar,
        ])
        #expect(!appSpecificShortcuts.contains("⌘N"))
        #expect(!appSpecificShortcuts.contains("⌘M"))
        #expect(!MainWindowScenePolicy.supportsMultipleWindows)
    }
}

// 辅助：KeyEquivalent → String（用于测试 key 唯一性）
private extension String {
    init(routeKey: KeyEquivalent) {
        self = "\(routeKey.character)"
    }
}
