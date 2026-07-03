//
//  SettingsView+Appearance+About+AccentSwatch.swift
//  ImageGallery
//
//  V6.155 拆 3 file (主 file 收口, 29 行):
//    - SettingsView+Appearance+About+AccentSwatch.swift (本 file, 29 行): 头 + import Foundation + import SwiftUI
//      (历史: V6.125.3 抽 AppearanceSettingsView + AboutSettingsView + AccentSwatch 合 1 file 减少 file 数量)
//    - SettingsView+AccentSwatch.swift (V6.155.1, 50 行): struct AccentSwatch
//      - Photos 风格 setting row 组件 (强调色 swatch + 文字 label, VStack 布局)
//    - SettingsView+Appearance.swift (V6.155.2, 106 行): struct AppearanceSettingsView
//      - 外观设置: 主题 (light/dark/auto) + 强调色 (AccentSwatch grid) + 字体大小
//    - SettingsView+About.swift (V6.155.3, 111 行): struct AboutSettingsView
//      - 关于设置: 3 段分组 (Header / Information / Footer) — 跟 macOS Sonoma+ System Settings About 真版一致
//
//  关联字段:
//    - UserSettings (Settings.swift)
//    - AccentColor (Models/AccentColor.swift)
//    - Copy (i18n)
//
//  V6.155 拆 3 file (3 commit 拆法):
//    V6.155.1: 抽 struct AccentSwatch → +AccentSwatch.swift (主 file 248 → 210, -15%)
//    V6.155.2: 抽 struct AppearanceSettingsView → +Appearance.swift (主 file 210 → 117, -45%)
//    V6.155.3: 抽 struct AboutSettingsView → +About.swift (主 file 117 → 29, -75%)
//
//  范式: 纯 struct View 整块抽到独立 file, 跟 V6.144 Copy 范式一致
//    0 业务逻辑改动, 0 调用方变化 (AppearanceSettingsView(settings:) / AboutSettingsView() / AccentSwatch(accent:isSelected:onTap:) 直接 init OK)
//
import Foundation
import SwiftUI
