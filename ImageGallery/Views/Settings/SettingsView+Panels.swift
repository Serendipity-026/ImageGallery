//
//  SettingsView+Panels.swift
//  ImageGallery
//
//  V6.125.3: SettingsView+Panels.swift 收口
//    起点 542 行 (5 个 panel + AccentSwatch), 收口到 16 行 (1 个 safeExternalLink helper + 5 file back-ref)
//
//  V6.119-125: 6 大 ViewModel/View + SettingsView+Panels 拆分总结
//    - ContentViewModel        443 -> 218 (-51%)
//    - GridViewModel           484 -> 100 (-79%)
//    - ImportViewModel         369 ->  69 (-81%)
//    - Settings                428 ->  62 (-86%)
//    - ContentView+BodyModifiers 576 ->  74 (-87%)
//    - ContentView+Body          548 ->  24 (-96%)
//    - SettingsView+Panels       542 ->  16 (-97%)  ← 本次
//    7 大总削减: 3390 -> 563 (-83%), 32 commit
//
//  抽出去的 5 个 struct View (V6.125.1-3 平行 — struct View 抽 file 范式):
//    - SettingsView+General.swift                     GeneralSettingsView     (V3.6.13 通用设置)
//    - SettingsView+Library+Language.swift            LibrarySettingsView + LanguageSettingsView
//    - SettingsView+Appearance+About+AccentSwatch.swift  AppearanceSettingsView + AboutSettingsView + AccentSwatch
//

import SwiftUI
import AppKit
import os  // V6.95.2 (audit C24): Logger.app
import UniformTypeIdentifiers

// MARK: - 安全的 Link (沿用) — 多个 panel 共用的 helper
@ViewBuilder
func safeExternalLink(_ urlString: String, @ViewBuilder label: () -> some View) -> some View {
    if let url = URL(string: urlString) {
        Link(destination: url, label: label)
    } else {
        label()
            .foregroundStyle(.red)
            .accessibilityLabel(Copy.settingsAccessibilityLinkMisconfigured(urlString))
    }
}
