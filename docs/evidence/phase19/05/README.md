# 05 · 设置

2026-12-17 · NP-1906 第 1 批 · [打开对照与交互样稿](index.html) · [返回证据索引](../README.md)

设置独立窗实测 820 × 600 点，四页切换保持尺寸。应用截图为 2×，候选图为 1×。采集副本用 Demo 示例目录替代真实数据路径。最小实窗采集仅将测试副本的初始尺寸设为 720 × 480，使用与正式应用相同的最小高度约束。

## 正式应用实窗

| 场景 | 默认浅色 | 默认深色 | 最小浅色 | 最小深色 |
|---|---|---|---|---|
| 通用 | [820 × 600](05-light-general-actual.png) | [820 × 600](05-dark-general-actual.png) | [720 × 480](05-light-general-compact.png) | [720 × 480](05-dark-general-compact.png) |
| 图库 | [820 × 600](05-light-library-actual.png) | [820 × 600](05-dark-library-actual.png) | [720 × 480](05-light-library-compact.png) | [720 × 480](05-dark-library-compact.png) |
| 查看 | [820 × 600](05-light-viewing-actual.png) | [820 × 600](05-dark-viewing-actual.png) | [720 × 480](05-light-viewing-compact.png) | [720 × 480](05-dark-viewing-compact.png) |
| 浏览器 | [820 × 600](05-light-browser-actual.png) | [820 × 600](05-dark-browser-actual.png) | [720 × 480](05-light-browser-compact.png) | [720 × 480](05-dark-browser-compact.png) |
| 图库恢复区 | [820 × 600](05-light-risk-actual.png) | [820 × 600](05-dark-risk-actual.png) | [720 × 480](05-light-risk-compact.png) | [720 × 480](05-dark-risk-compact.png) |

## 改造前与设计样稿

| 场景 | 浅色改造前 | 浅色候选 | 深色改造前 | 深色候选 |
|---|---|---|---|---|
| 通用 | [应用](05-light-general-before.png) | [样稿](05-light-general-target.png) | [应用](05-dark-general-before.png) | [样稿](05-dark-general-target.png) |
| 图库 | [应用](05-light-library-before.png) | [样稿](05-light-library-target.png) | [应用](05-dark-library-before.png) | [样稿](05-dark-library-target.png) |
| 查看 | [应用](05-light-viewing-before.png) | [样稿](05-light-viewing-target.png) | [应用](05-dark-viewing-before.png) | [样稿](05-dark-viewing-target.png) |
| 浏览器 | [应用](05-light-browser-before.png) | [样稿](05-light-browser-target.png) | [应用](05-dark-browser-before.png) | [样稿](05-dark-browser-target.png) |
| 图库恢复区 | [应用](05-light-risk-before.png) | [样稿](05-light-risk-target.png) | [应用](05-dark-risk-before.png) | [样稿](05-dark-risk-target.png) |

## 样稿与实现取舍

- 改造前图库页滚到底时页名上缘被裁切，默认导入文件夹的操作落到左侧。正式版固定页标题，右侧正文独立滚动。18 点页名、13 点暖棕组名、13 点深墨字段和 12 点次级说明形成层级。
- 说明限制在 28 em 内，长路径自动折行。右列统一 206 点，控件沿右边线排列，字段首行与控件共用 28 点高的对齐区。滑杆旁显示实时数值。常规组间距 20 点，恢复区前留 30 点并添加分隔线。
- 创建备份留在维护区。恢复偏好仅调整设置，使用暖棕。选择备份可能导致图库替换，独立说明校验、退出与替换时机，使用警示色。预览框默认聚焦取消，关闭后焦点回到原按钮。正式应用仍以既有文件选择、校验和确认流程为准。
- 样稿仅演示排版和局部联动。选项及浏览器状态为示例，外观跟随对照页设定。未接入偏好存储、文件操作、扩展安装或真实恢复流程。正式版保留偏好持久化、浏览器检测、诊断和备份校验流程。列表模式下仍可预设网格参数，切回网格生效。

## 正式源码验收 · 2026-12-17

- 直接从工作区构建 Debug 版本。设置分类、控件可用性与展示策略 17 项测试通过，设置操作和窗口隔离 8 项 UI 测试通过。覆盖取消重置、恢复入口位置、健康检查、安装弹窗及连续切页。未对真实图库执行重置或备份恢复。
- 隐藏标题栏额外占用 32 点，已在最小内容高度中扣除。两套测试首次同时操作前台窗口，出现焦点争用与截图串页。串行重跑通过四项采集测试，截图仅采用复测结果。实测两种外观下窗口分别为 820 × 600 和 720 × 480，图库滚动前后标题位置一致，恢复备份按钮完整可见且可点击。
- 实窗沿用 macOS 菜单、开关和应用现有分段选择器。真实路径、浏览器状态、当前偏好与样稿示例可能不同。新增文案已提供简体中文、繁体中文和英文，实窗对照使用简体中文。

## 样稿阶段验证记录

- ig1905 隔离工程的设置分类及控件可用性 9 项单测、四页信息架构和窗口隔离 2 项 UI 测试通过。另有明暗采集各 1 项。初次滚动截图未完整露出恢复按钮，后续滚轮模拟未通过可点击断言。ig1905e 改用可见滚动条定位底部，两项采集复测通过，恢复按钮位于窗口内且可点击，未实际执行恢复。自动隐藏滚动条的环境需复核定位。
- 浏览器两种尺寸 × 两种外观，检查四页值列与首行、宽度、恢复按钮可见性、取消与焦点返回、共享高级开关、网格和列表联动、类型角标及滑杆。焦点为脚本验证，未覆盖真实 Tab 顺序及多语言排版。

## 复跑

从仓库根目录运行，使用 Xcode 和本机 Chrome。复跑最小窗口时另建临时目录，在采集和导出命令末尾均追加 `--compact`，仅选择两个 DesignSettings 用例。历史改造前截图保留。

```sh
work=$(mktemp -d)
study=docs/evidence/phase19/05
python3 "$study/capture.py" "$work/app"
(cd "$work/app" && xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO -derivedDataPath "$work/dd" \
  -resultBundlePath "$work/run.xcresult" -only-testing:ImageGalleryUITests/DesignSettingslight \
  -only-testing:ImageGalleryUITests/DesignSettingsdark -only-testing:ImageGalleryUITests/SettingsWindowIsolationTest \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests \
  -only-testing:ImageGalleryTests/SettingsCategoryTests -only-testing:ImageGalleryTests/SettingsControlAvailabilityTests) &&
xcrun xcresulttool export attachments --path "$work/run.xcresult" --output-path "$work/windows" &&
python3 "$study/export.py" "$work/windows"
python3 "$study/render.py"
python3 -B "$study/check.py"
```
