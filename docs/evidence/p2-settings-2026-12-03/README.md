# 设置页 P2 实施证据（2026-12-03）

## 范围

本轮只做设置页 P2 三项，不改 P0/P1 已验收的结构：

1. 分组标题字级：分组标题从 13pt semibold 提到 14pt semibold，行标题保持 13pt。
2. 行垂直对齐：有说明文字的行，右侧控件对齐标题首行，而不是浮在标题与说明之间。
3. 浏览器页帮助出口：在页面底部补“使用帮助 / 问题反馈”链接。

## 代码位置

- `ImageGallery/ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:127-130`
  - `SettingsSection` 的 `headerSize`：`@ScaledMetric(relativeTo: .body) private var headerSize: CGFloat = 14`
- `ImageGallery/ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:147-148`
  - header 使用 `.font(.system(size: headerSize, weight: .semibold))`
- `ImageGallery/ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:188`
  - `HStack(alignment: rowAlignment, spacing: Spacing.xl)`
- `ImageGallery/ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:219-221`
  - `description == nil ? .center : .top`
- `ImageGallery/ImageGallery/Scenes/Settings/Views/SettingsView+Browser.swift`
  - 页面末尾调用 `SettingsBrowserHelpLinks()`
  - 新 struct 使用 `Link` 渲染 `SettingsLinks.helpDocs` 与 `SettingsLinks.issueTracker`
  - accessibilityIdentifier：`settingsHelpDocsLink` / `settingsIssueTrackerLink`

## 实拍

设置窗口 820×600，浅色 / 深色分别显式选择外观。

- 通用：`p2-general-light.webp`、`p2-general-dark.webp`
- 查看（顶部）：`p2-viewing-light.webp`、`p2-viewing-dark.webp`
- 查看（底部，查看器/恢复设置）：`p2-viewing-bottom-light.webp`、`p2-viewing-bottom-dark.webp`
- 浏览器（含帮助/反馈链接）：`p2-browser-light.webp`、`p2-browser-dark.webp`

## 实际看到

- 通用页“日常偏好 / 默认行为 / 恢复设置”三组标题比行标题略大一档，页面标题仍独立一级；没有新增分隔线或卡片。
- 查看页“缩略图布局 / 显示元素 / 高级 / 查看器 / 恢复设置”分组标题可读，行标题仍保持原字重。
- “照片圆角”“进入大图时隐藏侧栏”等多行说明行，滑杆/开关与标题首行对齐；单行行（如“显示高级设置”）仍垂直居中。
- 浏览器页底部出现“使用帮助 / 问题反馈”，与正文左缘对齐，使用 link 色和下划线，没有额外按钮底板。
- 浅色下链接颜色为暖棕并带下划线；深色下同样可辨。

## 验证

- 构建：`xcodebuild -project ImageGallery/ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-p2-dd build CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'` → **BUILD SUCCEEDED**，exit 0。
- AX：浏览器页存在两个 AXLink：
  - `settingsHelpDocsLink` → `https://github.com/fighter-99/ImageGalleryXcode#readme`
  - `settingsIssueTrackerLink` → `https://github.com/fighter-99/ImageGalleryXcode/issues`
- 截图时“显示类型角标”开关为关闭，避免额外的“图片也显示类型角标”行干扰对比。

## 对比

P2 前的同页证据：

- 通用：`../p1-settings-2026-12-02/p1-general-{light,dark}.webp`
- 查看：`../p1-settings-2026-12-02/p1-viewing-{light,dark}.webp`、`p1-viewing-bottom-{light,dark}.webp`
- 浏览器：`../p0-settings-2026-12-02/settings-browser-{light,dark}.webp`（本轮未改浏览器页其余布局，只补底部链接）

## 未做 / 限制

- 未改 `Form` / `Section` 结构；仍是手写 `VStack` + `SettingsRow`，另开任务评估。
- 单元测试运行仍被沙箱 PTY 阻断，未取得运行时测试结果；本轮只完成构建、AX 检查与实拍。
- 本轮代码未提交。
