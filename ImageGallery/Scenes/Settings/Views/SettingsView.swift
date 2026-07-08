//
//  SettingsView.swift
//  ImageGallery
//
//  V6.140 (SettingsView 拆分): 主 file 拆 4 file
//    V6.140.1 → +Types.swift (3 enum + Notification.Name ext, 95 行)
//    V6.140.2 → +Section.swift (SettingsSection struct, 72 行)
//    V6.140.3 → +Body.swift (var body + 2 action handler, 189 行)
//    V6.140.3 → 主 file 收口 — 头注释 + 关联字段
//
//  V6.318: macOS 原生 Settings — TabView + Form(.grouped), 4 categories
//  V6.45: 持久化最后选中 category — 跨 app restart 记忆
//
//  主 file 现在: struct SettingsView 头 (stored property + @State + init + selectedCategory binding) + 1-line body wrapper
//    var body 协议 requirement 1-line { bodyContent }, bodyContent 在 +Body.swift
//

//  关联字段:
//    - 3 enum (SettingsMetrics + SettingsLinks + SettingsCategory) + Notification.Name ext (SettingsView+Types.swift)
//    - SettingsSection struct (SettingsView+Section.swift) — 通用 section 容器
//    - var bodyContent + 2 action handler (SettingsView+Body.swift) — 业务 view 主体
//    - 4 sub-view (General / Library / Thumbnail(Viewing) / Advanced) — TabView 内容
//    - UserSettings (Model) — settings 参数 + lastSettingsCategory 持久化
//

//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - V6.01: 节奏统一常量 (沿用) + V6.92.4: titleSubtitleGap
//   macOS Sonoma+ System Settings 真版 detail 顶部 title 跟 subtitle 间距约 4-6pt (紧凑)

// MARK: - V6.39.0: 主设置视图
struct SettingsView: View {
    let settings: UserSettings

    // V6.45: 持久化最后选中 category — 跨 app restart 记忆
    //   之前 @SceneStorage 只在 scene 生命周期内保留, 关 app 后丢失
    //   现在 UserSettings.lastSettingsCategory 持久化到 UserDefaults
    //   用 @State + custom init 从 settings 读取 (替代 @SceneStorage)
    @State private var selectedCategoryRaw: String

    // V6.241 A.18 hotfix: private → internal (默认) — SettingsView+Body.swift 跨 file 调
    //   V6.169.15 范式续: V6.169.15 当时把 selectedCategory private → internal (L71 selectedCategory) 但漏扫 3 个 @State
    @State var showingResetConfirm = false
    // V6.304: 删 showingEmptyTrashConfirm — 回收站已并到图库, LibrarySettingsView 接管
    //   删 showingShortcutsSheet — 快捷键走 Help menu (KeyboardShortcutsSheet 不在 settings)

    // V6.45: custom init — 用 settings.lastSettingsCategory 初始化 selectedCategoryRaw
    //   替代 @SceneStorage 默认值, 实现跨 app restart 记忆
    init(settings: UserSettings) {
        self.settings = settings
        self._selectedCategoryRaw = State(initialValue: SettingsCategory.normalized(rawValue: settings.lastSettingsCategory).rawValue)
    }

    // V6.86.2: 删 appearanceProgress @State — 之前 V6.51 加的 scale (0.98→1.0) + opacity 入场动画
    //   跟 macOS Sonoma+ System Settings / Photos Preferences 真版入场行为不一致
    //   Apple 系统级 Settings 窗口是系统自动 crossfade (无 scale), 主动写 scale 暴露"非真版"
    //   删 @State + 删 .scaleEffect/.opacity/.onAppear modifier — 走系统自动 crossfade
    // V6.304: 删 showingShortcutsSheet — 快捷键走 Help menu, 不在 settings
    // V6.318: 原生 TabView 负责 tab 焦点与键盘行为, 不再维护自定义 tab 焦点状态。

    // V6.169.15: private -> internal — +Body.swift 6 处 selectedCategory 跨 file 调
    var selectedCategory: Binding<SettingsCategory> {
        Binding(
            get: { SettingsCategory.normalized(rawValue: selectedCategoryRaw) },
            set: {
                selectedCategoryRaw = $0.rawValue
                // V6.45: 持久化到 UserSettings (跨 app restart 记忆)
                settings.lastSettingsCategory = $0.rawValue
            }
        )
    }

    // V6.169.15: var body 协议 requirement 1-line wrapper (V6.140.3 设计) — +Body.swift 提供 bodyContent computed var
    //   +Body.swift 之前是 `var body: some View {` (重复定义 protocol requirement, 编译错), V6.169.15 改名 var bodyContent
    var body: some View { bodyContent }
}
