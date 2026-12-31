# DS-10.4 · 交付核验

2026-12-26 · macOS 27.3.1，Xcode 27.3 (27C47)，8841764f 加工作区改动。12 月 25 日运行 Debug 回归，26 日验证 Release。两轮间应用与测试源码未变化。本轮复用各项实窗附件，窗口尺寸、语言、素材和辅助选项见各项记录。

[主计划 40 项](../../../../plans/master-plan.md#ds21) · [实窗对照](../DS-10.3/compare.html) · [测试摘录](regression.txt) · [检查摘要](checks.txt)

2026-12-27 · [控件反馈复核](../../06/controls/README.md)后更新当前符号清册。519 个文件，312 个调用，434 个来源，142 个名称。三个单选菜单改用系统勾选，checkmark 的显式来源从 18 减到 15。下文交付时的统计保留原值。

2026-12-27 · [跨格式复核](../../06/formats/README.md)合并查看器右键菜单，详情、Finder 和删除各减少一个重复调用。当前清册覆盖 519 个文件、309 个调用、431 个来源、142 个名称。

2026-12-27 · [产品成熟度与最终减法](../../06/simplify/README.md)统一评分菜单，移除重复详情和逐行星标。当前清册覆盖 520 个文件、303 个调用、422 个来源、141 个名称。保留既有符号的基线尺寸。

2026-12-28 · [消息面板](../../06/messages/README.md)共用关闭按钮和状态列。清册覆盖 520 个文件、302 个调用、420 个来源、141 个名称。保留既有符号的基线尺寸。

2026-12-28 · [视频快速预览与播放](../../06/video/README.md)增加后退和前进 10 秒图标。清册覆盖 521 个文件、303 个调用、422 个来源、143 个名称。

2026-12-28 · [视频快捷操作与转场](../../06/video/README.md)补充快捷键面板的播放、跳转、静音和倍速图标。清册覆盖 522 个文件、307 个调用、426 个来源、144 个名称。

2026-12-28 · [音频查看器](../../06/audio/README.md)用文件封面和唱片图形替代查看器中的通用波形符号。清册覆盖 524 个文件、306 个调用、425 个来源、144 个名称。

2026-12-29 · [阅读控制与快捷操作](../../06/reading-controls/README.md)在快捷键面板复用适应窗口图标。清册覆盖 524 个文件、307 个调用、426 个来源、144 个名称。

2026-12-29 · [复杂文档与性能验收](../../06/reading-stress/README.md)增加仅用于 Debug 的压力样本。清册覆盖 525 个文件、307 个调用、426 个来源、144 个名称。

## 交付取舍

| 专项 | 沿用的决策及复核入口 |
|---|---|
| 色彩与材质 | [方案 C](../DS-01.2/README.md)保留中性底色，品牌色与状态色分工。高对比度和减少透明度下按[实窗记录](../DS-01.4/README.md)复测。 |
| 字体 | 保留系统字族与 13 pt 正文。计数使用[等宽数字](../DS-02.3/README.md)，长文本检查截断及完整内容入口。 |
| 间距 | 沿用 8、16、24 pt 节奏，短窗优先保障[弹窗操作区](../DS-03.4/README.md)可达。 |
| 控件 | 主按钮最小高度 28 pt，输入错误就地提示，保留[多选评分与色标](../DS-04.5/README.md)的混合值。 |
| 图标 | 保留[方向和语义](../DS-05.3/README.md)，面板选中、缩放边界与静音分别表达。清册更新见下文。 |
| [边框与层次](../DS-06/README.md) | 按层级保留 6、8、12 pt 圆角，16 pt 留作候选。 |
| [动效与反馈](../DS-07/README.md) | 缩放和切换同步工具栏、计数与提示。返回图库保留定位，减少动态效果时跳过飞行动画。 |
| [密度](../DS-08.3/README.md) | 保留标准档，按场景优化，未增加全局密度偏好。 |
| [文案](../DS-09.4/README.md) | 空状态给出下一步，风险操作说明范围与恢复方式。简中、繁中、英文在 Debug 和 Release 各核对 1338 个键，术语表 85 行覆盖 156 个键。 |
| 展示页 | Debug 保留[基础样本](../DS-10.1/README.md)、[12 组状态](../DS-10.2/README.md)和[28 项对照](../DS-10.3/README.md)。Release 扫描主程序及同目录动态库。 |

## 图标基线

[页面 06](../../06/README.md)同步更新评分按钮的辅助功能描述及源码行号，图标名称与引用数保持不变。

[调用位置](sites.tsv) · [名称来源](sources.tsv) · [名称汇总](symbols.tsv)

与 DS-05.3 相比，扫描文件 513 → 517，调用 310 → 315，来源 432 → 437，名称 140 → 142。基础样本动态复用工具图标，状态矩阵新增 square.on.square，相簿和标签概览各增加一处 xmark.circle 清空搜索，导入失败详情使用 chevron.right 和 chevron.down。新增名称为 square.on.square 和 chevron.down。保留历史清册，后续运行 --check 对照本目录。发生差异时先核对实际动作和辅助功能名称，再决定是否更新基线。

## 回归与复跑

从含 ImageGallery.xcodeproj 的目录运行。完整 ImageGalleryTests 包含 Swift Testing 报告的 166 套、1339 项和 XCTest 21 项。另跑定向 UI 16 项，均无失败。Time Machine 属性检查按已有条件跳过，需签名发布版人工验证。

```bash
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination 'platform=macOS' -parallel-testing-enabled NO \
  -derivedDataPath /tmp/ig-design-next -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryUITests/SelectionControlsUITest \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest/testViewerRatingAndColorRoundTripToGrid \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_batchRenameValidatesInputAndCancels \
  -only-testing:ImageGalleryUITests/Phase6LocalizationSmokeTest \
  -only-testing:ImageGalleryUITests/AsyncFeedbackUITest
DESIGN_GALLERY_DERIVED_DATA=/tmp/ig-ds104-release bash scripts/design_gallery.sh --verify-release
for app in /tmp/ig-design-next/Build/Products/Debug/ImageGallery.app /tmp/ig-ds104-release/Build/Products/Release/ImageGallery.app
do
  python3 scripts/localization-catalog-audit.py --check --app "$app"
  python3 scripts/terminology-audit.py --app "$app"
done
bash scripts/scans/symbol-inventory.sh --check
python3 -m unittest discover -s scripts/tests -v
python3 scripts/run-static-analysis.py
ruby scripts/release-gate.rb
python3 scripts/check_documents.py
python3 scripts/document-status-audit.py
python3 scripts/check-docs-links.py
git diff --check
```

Debug 动态库检出 --design-gallery，Release 未检出展示标记。构建仅见 AppIntents 无依赖时跳过元数据提取的提示。二进制标记检查范围见[构建脚本](../../../../../scripts/design_gallery.sh)。

## 后续验收

NP-1906 继续页面 06 列表与批量整理。窄窗查看尺寸和比例仍需滚动，相邻星级的辅助功能边框最多重叠 2 pt，已有边界点测未覆盖全部误点情形。保留实体触控板捏合、VoiceOver、1× 屏幕和 NP-1912 真实素材全量回归。发布签名与凭据按 NP-805 单独跟进。
