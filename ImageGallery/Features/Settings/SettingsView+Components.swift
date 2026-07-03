//
//  SettingsView+Components.swift
//  ImageGallery
//
//  SettingsView 通用组件 — V6.151 拆 6 file (本 file 收口到容器)
//    V3.5.x 起点: settings 通用组件 (PhotosSettingRow / PhotosRadioOption / PhotosCheckbox / PhotosSettingRadios / CategoryTabBar)
//    截图1.png 视觉规范:
//      - 顶层 group label: 16pt semibold (Photos iCloud page "iCloud 照片")
//      - 描述: 11pt secondary, indent 跟 group label 起点对齐
//      - radio 选项: 圆圈 + label, **indented +32pt** from group
//      - radio 描述: 11pt secondary, indent 跟 radio 对齐
//    PhotosSettingRow — 单个 setting row (title + desc + trailing control)
//      替代之前 "label 80pt 固定列宽 + Picker" 模式
//    PhotosRadioGroup — radio 选项容器 (用于 hierarchical settings)
//
//    V6.151 拆 6 file (本 commit 收口):
//      - SettingsView+Components.swift (本 file, ~30 行): 头 + 关联字段 + import
//      - SettingsView+Components+SettingRow.swift (V6.151.1, 56 行): PhotosSettingRow (单行设置 title+description+trailing)
//      - SettingsView+Components+Radio.swift (V6.151.2, 80 行): PhotosRadioOption (单 radio 选项)
//      - SettingsView+Components+Checkbox.swift (V6.151.3, 68 行): PhotosCheckbox (Photos 风格 checkbox)
//      - SettingsView+Components+SettingRadios.swift (V6.151.4, 72 行): PhotosSettingRadios (VStack 多 radio 选项)
//      - SettingsView+Components+TabBar.swift (V6.151.5, ~55 行): CategoryTabBar (顶部 Picker(.segmented) tab 切换)
//
//  5 struct 主题归类:
//    - SettingRow (V6.151.1): 单行设置 (title + description + trailing control)
//    - Radio (V6.151.2): 单 radio 选项 (圆圈 + label + description + trailing)
//    - Checkbox (V6.151.3): Photos 风格 checkbox (checkmark.square.fill / square)
//    - SettingRadios (V6.151.4): VStack 多 radio 选项 (title + description + 子 radios)
//    - TabBar (V6.151.5): 顶部 segmented tab (7 category 切换)
//
//  范式: struct View 跨 file 抽 (跟 V6.149 EmptyStateView 范式一致) — struct 抽出含整个 struct { ... } 块
//  0 业务逻辑改动, 5 struct 全部 internal 跨 file 可见
//
//  关联字段:
//    - 5 个 +Components+*.swift file 的 struct 全部 internal, 跨 file 直接访问 OK
//

import SwiftUI
import AppKit
