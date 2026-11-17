# 设置页硬编码宽度清零 — 原生感改造续篇

日期：2026-11-17 · 状态：已实现并验证（编译通过） · 未推送远端

## 范围决策

上一轮（3.15）已把设置页自绘表单骨架换成系统 `Form + Section`，删除 17 个骨架常量。
本轮用户拍板：**只清残留的硬编码宽度，不动整体布局形态**。

明确不做的一项：把 `TabView(.automatic)` 改成 `NavigationSplitView + .sidebar`。
理由 —— macOS `Settings` scene 配 `TabView` 是 Apple 官方推荐的标准做法，渲染成顶部
标签栏本身就是原生的；System Settings.app 用侧边栏只是它自己的定制，不代表顶部标签
"不原生"。侧边栏属于产品风格取舍，不是缺陷，因此不列为改造项。

## 改动

| 文件 | 原值 | 新值 |
|---|---|---|
| `SettingsView+Thumbnail.swift` | Slider `.frame(width: 200)` | `.frame(maxWidth: .infinity)` |
| `SettingsView+Library.swift` | 数据路径 `.frame(width: 174)` | `.frame(maxWidth: .infinity, alignment: .leading)` |
| `SettingsView+Library.swift` | 导入路径 `.frame(maxWidth: 160)` | `.frame(maxWidth: .infinity, alignment: .leading)` |
| `SettingsView+Advanced.swift` | 备份/恢复进度条 `.frame(width: 90)` ×2 | `.frame(maxWidth: .infinity)` |
| `SettingsView+Components+SettingRow.swift` | trailing HStack 为 fitting 宽度 | 补 `.frame(maxWidth: .infinity, alignment: .leading)` |

固定项（路径行按钮、百分比文字、取消按钮）补 `.fixedSize()`，防止被弹性邻居挤压。

### 为什么改 `SettingsRow`

`SettingsRow` 的 trailing 原本是 fitting HStack。SwiftUI 中 fitting 容器会把子视图的
`maxWidth: .infinity` 塌缩到最小理想宽度 —— 只改子视图而不改容器，Slider/路径/进度条
不会真正撑开。给外层 HStack 补弹性 frame 后，子视图才能撑满 Form 的控件列。
Toggle/Picker 等固定控件仍是 leading 对齐，视觉位置不变。

## 验证

| 项 | 结果 |
|---|---|
| 契约测试（45 项） | ✅ OK |
| 静态分析 gate | ✅ PASS |
| release-gate（11 项，含 C6 SwiftUI View 复杂度） | ✅ PASS |
| `build-for-testing` | ✅ SUCCEEDED（AppIntents 元数据跳过为既有无关 warning） |
| `git diff --check` | ✅ clean |

## 已知限制

本机 runner 起不了测试宿主，弹性宽度在真实窗口下的观感（Slider 是否撑满控件列、
路径截断点、进度条与按钮的间距）无法在无 GUI 环境目视确认。需在普通终端跑
`scripts/run-acceptance.sh`，重点截图检查设置页「查看 / 图库」两类的滑块与路径行。
