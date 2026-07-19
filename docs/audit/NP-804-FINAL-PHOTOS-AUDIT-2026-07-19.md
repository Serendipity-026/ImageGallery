# NP-804 最终 Photos 对标审查

## 审查范围

- 日期：2026-07-19
- 环境：macOS 26，项目 UI-test 主窗口合同，固定 fixture
- 模式：UX + 可见辅助功能联合审查
- 取证：`/tmp/ImageGallery-NP804-Audit-2.xcresult`
- 固定参照：`PHOTOS-VISUAL-BASELINE-CHECKLIST-2026-07-17.md`

用户目标是在 Library 中高效浏览和管理照片，进入 Viewer 后保持操作连续性，并能在 Settings 中发现主要外观与图库设置。辅助目标是保持可辨认层级、稳定焦点/选中态、足够命中区域，并响应 Increase Contrast 与 Reduce Motion。

## 总体结论

**通过。** 本轮没有发现未解释的 P1/P2 差异。工具栏已形成稳定的 Photos-native 语义分组：同类操作共享 capsule，独立语义保持独立背景，不使用竖线；一级图标统一为 14pt symbol / 16×16 canvas，cluster 命中单元为 32×32，menu indicator 隐藏。

已接受的 P3 差异：

1. Search 的长占位文案在当前宽度下会截断，但放大镜、“搜索照片”主语义和 `⌘F` 入口仍清楚；决策：接受，不为展示完整枚举项扩大 toolbar。
2. Viewer 保留应用侧栏，与 Photos 更沉浸的默认窗口存在程度差异；决策：接受，因为该应用以同窗口 mode 替换保持图库导航连续性，不会覆盖照片或 toolbar。
3. Settings 的单页信息密度高于 Photos；决策：接受，已通过系统 TabView/Form、分类和滚动条控制认知负担，外观入口在首屏。

## 步骤与证据

### 1. Library 默认态 — 健康

![Library 默认态](evidence/NP-804/01-library-default.png)

- 侧栏、标题、网格和 toolbar 层级清楚，图片是主角。
- Search 是独立表面；View、Zoom、Filter/Sort、Favorite/Share/More 按语义分组，Delete 独立。
- 无竖线、无自制外层玻璃、无 toolbar 覆盖内容。

### 2. Library 选中态 — 健康

![Library 选中态](evidence/NP-804/02-library-selection.png)

- 3pt accent 选中边界明确，不用角标重复表达“看过”状态。
- 一级操作启用后仅图标状态变化，背景分组不跳动。
- Increase Contrast 在第 9 步确认了更强的 selection/focus 边界。

### 3. Viewer — 健康

![Viewer](evidence/NP-804/03-viewer.png)

- Back 与右侧按钮共用同一图标和命中规格，不再出现左侧背景风格孤立。
- Zoom 为一组，Share/Favorite 为一组，Rotate、Inspector、More 保持独立；关系稳定且无 menu 三角。
- 照片居中，导航箭头不与 toolbar 或图片主体竞争。

### 4. Viewer + Inspector — 健康

![Viewer Inspector](evidence/NP-804/04-viewer-inspector.png)

- Inspector 从 toolbar 下方开始，不再覆盖 toolbar。
- 分隔边界、关闭按钮、字段层级和截断策略清楚。
- 打开 Inspector 时照片重新居中于剩余画布，没有被面板遮挡。

### 5. Settings — 健康

![Settings](evidence/NP-804/05-settings.png)

- 独立窗口使用系统 TabView/Form 层级，无重复页面大标题。
- “外观”在通用首屏，跟随系统/浅色/深色 segmented 入口可直接发现。
- 表单行、说明文和控件对齐稳定；长路径以截断而不是挤压按钮处理。

### 6. Recently Deleted 空状态 — 健康

![Recently Deleted](evidence/NP-804/06-recently-deleted.png)

- Library 的 Search/Sort/Favorite 没有泄漏到回收站 mode。
- Restore/Delete/Empty 是一个紧密相关的操作组，空状态下禁用态可辨。
- 空状态居中且使用系统背景，没有额外卡片或装饰噪音。

### 7. Aqua — 健康

![Aqua](evidence/NP-804/07-aqua.png)

- 窗口、侧栏、toolbar 和内容层级可辨，无暗色底或自制材质泄漏。
- 禁用图标降低显著性，但仍可识别其轮廓。

### 8. Dark Aqua — 健康

![Dark Aqua](evidence/NP-804/08-dark-aqua.png)

- 无自制浅色表面泄漏，侧栏与主画布层级稳定。
- Search、capsule 边界和禁用图标在深色环境下仍可分辨。

### 9. Increase Contrast — 健康

![Increase Contrast](evidence/NP-804/09-increase-contrast.png)

- 测试确认 AX 状态为 enabled，选中边界加强。
- 文字、toolbar 边界、侧栏选中和照片选中不依赖单一低对比色差。

### 10. Reduce Motion — 健康

![Reduce Motion](evidence/NP-804/10-reduce-motion.png)

- 测试确认 AX 状态为 enabled，共享动画 token 返回 nil。
- Viewer 可在稳定终态捕获，没有中间帧、位移残留或控件跳动。

## 风险与证据边界

- 截图能确认可见层级、对比风险、布局与命中单元结构，不能单独证明完整 VoiceOver 阅读顺序或全量 WCAG 符合性。
- 键盘、最小宽度、toolbar overflow、Inspector 关闭、外观切换和三种语言启动由同轮 XCUITest 的交互断言补充。
- 完整功能与文件安全边界继承 NP-801/NP-803 的全量 866 单元 + 37 UI 回归；NP-804 不重复改变生产行为。
- 本轮固定矩阵 5/5 通过；static gate、i18n、Localization Catalog、bug-scan、release gate 8/8 与 `git diff --check` 通过。

## 建议

1. 保持当前 toolbar 语义分组，不回退为“每个按钮各自一个背景”或“全部共用一个背景”。
2. Search 保持可压缩，不为完整显示所有占位枚举而破坏最小窗口。
3. 将本轮 10 张图作为 NP-805 发布候选的可见基线；任何 toolbar、SplitView 或 Settings 修改都应重跑同一矩阵。
