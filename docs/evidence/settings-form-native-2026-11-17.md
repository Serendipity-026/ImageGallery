# 设置页表单骨架原生化改造 · 2026-11-17

## 背景

专项审查（`docs/reviews/ImageGallery-native-experience-v1/`）第一轮发现设置页的
「原生感」短板集中在**自绘表单骨架**：`SettingsPane` / `SettingsGroup` /
`SettingsRow` / `SettingsActionRow` / `SettingsFooterActionRow` 五个组件用自定义
padding / spacing / 字体在模拟 `Form + Section`，并硬编码了一批 pt 值。

用户拍板：**换系统 `Form + Section`**，P1 三细节一并纳入（header 字重对齐系统、
去滑块常驻读数、分段控件自适应宽）。

## 改动清单

| 文件 | 改动 |
|---|---|
| `Scenes/Settings/Views/SettingsView+Components+SettingRow.swift` | 重写：`SettingsPane` = `Form { }.formStyle(.columns)`；新增 `SettingsRow`（基于 `LabeledContent`）；删除 `SettingsGroup` / `SettingsActionRow` / `SettingsFooterActionRow`；保留 `SettingsActionButton` / `SettingsAdvancedVisibilityRow` / `SettingsAvailabilityNotice` |
| `Scenes/Settings/Views/SettingsView+General.swift` | `SettingsGroup` → `Section`；`SettingsFooterActionRow` → `SettingsRow`；外观 segmented 去固定宽 |
| `Scenes/Settings/Views/SettingsView+Library.swift` | 同上（4 个 Section + 1 个 footer 行） |
| `Scenes/Settings/Views/SettingsView+Thumbnail.swift` | 5 个 Section + footer 行；胶片带 segmented 去固定宽；Slider 去常驻读数 |
| `Scenes/Settings/Views/SettingsView+Browser.swift` | 2 个 Section；notice 行去 group padding |
| `Scenes/Settings/Views/SettingsView+Advanced.swift` | 2 处 `SettingsActionRow` → `SettingsRow` |
| `Scenes/Settings/Views/SettingsView+Body.swift` | `SettingsLayoutMetrics` 删 17 个 pt 常量，保留窗口尺寸 5 个 + toast 边距 |
| `UI/DesignTokens/Typography.swift` | 删除不再使用的 `settingsSectionTitle` |
| `ImageGalleryTests/Phase6PresentationPolicyTests.swift` | 2 个布局断言测试 → 1 个窗口尺寸测试 |

## 验证

| 项 | 结果 |
|---|---|
| 契约测试（45 项） | ✅ OK（typography / spacing token 两条无需改动即通过） |
| `run-static-analysis.py` | ✅ PASS |
| `build-for-testing` | ✅ SUCCEEDED（0 error 0 warning） |
| `git diff --check` | ✅ clean |

## 已知限制

- 本机 runner 无法起测试宿主（环境限制），完整单测 / UI 截图需普通终端跑
  `scripts/run-acceptance.sh`。
- 需目视确认：`LabeledContent` 两栏对齐、`Section` header 系统样式、Slider
  `.frame(width: 200)` 观感、`.formStyle(.columns)` 在 740pt 窗口下的整体密度。
