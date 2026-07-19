# ImageGallery macOS Photos 原生化优化执行计划

> 状态：Active
> 建立日期：2026-07-15
> 最近同步：2026-07-19
> 审计基线：2026-07-15 本机 Photos 对标、源码审计、完整构建、单元测试与 UI 测试
> 适用范围：从当前工作树继续推进 ImageGallery 的可靠性、macOS 原生交互与 Photos 风格收敛
> 计划权威：**本文件是后续任务领取、状态判断、验收和排序的唯一主计划（Source of Truth）**

若 `HANDOFF.md`、`docs/ROADMAP.md`、历史对话、提交说明或本文件的历史记录与当前状态表/执行入口不一致，以本文件第 4 节状态表和第 8 节执行入口为准。其他文档只提供上下文，不得单独改变任务状态或后续顺序。

## 1. 目标与完成标准

本计划的目标不是逐像素复制 Photos，而是在保留 ImageGallery 文件管理能力的前提下，使窗口、命令、工具栏、侧栏、网格、查看器、设置和辅助功能遵守 macOS 的系统行为，并消除本轮审计确认的功能缺陷。

计划完成时必须同时满足：

1. Debug 与 Release 构建成功，无新增编译警告。
2. `ImageGalleryTests` 全部通过，无进程崩溃、非预期跳过和 flaky 重跑依赖。
3. `ImageGalleryUITests` 全部通过，且新增的原生交互回归用例通过。
4. 所有 P1 审计项关闭；P2 项关闭或有明确的延期依据。
5. 图库与查看器使用不同的上下文工具栏，窗口生命周期符合 macOS 习惯。
6. 英文、简体中文、繁体中文 smoke test 不出现混合语言。
7. VoiceOver/Accessibility Inspector 能正确识别照片选择状态、侧栏展开状态和主要动作。
8. 10k/50k 图库的性能结论来自 Release + Instruments，不以单元测试或主观感受代替。
9. 不破坏托管原图、恢复日志、staging、SwiftData store 或用户现有未提交工作。

## 2. 当前基线

| 项目 | 2026-07-15 基线 | 目标 |
|---|---:|---:|
| Debug 构建 | 通过 | 持续通过 |
| 单元测试 | 829 通过 / 1 跳过 / 1 崩溃 | 全部通过 |
| UI 测试 | 11 通过 / 2 失败 | 全部通过 |
| `⌘F` | 搜索框不聚焦 | 聚焦并可直接输入 |
| 查看器工具栏 | 仍为图库工具栏 | 切换为查看器上下文工具栏 |
| 缩略图尺寸 | 70/96/100 三套下限 | 单一策略 |
| 缩略图布局设置 | 部分选项无效 | 设置、状态、渲染一致 |
| 主窗口恢复 | 禁用并删除系统状态 | 使用系统恢复机制 |
| 关闭最后窗口 | 退出 App | App 保持运行，可重新打开窗口 |
| 多语言 | 菜单/界面存在混用 | 三种语言 smoke 通过 |
| 大图库性能 | 未用真实数据证明 | 10k/50k Release trace |

## 3. 执行规则

后续任务必须遵守以下规则：

1. 严格按阶段 Gate 推进；前一阶段未通过，不开始依赖它的后续阶段。
2. 每次只领取一个最小任务编号；不得用“顺手整理”扩大修改范围。
3. 开始前检查 `git status`，保留用户现有修改；禁止 reset、checkout 覆盖或清理恢复文件。
4. 实现前先补最小失败测试或明确记录实机复现步骤。
5. 每个任务完成后执行其规定的定向测试；每个阶段完成后执行完整构建与测试。
6. 视觉问题必须同时经过代码检查和实机检查，不能只凭 snapshot 或单元测试关闭。
7. 性能问题必须先采样再改造；没有 Instruments 证据时不进行分页或缓存架构重写。
8. 涉及 SwiftData schema、文件移动、删除、恢复和迁移时，数据安全优先于 UI 进度。
9. 每完成一个任务，在本文件的状态表中记录状态、验证证据和对应提交。
10. 如果实现暴露新的 P0/P1 数据风险，立即暂停当前视觉阶段，将风险插入 Phase 0。
11. 每次开始后续工作前必须先读取本文件第 4 节和第 8 节，只领取其中明确标记为当前任务的编号。
12. 用户在执行中提出的补充反馈，默认归入当前任务或其子编号；若反馈改变范围、优先级或验收标准，必须先同步本文件再继续实现。
13. `HANDOFF.md` 必须服从本计划；交接文档可以摘要当前状态，但不能成为另一个独立任务列表。
14. 第 7 节是按时间追加的证据日志。其中每行的“下一步”只代表当时判断，不作为当前任务路由；当前路由只看第 8 节。

状态仅使用：`Pending`、`In Progress`、`Blocked`、`Done`。

### 3.1 主计划同步协议

每个任务按以下顺序推进，任何新交接也必须沿用：

1. **领取**：从第 8 节读取唯一当前任务，并核对第 4 节对应状态和验收标准。
2. **定义**：把新增发现写入该任务的交付物/验收标准；只有范围实质独立时才新增子编号。
3. **实施**：保持一次一个最小任务，代码和文档使用同一个 NP 编号。
4. **验证**：记录 build、unit、UI、实机视觉、AX、静态检查中与任务风险相称的证据。
5. **同步**：同一轮同时更新第 4 节状态、第 7 节证据日志和第 8 节执行入口；不得只更新 `HANDOFF.md`。
6. **流转**：全部 gate 通过才标记 `Done` 并领取下一项；环境问题只阻塞无法验证的 gate，不得伪装为功能失败或提前关闭。

当前同步快照：

| 项目 | 当前值 |
|---|---|
| 主计划 | 本文件 |
| 当前任务 | NP-901 图库备份、恢复与迁移 |
| 当前状态 | Pending / Ready；NP-902.1 已完成并通过交互闭环回归 |
| 当前交付目标 | 交付自描述、版本化、可校验的图库备份包，以及失败不破坏当前图库的恢复闭环 |
| 完成后的下一任务 | NP-902.2 |
| 后续阶段顺序 | NP-901 → NP-902.2 → NP-903 → NP-904 → NP-905 → NP-805 |

## 4. 分阶段执行计划

### Phase 0：恢复可信的发布门禁

目标：先让构建与测试结果可信，避免后续 UI 调整建立在不稳定基线上。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-001 | 修复完整单测的 SwiftData/Core Spotlight `SIGABRT` | 明确崩溃根因；测试容器/Spotlight 生命周期隔离 | 完整单测连续运行 3 次无崩溃 | Done |
| NP-002 | 修复照片 cell 的 AX 节点重复或 UI helper 误计数 | 一个照片只暴露一个稳定可交互 cell；测试按明确元素类型计数 | Import、Undo UI 测试通过；确认不是重复入库 | Done |
| NP-003 | 补齐当前审计缺失的失败回归 | `⌘F`、查看器工具栏、缩略图模式、窗口生命周期的失败测试 | 新用例在修复前能失败、修复后通过 | Done |
| NP-004 | 修复失效的静态扫描入口 | i18n/access/private API 扫描覆盖当前目录；区分 gate 与 advisory | 故意注入样例时 gate 能失败；正常仓库通过 | Done |

Phase 0 Gate：

- Debug 构建通过。
- 单元测试连续 3 次全绿。
- UI 测试全绿。
- 测试只使用隔离 store、PhotoStorage 和 UserDefaults，不触碰默认图库。

### Phase 1：统一窗口模式、命令与工具栏架构

目标：先解决“不像 macOS”的结构性根因，再调整细节样式。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-101 | 建立单一 `MainWindowMode`/presentation mode | 图库、查看器、回收站等窗口状态有明确枚举与派生配置 | 内容、标题、工具栏均由同一 mode 驱动 | Done |
| NP-102 | 拆分上下文工具栏 | `LibraryToolbar`、`ViewerToolbar`，必要时 `RecycleBinToolbar` | 进入查看器后不再出现网格、筛选、排序控件 | Done |
| NP-103 | 统一 focused actions 与 Commands | 删除根视图隐藏 Button 快捷键；菜单、工具栏、键盘走同一 action | 文本输入不被全局快捷键误截获 | Done |
| NP-104 | 修复搜索 first responder | AppKit 搜索框支持 focus binding/first responder | `⌘F` 后可直接输入；Escape 行为符合约定 | Done |
| NP-105 | 清理快捷键冲突 | 释放 `⌘M`；明确 `⌘N`；使用标准侧栏快捷键；保留 Services | Window 菜单、最小化、Services、文本编辑行为正常 | Done |
| NP-106 | 修复“打开最近使用”语义 | 最近项目在 App 内打开/定位；Finder 显示使用独立命令 | 菜单名称与结果一致 | Done |

Phase 1 Gate：

- 图库和查看器工具栏录屏/截图对标通过。
- 菜单、工具栏、快捷键调用相同业务 action。
- `⌘F`、`⌘M`、`⌘N`、复制、撤销、Services 回归通过。
- 窄窗口下工具栏可自适应或进入 overflow，不发生严重挤压。

### Phase 2：恢复原生窗口生命周期

目标：停止与 AppKit 状态恢复机制对抗。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-201 | 移除生产环境 saved state 删除逻辑 | 删除仅用于规避历史问题的生产启动清理；UI test 保留隔离参数 | 正常启动不删除系统保存状态 | Done |
| NP-202 | 启用主窗口 restoration | 恢复窗口 frame、侧栏可见性与合理导航状态 | 退出重启后窗口位置/尺寸符合系统行为 | Done |
| NP-203 | 修复关闭最后窗口行为 | 关闭窗口不退出 App；Dock/Window 菜单可重新打开 | 与 Photos/Finder 类 App 行为一致 | Done |
| NP-204 | 明确单窗口策略 | 若当前只支持单窗口，禁止产生多个共享状态主窗口；保留未来扩展点 | 菜单和 scene 行为无冲突 | Done |
| NP-205 | 隔离 Settings 窗口配置 | Settings 不被主窗口 frame delegate、状态键或命令误处理 | 同时打开主窗口与设置时行为稳定 | Done |

Phase 2 Gate：

- 关闭、重新打开、退出、重启、全屏、双屏移动实机回归通过。
- Settings 与主窗口同时存在时 frame/restoration 不串扰。
- UI 测试仍通过且继续使用 `ApplePersistenceIgnoreState`。

### Phase 3：统一缩略图与显示模式

目标：让设置值、工具栏值、持久化值和实际布局完全一致。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-301 | 建立 `ThumbnailSizingPolicy` | 唯一 min/max/step/preset/clamp 定义 | 不再出现 70/96/100 三套规则 | Done |
| NP-302 | 合并 view mode 与 layout mode 状态 | 明确网格、列表、时间线、裁切/适配的状态边界 | 设置修改立即反映在主窗口，重启后保持 | Done |
| NP-303 | 实现或移除无效设置选项 | “列表”等选项必须切换真实视图；不支持的选项不展示 | 设置中不存在 no-op 控件 | Done |
| NP-304 | 增加设置迁移与边界测试 | 旧 70pt 等历史值被安全规范化 | 升级不会跳变到不可解释的尺寸 | Done |
| NP-305 | 删除未使用的旧网格路径 | 移除或退出 target 的 `PhotosLibraryGrid` | 静态扫描和测试只覆盖生产网格 | Done |
| NP-306 | 统一照片内容与 cell 交互几何 | 选中框、照片圆角与徽章共用 aspect-fit 真实图片 frame | 横图、竖图、方图视觉边界贴合照片，cell 命中与 AX 区域不变 | Done |
| NP-307 | 侧边栏 resize 下的网格连续缩放 | 窗口级列数状态与 SwiftUI 实时 viewport 宽度输入 | 拖动/显隐侧边栏时保持列数并缩放 cell，只在低于最小宽度时减列 | Done |
| NP-308 | 消除工具栏缩放的同列数空操作 | 将用户缩放意图与窗口 resize 分路，工具栏与 Commands 共用网格缩放路由 | 四列等临界布局下，每次启用的放大/缩小都立即改变一列及实际 cell 尺寸 | Done |
| NP-309 | 修复最小缩略图档侧栏显隐换列 | 分离窗口级目标列数与极窄 viewport 的临时有效列数，并将 70pt 偏好下限与 resize 安全下限解耦 | 70pt 档侧栏显隐保持列数并缩放 cell；极窄窗口临时减列且恢复宽度后回到目标列数 | Done |
| NP-309.1 | 侧边栏显隐的全档位列数不变式 | 将目标列数、当前有效列数和紧急减列阈值定义为独立概念；按主内容最小宽度与侧边栏最大宽度校准 resize-only 下限；五档统一回归 | 50/70/110/200/240pt 档在侧边栏最小、默认、最大宽度显隐中都不换列；极窄 viewport 只改有效列数不改目标列数，宽度恢复后回到目标 | Done |
| NP-310 | 建立主内容区最小可用尺寸 | 由 split-view detail 内容约束驱动原生窗口最小尺寸 | 侧栏显隐两种状态下窗口均无法缩到缩略图区不可见，模式切换不改变约束 | Done |
| NP-311 | 收敛缩略图为 50–240pt 五档 | 唯一策略、设置、工具栏、迁移和布局统一使用 50/70/110/200/240pt | 设置默认行高与实际缩略图档位一致；旧偏好迁移到最近档；侧栏显隐保持目标列数 | Done |

Phase 3 Gate：

- 设置、工具栏缩放和实际 cell 尺寸的自动化测试通过。
- 最小/最大尺寸、窗口 resize、不同宽高比照片实机检查通过。
- 旧偏好值迁移测试通过。

### Phase 4：查看器原生化

目标：让查看照片成为独立、稳定、接近 Photos 的上下文。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-401 | 统一查看器导航状态 | 鼠标、键盘、按钮、触控板共享一个 navigation action | 图片、标题、计数、selection、返回定位始终同步 | Done |
| NP-402 | 建立 ViewerToolbar | 返回、缩放、日期/计数、信息、分享、收藏、旋转等上下文动作 | 与本机 Photos 的信息层级一致 | Done |
| NP-403 | 改进窗口标题与加载文案 | 使用日期/计数；“加载原图”改为符合 2048 preview 策略的文案 | 文案与真实数据加载策略一致 | Done |
| NP-404 | 收敛导航箭头 | 降低 56pt 圆形按钮视觉侵入；正确处理首尾和 hover | 首尾不显示误导性可用状态 | Done |
| NP-405 | 原生化信息 inspector | 优先使用 SwiftUI `.inspector` 或窄 AppKit bridge | 宽度、开关、恢复和 VoiceOver 符合系统行为 | Done |
| NP-406 | 完善查看器 UI 测试 | 覆盖工具栏切换、手势同步、标题、信息栏和返回定位 | 全部通过 | Done |
| NP-407 | 统一 Toolbar 与 Menu 视觉系统 | Library、Viewer、回收站共享图标规格、语义颜色、ControlGroup 和菜单状态表达 | 图标尺寸/颜色/背景一致，菜单层级与当前状态清楚 | Done |
| NP-407.1 | Toolbar 实机渲染收敛 | 区分 Button/Menu 样式；移除破坏 intrinsic size 的 control frame；重整原生分组；消除 Viewer 重复标题 | 普通 Menu 不再误用蓝色；ControlGroup 背景连续；图标光学尺寸统一；日期/计数不重复 | Done |
| NP-407.2 | Toolbar 原生项边界与光学尺寸收敛 | 移除强制 symbol 字号；将选择动作拆成真实 ToolbarItem；明确 Viewer 一级动作组 | AppKit 决定原生图标尺寸；组合背景与动作边界稳定；Library/Viewer 活动窗口实机检查通过 | Done |
| NP-407.3 | Toolbar 层级、统一图标画布与语义 Glass 分组修复 | 所有一级图标统一为 14pt/16×16 画布，仅按 SF Symbol 外接框做小幅 optical scale；每个语义组只拥有一层背景与统一 32×32pt 子控件；评分降入 More；隐藏 toolbar Menu indicator；Delete 与 Search 独立；分组只使用留白与共享胶囊，不设置竖线；Viewer Back、Rotate、Info、More 均使用统一单按钮 Glass cluster，inspector 使用 info.circle 和真实 active state | Library 不再出现贯穿全部按钮的单一背景；View、Zoom、Filter+Sort、Favorite+Share+More、Delete、Search 边界清楚且无嵌套底板；Viewer Zoom、Share+Favorite 为连续组，Back、Rotate、Info、More 为一致的独立单按钮组；图标视觉尺寸一致；Menu 无右侧三角；全程无竖向分隔线；签名 App 视觉与 AX 检查通过 | Done |
| NP-407.4 | Viewer inspector 内容边界与点锚定缩放修复 | 将窗口级 `.inspector` 改为 toolbar 下方内容区内的原生 split column，保留系统拖拽分隔与宽度约束；统一双击坐标到以画面中心为原点的 zoom/pan 空间，并在实际尺寸缩放后 clamp pan | inspector 背景和分隔线不进入 toolbar；打开/关闭及拖动宽度稳定；Viewer 左上、中心、右下双击时鼠标下图像点保持不动，边缘不露空白；工具栏状态与 AX 不回退 | Done |

Phase 4 Gate：

- 连续键盘/按钮/触控板切换 100 次无状态脱节。
- 查看器工具栏、标题、信息栏和首尾导航实机对标通过。
- 2048 preview 默认策略保持不变，不回退到同步加载原图。

### Phase 5：网格、侧栏、拖放与辅助功能

目标：补齐桌面照片管理器的核心交互和 VoiceOver 语义。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-501 | 完善照片 cell 无障碍 | selected/value/hint/press action/收藏评分状态 | Accessibility Inspector 与 VoiceOver 可完整操作 | Done |
| NP-502 | 实现拖出到 Finder | file URL pasteboard writer、批量拖出、标准拖动预览 | 单张/多张拖到 Finder 成功，源文件不被移动 | Done |
| NP-503 | 扩充照片上下文菜单 | 收藏、评分、旋转、分享、相册、信息、Finder、删除等 | 与工具栏 action 复用且 enablement 一致 | Done |
| NP-504 | 强化选择与焦点反馈 | 为 AppKit 网格建立集中式 cell visual state：selection 使用 3pt accent 外框；keyboard focus 使用系统 focus 色并在已选状态叠加高对比内环；不可用文件降低图像强调度并使用橙色警告徽章；Viewer 返回只通过 selection 与 scroll anchor 恢复上下文，不创建照片历史属性 | 鼠标 selection、键盘 focus 与不可用文件可单独及组合辨认；返回 Viewer 后目标照片可见且被选中、没有额外徽章或 AX 历史状态；浅色、深色、Increase Contrast、复杂图片背景下均清晰；不改变 NP-507 的键盘导航行为 | Done |
| NP-505 | 原生化侧栏 disclosure | 使用 `Section(isExpanded:content:header:)` 取代自绘 chevron/手动动画；由系统提供 expanded/collapsed 状态、Expand/Collapse action、键盘/VoiceOver 路径和 Reduce Motion；相簿/标签保留 Photos 式 hover 加号，并在 File 菜单提供持久添加入口 | AX 树正确报告 expanded/collapsed 并可执行 Expand/Collapse；系统 disclosure 键盘/VoiceOver 语义不再由自定义状态模拟；添加入口不再仅依赖鼠标 hover；原生外观适配浅色、深色、Increase Contrast、Reduce Motion | Done |
| NP-506 | 调整侧栏宽度策略 | 放宽最大宽度并验证长名称 | 窄屏不挤压，长相册/标签可合理显示 | Done |
| NP-507 | 补齐网格桌面交互 | 验证范围选择、多选、拖选、空白点击、键盘导航 | 行为与 Finder/Photos 肌肉记忆一致 | Done |

Phase 5 Gate：

- 键盘、鼠标、触控板、VoiceOver 四种输入路径通过。
- Finder 拖入与拖出回归通过。
- 浅色、深色、Increase Contrast 和 Reduce Motion 实机检查通过。

### Phase 6：设置、国际化与视觉收敛

目标：在行为稳定后完成显示密度和文案打磨。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-601 | 统一 locale/appearance/tint 环境 | Main、Settings、Commands 使用同一用户设置 | 切换语言/外观后所有场景一致 | Done |
| NP-602 | 清理硬编码字符串 | String Catalog 覆盖 Text/Button/Menu/help/a11y | 三种语言无混用 | Done |
| NP-603 | 收紧 Settings 桌面密度 | 减少卡片化、重复标题和过大间距 | 与系统设置类窗口密度一致 | Done |
| NP-604 | 工具栏响应式打磨 | 搜索框不再固定挤压；低频操作进入 overflow | 允许的最小窗口宽度下布局稳定 | Done |
| NP-605 | 统一 material、层级和动画 | 移除与系统材质冲突的自制 chrome；尊重 Reduce Motion | 浅色/深色/辅助显示模式通过 | Done |
| NP-606 | 建立 Photos 对标截图清单 | 固定主窗口、选择态、查看器、设置、回收站截图 | 每次大改可人工复核差异 | Done |

Phase 6 Gate：

- 简体中文、繁体中文、英文 UI smoke 全绿。
- 主窗口、查看器、设置和回收站完成截图对标。
- 不以自制玻璃、阴影或动画覆盖系统控件行为。

### Phase 7：真实大图库性能验证

目标：用数据决定是否需要架构优化。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-701 | 建立 10k/50k 可重复测试图库 | 不含私人内容的 fixture/生成协议 | 每次 profile 数据集一致 | Done |
| NP-702 | 记录 Release Instruments 基线 | 启动、滚动、resize、筛选、查看器、内存、thumbnail decode | 保存 trace 摘要与 signpost 数据 | Done |
| NP-703 | 量化全量 `@Query` 与 snapshot 成本 | 明确主线程耗时、更新频率和峰值内存 | 有证据决定是否增量化 | Done |
| NP-704 | 按证据做增量优化 | 分页、增量 snapshot、缓存 read-through 等仅在命中瓶颈时实施 | 指标改善且功能测试不回退 | Done |
| NP-705 | 建立性能回归阈值 | 使用多次采样和相对基线，避免 CI 硬件噪声 | 超阈值可见但不产生无意义 flaky | Done |

Phase 7 Gate：

- 10k/50k 数据集均有 Release trace。
- 所有性能改造有前后对比，不以 LOC 或主观流畅度作为结论。
- 内存峰值、滚动 hitch 和查看器切换达到项目最终确认的预算。

### Phase 8：发布前回归与视觉收口

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-801 | 完整回归矩阵 | 构建、单元、UI、sandbox、文件安全、窗口、a11y、i18n、性能 | 全部通过 | Done |
| NP-802 | 更新当前架构与操作文档 | 对齐 `README.md`、`ARCHITECTURE.md`、`TESTING.md`、`HANDOFF.md`、`docs/ROADMAP.md` 与 `docs/TROUBLESHOOTING.md`；删除过时路径、历史“已实现”描述和竞争任务表 | 文档与生产路径一致；本地链接/命令存在性、静态/发布配置门禁通过；无上下文读者能正确回答架构、测试和任务路由问题 | Done |
| NP-803 | 清理已关闭审计债务 | 删除空兼容壳、无调用 Copy/本地化项、旧 `Palette` 跳板、失效 regex access scanner 与已被替代的当前架构审计；保留有 owner 的迁移合同 | 生产路径无无主 workaround；用户偏好、最近项和模型兼容行为不变；全量 Phase 8 gate 通过 | Done |
| NP-804 | 最终 Photos 对标审查 | 使用固定 fixture 重新捕获 Library、Viewer、Inspector、Settings、Recently Deleted、Aqua/Dark Aqua、Increase Contrast 与 Reduce Motion；按清单记录差异、严重度和决策 | 截图已逐张验收；无未解释 P1/P2 差异；所有受影响 gate 通过 | Done |

### Phase 9：发布前功能增强与长期可信度

目标：在正式发布前补齐个人照片管理器最影响长期使用和数据信任的能力；不以堆叠工具栏按钮或追逐 Photos 全量功能为目标。

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-901 | 图库备份、恢复与迁移 | 自描述版本化图库包；数据库、托管原片、必要设置和 manifest 一致性校验；创建/恢复前空间预检、进度、取消、失败回滚与恢复报告 | 在隔离图库完成“备份→清空测试环境→恢复→逐项校验”；原片、相簿、标签、评分、备注、回收站状态与哈希一致；中途取消/磁盘不足/损坏包不会破坏当前图库 | Pending |
| NP-902 | 拍摄时间与元数据真相源 | NP-902.1 先复用现有 `Photo.note` 完成可编辑 Inspector、自动保存、搜索、失败恢复和撤销/重做；NP-902.2 再持久化拍摄时间、原始时区/文件创建时间与核心 EXIF 摘要，统一导入、时间线、排序、搜索和 Inspector 的来源，并提供安全的日期/批量编辑 | 备注编辑不修改原片，切图/关闭面板前不会丢失，保存失败恢复最后持久值，搜索立即命中，撤销/重做可落盘；后续时间元数据在导入、迁移和缺失 EXIF 下均有确定性结果且保持大图库预算 | In Progress |
| NP-902.1 | 可编辑照片信息面板与备注闭环 | Inspector 顶部全宽多行备注；短延迟自动保存并在失焦、切图、关闭时提交；沿用全局错误路由与撤销栈；备注输入拥有独立 AX 标识并不触发 Viewer 无修饰快捷键 | 备注重开后仍存在且普通搜索可命中；保存失败回退最后成功值；每个提交批次可 `⌘Z`/`⌘⇧Z`；空值、多行、快速输入、切图和关闭面板均不丢失；文件名、路径、尺寸和 EXIF 仍只读 | Done |
| NP-903 | 多相簿关系与批量归档 | 将单一 `Photo.folder` 迁移为照片可加入多个相簿的关系；保留现有相簿、排序与返回定位；提供批量加入/移出及清晰的相簿成员状态 | 同一照片可属于多个相簿且不复制原片；旧图库迁移无丢失；删除相簿不删除照片；菜单、拖放、Inspector、搜索和 AX 状态一致 | Pending |
| NP-904 | 图库健康检查与修复中心 | 在 Settings/高级中提供只读扫描与明确修复动作：缺失原片、孤儿托管文件、数据库/文件计数差异、未完成 journal、缩略图缓存；生成可复制报告 | 默认扫描不修改数据；每个问题有数量、风险和预览；修复可取消并记录结果；任何清理前均有备份/回滚边界，不能把“重建数据库”当通用修复 | Pending |
| NP-905 | 重复照片比较与安全清理 | 将现有重复图入口升级为按哈希分组的比较工作区，展示尺寸、大小、拍摄时间、相簿/标签/评分差异，支持选择保留项和批量移入回收站 | 不自动永久删除；默认建议可解释且允许覆盖；保留项可合并必要元数据；取消和失败不改变图库；键盘与 VoiceOver 可完成主要流程 | Pending |

### Phase 10：最终发布

| ID | 任务 | 主要交付物 | 验收标准 | 状态 |
|---|---|---|---|---|
| NP-805 | 形成发布候选 | 在 Phase 9 全量回归后重建 Release archive，完成 Developer ID 签名、公证、staple、安装与 Gatekeeper 验证 | 候选包通过最终检查；本地 NP-805 预检中已完成的 workflow 修正继续保留 | Pending |

## 5. 回归测试矩阵

每个阶段至少覆盖受影响行；Phase 9 的数据模型任务必须覆盖迁移、文件安全和失败回滚，Phase 10 最终发布必须覆盖全部列。

| 场景 | Build | Unit | UI | Manual | A11y | i18n | Instruments |
|---|---:|---:|---:|---:|---:|---:|---:|
| 测试门禁 | ✓ | ✓ | ✓ |  |  |  |  |
| Commands/Toolbar | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |  |
| Window lifecycle | ✓ | ✓ | ✓ | ✓ | ✓ |  |  |
| Thumbnail/View mode | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |  |
| Viewer | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 可选 |
| Grid/Sidebar/Drag | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | 可选 |
| Settings/Visual | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |  |
| Large library | ✓ | ✓ | smoke | ✓ |  |  | ✓ |
| Release candidate | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

## 6. 暂停与回退条件

遇到以下任一情况，不得继续后续阶段：

- 测试或运行路径触碰默认图库、真实托管原图或非隔离 SwiftData store。
- 文件操作产生孤儿文件、断链记录或无法解释的恢复日志。
- SwiftData schema/checksum 发生意外变化。
- 完整测试从稳定通过退化为需要重跑。
- 为追求 Photos 外观而删除 Finder 文件安全、Preview 轻量查看或现有可恢复性。
- 性能改造没有基线数据，或优化一个指标却显著恶化内存/数据一致性。

回退时只回退当前任务的受控改动；不得使用会覆盖用户工作树的 destructive git 命令。

## 7. 任务记录

每个完成任务追加一行，不覆盖历史证据：

| 日期 | ID | 结果 | 验证证据 | Commit/备注 |
|---|---|---|---|---|
| 2026-07-15 | PLAN | 建立执行计划 | 审计基线、HANDOFF、完整测试结果已纳入 | 后续从 NP-001 开始 |
| 2026-07-15 | NP-001 | Done | 单元测试宿主改用内存 SwiftData 与独立 UserDefaults，并跳过生产恢复、saved-state 删除、生产目录监控；隔离测试及 UI smoke 通过；代码审查 Important 反馈已关闭；最终完整单测连续 3 轮均为 831 passed / 1 明确 disabled / 0 failed / 0 crash | 待提交 |
| 2026-07-15 | NP-002 | Done | 基线 AX 快照确认同一 UUID、同一 frame 的自动 item group 与手动 root group 重复，排除重复入库；取消 root 的强制 AX element，由 collection item 提供文件名 label；UI helper 收窄为 `.group`；Import/Selection/Undo 3/3、完整 UI 13/13、完整单测 831 passed / 1 skipped / 0 failed；独立代码审查无 Critical/Important/Minor 问题 | 待提交 |
| 2026-07-15 | NP-003 | Done | `⌘F`、查看器替换图库工具栏、设置的列表模式驱动真实渲染、关闭末窗后保持 App 运行四项回归均在无标记时实测失败（4 tests / 4 expected assertions）；改为严格、块作用域 `XCTExpectFailure` 后定向 4/4 通过且不吞掉无关 issue；完整 scheme 通过，Swift Testing 825 tests / 0 failed，UI 15/15 / 0 unexpected failures；独立审查提出的查看器工具栏假阳性风险已通过“查看器 Back 存在 + 图库搜索/视图模式同时消失”合同关闭，复审无 Critical/Important/Minor；`git diff --check` 通过 | 待提交；严格已知失败将在 NP-102/104/203/302 修复时移除 |
| 2026-07-15 | NP-004 | Done | 修复 i18n 扫描的失效旧目录并覆盖当前 298 个 production Swift 文件；统一入口将 private-accessor 定义为 gate，将现有 i18n 41 项、access 93 项历史债务定义为 advisory；private 扫描正常仓库 0 issue，跨文件 private 引用注入返回 1，缺失源目录返回 2，异常信号按基础设施失败处理；11/11 扫描契约测试、Python 编译、CI YAML、`git diff --check` 均通过；独立审查发现的异常信号误判、普通/URL 插值漏报及混合字符串分隔符状态问题均已修复 | 待提交；CI 始终上传三类扫描报告，advisory 后续按专项任务清零 |
| 2026-07-16 | NP-101 | Done | 新增单一、只读派生的 `MainWindowMode`，明确 library/viewer/recycleBin 及 content/toolbar/title 配置；根视图每次 body 只解析一次 mode，并向标题、split content 与 toolbar 路由传递同一值；viewer 优先于其来源 sidebar，包括回收站；模式测试 4/4、模式与既有状态组合测试 35/35、查看器与回收站 UI 共 5 项完成（4 passed + 1 个 NP-102 expected failure）、Debug 构建与静态 gate 通过；独立审查无 Critical/Important/Minor，结论 Ready | 待提交；额外完整单测在既有 `ExtensionAccessTests.findProjectRoot()` 目录读取处无输出挂起，进程样本确认后中断，未作为 NP-101 通过证据 |
| 2026-07-16 | NP-102 | Done | 拆分 `LibraryToolbar`、`ViewerToolbar`、`RecycleBinToolbar`，由 `MainWindowMode.toolbarMode` 在 View 层切换独立 toolbar host，消除同一 NSToolbar 运行期残留的 library item；viewer 操作复用 `PhotoDetailCommandTokens` 并保留系统原生 Back；recycle bin 复用恢复、永久删除与既有清空确认流程；真实应用已通过 Xcode/Computer Use 核对旧 toolbar 状态不泄漏；定向单测 5/5，签名 UI 最终 4/4（包含同窗口往返、Restore/永久删除语义与 Empty Trash 确认），Debug 构建、static gate 与 `git diff --check` 通过；独立复审 Critical/Important/Minor 均为 0，结论 Ready | 待提交；当前产品明确禁用 toolbar autosave 与 Scene/saved-state restoration，跨重启工具栏定制不属于现行合同 |
| 2026-07-16 | NP-103 | Done | 删除根视图 `MainWindowKeyboardShortcuts` 隐藏 Button 注册器及重复 command-key `onKeyPress`；评分、重置筛选等进入可发现 Commands 并复用 `MainWindowFocusedActions`，viewer 评分继续走 `PhotoDetailCommandTokens`；Copy/Select All/Delete 与 Undo/Redo 改用 AppKit responder chain，`NSTextView` first responder 优先，图库操作在命令传递至照片 surface 时接管；消除 reset zoom 与 clear rating 的 `⌘0` 冲突并增加冲突回归；Debug 构建、定向单测 11/11、签名 UI 1/1（搜索框 `⌘A/⌘C/Delete/⌘V/⌘Z`）、static gate 与 `git diff --check` 通过；独立复审 Critical/Important/Minor 均为 0，结论 Ready | 待提交；`⌘N/⌘M` 等产品级快捷键语义仍按 NP-105 专项收口 |
| 2026-07-16 | NP-104 | Done | AppKit `NSSearchField` 增加双向 focus binding，通过 first responder 响应 Commands 的 `⌘F`；仅图库模式允许聚焦；Escape 第一次清空查询并保持编辑，空查询下第二次退出搜索；移除 NP-003 对应 expected failure；Debug 构建通过，Coordinator 定向单测与快捷键回归 8/8、签名 UI 2/2、static gate 与 `git diff --check` 通过；独立审查 Critical/Important 均为 0，结论 Ready | 待提交；下一步按 NP-105 收口产品级快捷键冲突 |
| 2026-07-16 | NP-105 | Done | 移除 Markup 对系统 `⌘M` 的抢占，保留 Window > Minimize；`⌘N` 明确由 `WindowGroup` 新建主窗口，业务新建相册继续使用 `⇧⌘N`；侧栏改用系统 `SidebarCommands`/`⌃⌘S`，并将可见性收窄为逐窗口 `ContentView` 状态；删除 `.systemServices` 空替换，恢复应用 Services 子菜单；同步快捷键帮助与 toolbar 提示；Debug 构建、组合定向测试 11/11、static gate 与 `git diff --check` 通过；独立审查提出的多窗口侧栏联动和 `⌘N` UI 假阳性均已修复，复审无剩余 Critical/Important，结论 Ready | 待提交；下一步按 NP-106 修正“打开最近使用”语义 |
| 2026-07-16 | NP-106 | Done | 最近条目通过 focused window action 在 App 内解析托管 Photo，清除搜索/筛选并切换到图库或回收站后进入 viewer；Finder reveal 拆为名称明确的独立子菜单；导入流程继续以 source URL 生成 ImportResult，但同步、完整地以 managed URL 更新 recent store，包含部分成功后取消路径；菜单隐藏托管 UUID 前缀，并对旧 source URL 仅做唯一文件名兼容；导航单测 5/5、签名双窗口 UI 1/1、Debug 构建、static gate 与 `git diff --check` 通过；独立审查提出的异步漏记和 focused-window 假阳性均已修复，复审无剩余 Critical/Important，结论 Ready | 待提交；Phase 1 完成，下一步进入 NP-201 |
| 2026-07-16 | NP-201 | Done | 删除 `ImageGalleryApp.init` 与 `AppDelegate.applicationWillFinishLaunching` 中重复的生产 saved-state 清理，并移除删除 helper 及其孤立 runtime gate；正常启动不再枚举或删除任何 `*.savedState`，UI tests 继续使用 `ApplePersistenceIgnoreState` 隔离；Debug 构建、runtime environment 单测 1/1、签名 Commands UI 4/4、static gate 与 `git diff --check` 通过；独立审查无剩余 Critical/Important，结论 Ready | 待提交；恢复开关、frame/侧栏/导航状态属于 NP-202，不在本任务提前变更 |
| 2026-07-16 | NP-202 | Done | 主 `WindowGroup` 恢复 SwiftUI/AppKit 默认 restoration，移除 AppDelegate 的四组 save/restore veto、`NSWindowDelegate` 接管、`isRestorable=false`、手工 frame UserDefaults 与旧键；侧栏显隐同步持久化，SidebarSelection 修复序列化结果漏写，并用一次性 pending marker 避免启动恢复污染 Back 历史；真实签名 `.app` 退出重启验证 `1280×800` 窗口保持系统行为、隐藏侧栏和“最近删除”导航均恢复，测试后已还原界面；定向单测最终 22/22、签名 Commands UI 4/4、Debug build、static gate 与 `git diff --check` 通过；独立审查提出的恢复历史污染已修复，复审 Ready | 待提交；多窗口单一策略与 Settings 隔离分别留给 NP-204/NP-205 |
| 2026-07-16 | NP-203 | Done | 关闭最后窗口后 App 保持运行；Dock/system reopen 按显式主窗口 identifier 判断，不再把 Settings 等辅助窗口误认为主窗口；正常路径复用 SwiftUI `openWindow(id: "main")`，恢复到仅菜单栏且尚无 ContentView 时由应用级 Window > 显示图库 command bootstrap，并将菜单定位或 responder action 失败反馈给 AppKit；移除 NP-003 对应 expected failure。定向单测 4/4、签名 Window 菜单 UI 1/1（完整 Commands UI 5/5）、真实签名 App 验证同一 PID 在 0 window 时存活且 system reopen 后恢复为 1 window、Debug build、static gate 与 `git diff --check` 通过；独立审查提出的 Settings-only 与 windowless restoration 缺口均已修复并补回归 | 待提交；窗口菜单在已有主窗时是否允许新建留给 NP-204 明确单窗口策略 |
| 2026-07-16 | NP-204 | Done | 主场景由可复制共享状态的 `WindowGroup` 改为 SwiftUI 单例 `Window`，显式声明 launch presented，并以 `MainWindowScenePolicy` 集中 scene ID、AppKit identifier 与未来多窗口开关；`⌘N` 不再创建第二个主窗口，Window > 显示图库、Dock reopen 与 Open Recent 均显示/聚焦同一 scene；复开命令与系统窗口列表项使用不同且完整本地化的名称，消除同名菜单重复；快捷键帮助同步为 `⇧⌘N` 新建相簿。KeyboardShortcutRouting 7/7、NativePolishRegression 4/4、NativeCommandMenu UI 6/6、RecentPhotos UI 1/1，最终复开双态 UI 2/2，Debug build、static gate 与 `git diff --check` 通过；独立审查发现的同名菜单问题已修复，最终复审 Ready，无 Critical/Important | 待提交；Settings 窗口身份、restoration 与主窗口命令隔离留给 NP-205 |
| 2026-07-16 | NP-205 | Done | 将零尺寸 AppKit identity bridge 泛化为逐 scene 的 `WindowIdentityView`，主窗口与 Settings 分别使用 `ImageGallery.MainWindow` / `ImageGallery.SettingsWindow`，不遍历或持有其他窗口；Settings 保留独立 `640×520`/contentMinSize 配置并显式禁用 transient restoration，主窗口默认 restoration 与 launch presented 不受影响；Settings 聚焦时 `focusedSceneValue` 主窗口 actions 为 nil，File > 导入图片禁用；关闭主窗口后 Settings 保留且 App 存活，Window > 显示图库复开主窗口后仍保持两个独立窗口。NativePolishRegression 5/5、NativeCommandMenu UI 6/6、Settings isolation UI 1/1、Debug build、static gate 与 `git diff --check` 通过；独立复审 Ready，无 Critical/Important | 待提交；Phase 2 专项完成，下一步进入 NP-301 统一缩略图尺寸策略 |
| 2026-07-16 | NP-301 | Done | 新增唯一 `ThumbnailSizingPolicy`，集中定义 70–360 pt、10 pt step、200 pt 默认值与 70/110/200/240 四档 preset；Settings、toolbar density、reset、SwiftUI/AppKit 网格均复用同一 clamp，非有限值回退默认档，设置文案与 large 240pt 本地化同步。策略定向测试 5/5，组合回归 50/50，Debug build、旧规则静态扫描与 `git diff --check` 通过；独立审查发现的旧 100–260 px 文案已修复，复审无 Critical/Important | 待提交；历史 persisted 值迁移与完整边界回归按计划留给 NP-304 |
| 2026-07-16 | NP-302 | Done | `ViewMode` 成为 Grid/List/Timeline 唯一生产持久化与渲染状态；Settings 显示方式、toolbar 与 View Commands 全部写入同一 `viewModeRaw`，移除 ContentViewModel 的双状态同步副作用，删除 UserSettings 对 `thumbnailLayoutMode` 的 init/didSet/reset 路径与重复的 General 选择器；明确 fit/crop 属于 cell presentation，不得编码为内容视图状态。移除 NP-003 expected failure，定向回归 76/76，覆盖 Settings 即时反映、UserDefaults 写回、重启恢复及旧 key 不得覆盖；Debug build、静态扫描与 `git diff --check` 通过，独立审查无 Critical/Important | 待提交；旧 key/类型清理留给 NP-304/305，非 Grid 模式的设置可用性留给 NP-303 |
| 2026-07-16 | NP-303 | Done | 移除 Library Settings 中 7 个仅持久化但无生产 reader 的导入行为控件，移除 Advanced Settings 中 3 个仅发送无人监听 notification 的维护按钮与通知定义；保留并核对默认导入来源文件夹、默认排序、网格缩略图参数和打开日志的真实路径；List/Timeline 下网格专属控件禁用并说明原因；修正“图库保存位置”与“收藏角标”的错误语义，bookmark/fileImporter 失败显示 alert 且不伪装保存成功，用户取消静默处理。Settings 可用性与组合回归通过，Debug build、无效绑定/通知静态扫描及 `git diff --check` 通过；独立审查发现的 Library 语义问题已修复，复审无 Critical/Important | 待提交；旧偏好字段与本地化清理留给 NP-304/305 |
| 2026-07-16 | NP-304 | Done | 新增确定性 `SettingsMigrationPolicy`：保留 70–360 pt 内的所有有限历史值，越界值 clamp 到最近边界，NaN/±Infinity 回退到可解释的 200 pt 默认值，并在首次启动显式回写，后续重启幂等；清理 `thumbnailLayoutMode`、NP-303 no-op 设置与旧双击键，不触碰 `viewModeRaw` 或导入位置 bookmark 迁移。定向组合回归 35/35，Debug build、static gate 与 `git diff --check` 通过；独立审查无 Critical/Important | 待提交；旧网格生产路径删除留给 NP-305 |
| 2026-07-16 | NP-305 | Done | 删除未被生产实例化的 `PhotosLibraryGrid` 及其 `PersistentScrollbarScrollView`、visible-region prefetch、Option-drag marquee、reload-key 专属支线；同步删除仅为旧路径服务的 `GridLayout` / `SquareLayout` / `MasonryMath` / `ThumbnailLayoutMode` 与对应 fixtures，通用 popover 回归改由仍在生产使用的 `ThumbnailDensity` 承载。生产主内容现仅实例化 `NativePhotosCollectionGrid`；定向回归 52/52，Debug build、旧类型/符号静态零引用、static gate 与 `git diff --check` 通过 | 待提交；Phase 3 代码任务完成，下一步进入 NP-401 |
| 2026-07-16 | NP-306 | Done | `NativePhotoContentGeometry` 为横图、竖图、方图与异常元数据提供唯一 aspect-fit 图片 frame；collection item 保留原 cell 交互/AX 区域，照片 `NSImageView` 收缩到真实显示区，其 layer 统一承载选中边框与圆角，评分/不可用徽章改为锚定真实照片右上角；占位图保持完整 canvas，reuse 取消异步任务并重置几何。设置文案改为“照片圆角”并明确不改变 cell；定向单测 41/41、选择/删除 UI 1/1，Debug build、static gate 与 `git diff --check` 通过 | 待提交；下一步仍为 NP-401 |
| 2026-07-16 | NP-307 | Done | 新增 `SidebarGridResizeTest` 先证实真实回归：grid 宽度从 1044 扩到 1280 时 cell 仍停在 165.33，确认侧边栏切换后 flow layout 未消费最终 viewport 宽度。修复后由 `GeometryReader` 向窄 `NSViewRepresentable` 显式传递实时 detail 宽度，`GridViewModel` 持有不持久、不观察的窗口级 `NativePhotoGridLayoutState`，使 AppKit layout 重建也恢复原列数；只有用户改变缩略图大小才重置列决策。策略/layout 单测 8/8，真实侧边栏尺寸 UI 1/1，既有侧边栏快捷键 UI 1/1，Debug build、static gate 与 `git diff --check` 通过 | 待提交；下一步仍为 NP-401 |
| 2026-07-16 | NP-308 | Done | 确认 200pt 与 240pt 在特定 viewport 同时映射到四列，导致按钮修改偏好值但实际 cell 不变。窗口级 layout state 新增可累加的用户 zoom intent，工具栏改为复用 `GridViewModel.zoomIn/zoomOut`，与 Commands 统一路由；布局消费 intent 时放大减一列、缩小加一列，快速连续点击不丢步数，普通设置修改仍按偏好宽度重算，侧边栏 resize 仍保持列数。策略/layout 定向单测 12/12 通过，Debug build、static gate 与 `git diff --check` 通过 | 待提交；下一步恢复 NP-401 |
| 2026-07-16 | NP-309 | Done | 复现最小 70pt 档位下侧栏显示使 viewport 变窄并触发 70pt 强制下限，导致 16 列被降档且目标列数被覆盖。新增独立的 44pt resize 安全下限，70pt 仅保留为用户偏好边界；策略保持窗口级目标列数，layout 单独报告临时有效列数，极窄窗口可临时减列但宽度恢复后自动回到目标。缩放 intent 同时绑定目标宽度，普通尺寸修改会清除 pending intent，避免缩放后重置的合并更新污染下一次操作。新增 compact/sidebar/extreme-resize 与 coalesced-reset 回归，策略/layout 定向测试 16/16、Debug build、static gate 与 `git diff --check` 通过 | 待提交；下一步仍为 NP-403 |
| 2026-07-16 | NP-310 | Done | 确认主 scene 虽使用 `.windowResizability(.contentMinSize)`，但 split-view detail 仅声明无限扩展、没有有效内容下限，窗口因而可缩到缩略图区不可见。新增共享的 `500×340pt` 主内容约束并施加在 Grid/List/Timeline/Viewer 共用的 detail 容器，由 SwiftUI 联合 190pt 侧栏与 toolbar 自动推导原生窗口 minimum size；未引入 NSWindow 手工 mutation。新增真实右下角拖拽回归，侧栏显示/隐藏两态均保持网格至少 `500×340pt` 且有缩略图可见；SidebarGridResize UI 2/2、Debug build、static gate 与 `git diff --check` 通过；独立审查 Ready，无 Critical/Important/Minor | 待提交；下一步仍为 NP-403 |
| 2026-07-16 | NP-311 | Done | 缩略图使用严格五档 50/70/110/200/240pt，默认/重置为 200pt。Settings 五段 Picker、toolbar 与 Commands 共用 `ThumbnailDensity`；设置显示档位、持久值和网格实际尺寸逐档一致。直接写入和旧持久值吸附到最近档，超界值收敛到 50/240，非有限值回退 200。Commands 拆分 Zoom In/Out/Reset 可用性，50/240 端点不会出现启用但 no-op | 待提交；下一步仍为 NP-403 |
| 2026-07-16 | NP-401 | Done | 确认查看器导航原有三条分裂路径：Commands 只改 selection，按钮/DragGesture 改内部 index 后间接回写 ID，触控板 scroll monitor 只改内部 index。现在全部转发到 `GridViewModel.goPrev/goNext`，以 `immersivePhotoID` 作为 viewer 导航真相源，每次原子同步当前图片、派生 index/标题计数、单选和返回锚点；退出后 AppKit grid 将选中项滚动到可见区。独立审查发现换图替换 NavigationPath 会重建 viewer 丢失过渡/inspector 状态，已改为稳定 session route，仅更新照片 ID 且保留系统 Back。全新 DerivedData 下导航定向单测 21/21，与 MainWindowMode/RecentPhoto 组合回归 30/30，viewer Back/工具栏 UI 1/1 通过；Debug build、static gate 与 `git diff --check` 通过 | 待提交；下一步 NP-402 |
| 2026-07-16 | NP-402 | Done | 在独立 viewer toolbar host 上建立 Photos 风格层级：左侧显式返回，中部显示导入日期与当前/总数，右侧保留缩放并提升分享、收藏、旋转、信息为一级动作，评分与 Finder 收入 More。显式 Back 调用 `exitImmersive`并隐藏 NavigationStack 自动 Back；分享/旋转复用当前单选 GridViewModel 路径，收藏/评分/Finder/缩放/信息复用 `PhotoDetailCommandTokens`。定向单测 27/27，真实 viewer toolbar/Back UI 1/1，Debug build、static gate 与 `git diff --check` 通过；独立审查无 Critical/Important，其提出的旋转 VoiceOver 通用语义已修复 | 待提交；下一步 NP-403 |
| 2026-07-16 | NP-403 | Done | 查看器窗口标题由泛化的“照片 N / 总数”改为与 ViewerToolbar 同源的本地化日期与当前位置/总数；无照片日期的短暂过渡态回退到来源资料库标题。确认 viewer 始终通过 `PhotoViewerImageRequest.maxPixelSize = 2048` 请求受限浏览预览，将“正在加载原图”与重试 tooltip 改为本地化的“正在准备/重新载入高质量预览”，不再承诺解码相机原片。窗口模式、preview 契约、toolbar 与导航定向回归 30/30 通过，Debug 构建及 `git diff --check` 通过 | 待提交；下一步 NP-404 |
| 2026-07-16 | NP-404 | Done | 将查看器左右导航由持续占据画面的 56pt material 圆钮收敛为 36pt 控件与 13pt chevron；静止态仅显示低强调箭头，hover 时才呈现 material、阴影和高对比前景，并遵循 Reduce Motion。首张/末张不再保留 15% 透明的禁用按钮，而是从交互及 AX 层级移除，同时用 accessibility-hidden 等宽占位保持照片视觉中心稳定；新增稳定 UI identifier。导航状态、查看器缩放及窗口模式组合回归 32/32 通过，Debug 构建与 `git diff --check` 通过；单图首尾 UI 断言已加入，但本轮 XCUITest Runner 两次在建立连接前被系统 SIGKILL，未执行断言 | 待提交；下一步 NP-405 |
| 2026-07-16 | NP-405 | Done | 将查看器原有 `HStack + 固定 frame + 自绘 4pt DragGesture resize handle + NSCursor` 面板迁移为纯 SwiftUI `.inspector(isPresented:)`。系统 inspector 现负责 trailing column、分隔线、拖拽宽度和重新打开后的宽度恢复；宽度契约保持 280/300/340pt。工具栏、菜单与 I 键继续共享 `PhotoDetailViewModel.isInspectorOpen`，换图保持开启；EXIF 异步加载和复制操作不变。新增 inspector 容器与关闭按钮 AX identifier，并保留分组行组合语义；删除旧 resize 文案和专属 SF Symbols。Inspector、EXIF、工具栏、导航及窗口模式回归 40/40 通过，Debug 构建与 `git diff --check` 通过；真实开关/关闭 UI 断言已编译，但 XCUITest Runner 在连接前被系统 SIGKILL，未执行断言 | 待提交；下一步 NP-406 |
| 2026-07-16 | NP-406 | Done | 查看器 UI 测试升级为隔离三照片 fixture，并以真实 AppKit 本地签名运行；覆盖 library/viewer 工具栏切换、原生 inspector 开关、首尾按钮、窗口标题、键盘/按钮/拖拽共享导航、Escape 退出和返回锚点。压力用例额外执行 100 次混合切换并保持 `2 / 3` 同步。测试发现并修复三项真实回归：导入进度结束把 NSWindow title 重置为 ImageGallery、0pt 键盘焦点宿主无法稳定响应、viewer mode Escape 被根网格误路由为清选择。查看器 UI 3/3 分项通过（压力导航 107.8s、toolbar/inspector 18.1s、Escape 6.4s），导航/窗口模式/2048 preview 组合回归 28/28，Debug build 与 `git diff --check` 通过 | 待提交；Phase 4 完成，下一步 NP-501 |
| 2026-07-16 | NP-501 | Done | 生产 AppKit collection item 的单一照片 AX group 现完整暴露 filename label、动态 selected 属性、由选中/收藏/评分组成的 value，以及尺寸、原片可用性和主动作说明；cell 复用与选择变化会同步刷新语义并清理旧值。新增标准 `NSAccessibilityPressAction`，复用与双击相同的 viewer 打开路径；中英文无障碍文案同步补齐。元数据/Press 单测 2/2、真实签名 Import AX UI 1/1、Debug build、string catalog 编译及 `git diff --check` 通过；首次 UI 运行仅因遗留 debugserver 阻塞旧进程终止，清理后原样重跑通过 | 待提交；下一步 NP-502 |
| 2026-07-16 | NP-502 | Done | 生产 AppKit collection view 通过现代 `pasteboardWriterForItemAt` 为每个拖动项发布标准 `public.file-url`，Finder 侧 operation mask 固定为 Copy，writer 不接收目标路径且不会移动/修改图库源文件。原生多选会话逐项生成 writer 并使用系统 pile formation，取消/失败恢复起始位置；`NSCollectionViewItem` 的主 image/text outlets 生成标准照片与文件名拖动预览，不包含自绘 cell chrome。不可用、缺失或非 file URL 不允许起拖，collection view 自身导出的 URL 不会被重新导入。单张/双张 pasteboard Finder-compatible round-trip 与源文件保留测试 3/3、真实签名网格/AX UI 1/1、Debug/test build 及 `git diff --check` 通过 | 待提交；下一步 NP-503 |
| 2026-07-16 | NP-503 | Done | 将生产 AppKit 照片上下文菜单扩充为打开、动态收藏/取消收藏、0–5 星评分、左右旋转、分享、加入/移出相簿、显示信息、Finder 定位、条件式重新定位原片和删除。右击未选照片会建立单选，右击已选照片保留批量选择；收藏、评分、旋转、分享、相簿、Finder 与删除均复用工具栏/GridViewModel action，信息动作进入查看器并打开原生 inspector。菜单结构与回调单测 4/4、真实签名菜单/收藏状态 UI 1/1、Debug build、string catalog、static gate 与 `git diff --check` 通过 | 待提交；下一步 NP-504 |
| 2026-07-16 | NP-407 | Done | 第一轮统一 shared symbol token、语义状态色、基础 ControlGroup 和菜单内容；NP-407.1 随后完成实机渲染收敛并关闭剩余问题。Library、Viewer 与回收站现共享同一原生 toolbar 视觉合同 | 待提交；下一步 NP-504 |
| 2026-07-16 | NP-407.1 | Done | 将 toolbar 样式拆为 Button 与 Menu 两条路径：普通 Menu 显式使用 primary tint，只有活动筛选/已收藏保留 accent；移除施加在整个 control 上的固定 28pt frame，改用 regular intrinsic sizing、15pt monochrome symbol 与 medium image scale。Viewer 一级缩放收敛为连续的缩小/放大 ControlGroup，Fit 与 1:1 移入 More 的缩放子菜单；删除重复的 principal 日期/计数，只保留窗口标题。通过“电脑”插件对真实签名 Library/Viewer 实机检查，确认误蓝、尺寸、背景和重复信息均已收敛。Viewer action 单测 2/2、工具栏往返 UI 1/1、100 次混合导航压力 UI 1/1、Debug/signed build、string catalog、static gate 与 `git diff --check` 通过；首次压力启动仅因实机验收遗留 debugserver 持有旧进程，清理后原样重跑通过 | 待提交；下一步 NP-504 |
| 2026-07-16 | NP-407.2 | Done | 针对活动窗口截图仍存在的图标光学尺寸与 Control Background 不一致继续结构性收敛：移除 shared toolbar modifier 对 SF Symbol 的 15pt 字号和 medium image scale 强制，交回 AppKit 按原生 control metrics 渲染；将 Library 选择动作从单个 ToolbarItem 内的外层 HStack 拆为三个真实 NSToolbar item，其中收藏/评分/分享保持连续 ControlGroup，更多与删除独立；Viewer 分享/收藏明确组成连续一级 ControlGroup。Computer Use 对真实签名 Library/Viewer 检查确认 AX 工具栏边界与可见背景分组一致，图标光学大小明显收敛。Viewer action 单测 2/2、工具栏往返 UI 1/1、Debug/signed build 与 `git diff --check` 通过 | 待提交；下一步 NP-504 |
| 2026-07-16 | NP-407.3 | In Progress | 依据连续截图复核确认两个结构性根因：仅使用 fixed/flexible `ToolbarSpacer` 仍会让 macOS 26 把缩略图页聚合为一整条 shared Glass；在自定义外层 Glass 内继续嵌套带背景的原生控件又会形成圆形/胶囊混杂。最终引入 `PhotosToolbarCluster`，每个语义组只由外层拥有一层 adaptive Glass，组内按钮使用统一 32×32pt 命中单元；一级 SF Symbols 统一为 14pt/16×16 画布并仅做 0.90–1.07 光学校准，Menu indicator 全部隐藏。Library 收敛为 View、Zoom、Filter+Sort、Favorite+Share+More、Delete、Search；Viewer 保留原生 Zoom 与 Share+Favorite 连续组，Rotate、Info、More 独立。组间只用系统间距表达层级，明确取消竖向分隔线。最新签名 App 视觉确认无贯穿底板、无嵌套底板、Delete/Search 分离且图标尺寸收敛；AX 确认缩小/放大、分享/收藏标签各自正确并保持真实 Button/Menu/ControlGroup。Debug/signed build 与 Computer Use 视觉/AX 验收通过；既有 Viewer action 单测 2/2、static gate、`git diff --check` 已通过；定向 XCUITest 仍因 runner 停在 `waiting for workers to materialize` 而暂不标 Done | 恢复 XCUITest runner 后原样重跑；通过即关闭 NP-407.3 并恢复 NP-504 |
| 2026-07-16 | NP-407.3 | Done | 用户确认关闭。最终交付为单一语义组单一背景、14pt/16×16 图标合同、32×32pt 组内命中单元、隐藏 Menu indicator、Delete/Search 分离、Viewer 原生连续组与无竖向分隔线；Debug/signed build、Viewer action 单测 2/2、static gate、`git diff --check`、Library/Viewer 视觉与 AX 验收通过。此前 runner 未执行的定向 XCUITest 作为环境记录保留，不再阻止用户确认的关闭决定 | 已关闭；转入 NP-407.4 |
| 2026-07-16 | NP-407.4 | In Progress | 运行态确认窗口级 `.inspector` 被提升为 supplementary column，背景和分隔线延伸至 unified toolbar；AX toolbar 仍可操作，但视觉边界不符合目标。双击复现确认鼠标下内容明显漂移；代码根因为 Image 左上角局部坐标直接传入以画面中心为原点的 `panOffset` 数学模型，现有单测只覆盖已规范化坐标后的 `applyZoom` | 改为内容区 split inspector；补双击坐标转换、pan clamp 与左上/中心/右下锚点回归；完成签名 App 实机检查 |
| 2026-07-16 | NP-407.4 | Done | 将窗口级 `.inspector` 改为 Viewer 内容区内的 SwiftUI `HSplitView`，Inspector 保留 280/300/340pt 宽度合同、系统拖拽 divider、关闭按钮与独立 AX container，背景和分隔线不再进入 unified toolbar。双击缩放新增左上原点到中心原点的坐标转换，按实际显示尺寸计算并 clamp pan；左上/中心/右下三点锚定及边缘 clamp 单测通过。签名 App 实测人物手中花朵处双击前后保持在同一指针位置，Inspector 顶边严格位于 Toolbar 底边之下。定向单测 11/11、Inspector 内容边界 XCUITest 1/1、Debug/signed build 与视觉/AX 复核通过 | 已关闭；已按主计划领取 NP-504，先补实机基线与验收矩阵 |
| 2026-07-16 | NP-407.3 | In Progress | 用户截图确认 Viewer 左侧 Back 仍由普通 `.navigation` `ToolbarItem` 生成较大的独立系统底板，而右侧 Rotate、Info、More 已使用 32×32pt `PhotosToolbarCluster`。NP-407.3 的“所有一级图标统一”目标包含 Back，但此前实现与验收矩阵只枚举了右侧动作，形成漏覆盖 | 暂停 NP-504；让 Back 保留 navigation placement 和真实 Button/AX 语义，同时复用统一单按钮 Glass cluster，并补按钮尺寸 UI 回归与签名 App 视觉检查 |
| 2026-07-16 | NP-407.3 | Done | Back 从普通 `.navigation` `ToolbarItem` 收敛为同 placement 的 `PhotosToolbarGroupItem` 单按钮 cluster，复用 14pt/16×16 图标画布、32×32pt 命中单元和单层 interactive Glass；未改变 dismiss、Help 或 `viewerToolbarBack` AX 语义。签名 App 视觉确认 Back 与 Info/More 使用一致的紧凑圆形背景；Viewer action 单测 2/2、Back/Info 宽高一致与工具栏往返 XCUITest 1/1、signed build、static gate、`git diff --check`、视觉/AX 检查通过 | 漏覆盖已关闭；恢复 NP-504 |
| 2026-07-16 | NP-504 | In Progress | 签名 App 深色复杂照片基线确认：当前自定义 AppKit cell 仅以 3pt accent border 表达 selection；键盘焦点没有独立视觉或 AX token；Viewer 返回锚点被折叠为普通 selection；不可用文件只依赖小型警告徽章。最小复现为 Viewer 返回后观察已选照片，再用指针选择另一张并尝试键盘焦点切换；现有截图和 AX 树无法区分 selection、focus 与 viewer current。实现矩阵确定为 selection=accent 外框、focus=系统 focus 色/已选时高对比内环、viewer current=eye 徽章、unavailable=降低图像强调度+橙色警告徽章，全部同步 AX value | 先实现集中式 visual state 与组合优先级；补单元/UI 回归，再做浅色、深色、复杂背景和 AX 实机检查；Increase Contrast 使用系统语义色与对比度状态单测覆盖 |
| 2026-07-16 | NP-504 | Done | 新增集中式 `NativePhotoCellVisualState`，将 selection、keyboard focus、Viewer current、unavailable 拆为可独立组合的状态：3pt accent 外框、系统 focus 外环/已选高对比内环、左下 eye 图形徽章、降低图像强调度与右上橙色警告徽章，四者同步进入 AX value。Viewer current 改在 `exitImmersive` 返回 Library 后发布，修复直接打开后返回丢徽标的观察时序；窗口级方向键继续复用既有导航，仅额外发布 `keyboardFocusedPhotoID`，鼠标 selection 会清除该状态，不提前实现 NP-507。签名 App 在深色复杂照片上确认 Viewer current 与 selection 分离、鼠标不误报 focus、方向键后白色内环与“键盘焦点”AX token 同步；Aqua、Dark Aqua 与两种 Increase Contrast appearance 的系统语义色解析回归通过。定向单测 25/25、隔离三图 Viewer/Library 压力与 AX UI 1/1、Debug/signed build、release gate 8/8、SwiftUI lint 与 `git diff --check` 通过 | 已关闭；下一步 NP-505 |
| 2026-07-16 | NP-505 | In Progress | 签名 App 辅助功能基线确认“图库 / 相簿 / 标签”等分组标题只暴露为 generic row：没有 expanded/collapsed value，没有 expand/collapse secondary action；相簿/标签的加号只由鼠标 hover 控制可见性，AX 树中没有稳定添加入口。代码同时使用固定 0.12 秒旋转动画，尚未服从 Reduce Motion | 先把分组标题改为可聚焦 disclosure 语义，补状态、默认/显式动作和 Left/Right、Space/Return 键盘路径；让添加按钮在 hover、键盘焦点和 VoiceOver 下可发现；随后补 UI/AX 回归并完成四种外观实机检查 |
| 2026-07-16 | NP-505 | Done | 用 macOS 14+ 原生 `Section(isExpanded:content:header:)` 取代 header 内的自绘 chevron、固定 0.12 秒动画和手工 disclosure 语义。签名 App AX 树现直接报告 `expanded/collapsed`，并暴露系统 `Collapse/Expand` secondary action；Computer Use 原样执行 Collapse 后子项消失、执行 Expand 后恢复。相簿/标签继续保留 Photos 式 hover 加号与键盘聚焦显形，同时在 File 菜单补齐持久“新建相簿…/新建标签…”入口，避免键盘和 VoiceOver 依赖 hover；UI 回归实际点击“新建标签…”并确认进入既有创建 alert。原生 Section 不再硬编码颜色、焦点环或动画，自动服从浅色、深色、Increase Contrast 与 Reduce Motion。侧栏相关 XCUITest 4/4、键盘快捷键回归 7/7、Debug/signed build、release gate 8/8、static gate 与 `git diff --check` 通过 | 已关闭；下一步 NP-506 |
| 2026-07-16 | NP-504 | Correction Done | 用户复核指出 Viewer 返回后的左下眼睛徽章不属于照片属性，且与系统选中态重复。删除 `lastViewedPhotoID`、`viewerCurrentPhotoID`、cell `isViewerCurrent`、`eye.fill` badge、对应 AX value 与本地化文案；`exitImmersive` 继续原子保留单选和 `scrollAnchorPhotoID`，因此返回照片仍会被选中并滚动到可见区。修订 UI 回归要求返回 cell 包含“已选中”且不包含“当前查看照片”；定向单测 27/27、签名 Viewer 返回 XCUITest 1/1、Debug/test build、static gate 与 `git diff --check` 通过。无签名 runner 两次在连接前被系统 SIGKILL，改用项目既有本地签名路径后原样执行成功 | 设计勘误已关闭；下一步 NP-506 |
| 2026-07-17 | NP-506 | Done | `NavigationSplitView` 侧栏宽度改为 190/220/420pt 原生 min/ideal/max 合同，ideal 从已持久化的 `sidebarColumnWidth` 恢复；用户拖动系统 divider 后仅在合法范围内回写宽度，窄屏仍由 500pt 主内容下限保护。相簿/标签长名称保持单行尾部截断，并通过 Help 暴露完整名称。宽度策略与既有网格策略单测 19/19、随机唯一长相簿名签名 UI 1/1、Debug/test build 与 `git diff --check` 通过 | 已关闭；转入 NP-507 |
| 2026-07-17 | NP-507 | Done | 保留 `NSCollectionView` 原生 item 点击与 Finder 拖出路径，在空白区增加实时 marquee：普通框选替换、Command 框选扩展，空白点击清除；为指针选择保存窗口内瞬态 anchor，修复 diffable/binding 同步下 Shift 点击退化为单选；普通、Command、Shift 点击的最终 index path 作为稳定模型锚点。AppKit 键盘导航结果现将 selection 与独立 keyboard focus 一起回写 SwiftUI，AX value 同步“键盘焦点”。交互/多选/模型/拖出/AX 定向单测 45/45，三图签名 UI 覆盖普通、Command、Shift、空白、框选、方向键 1/1，既有导入/AX UI 1/1，Debug build、static gate、SwiftUI lint 与 `git diff --check` 通过 | 已关闭；进入 Phase 6，从 NP-601 开始 |
| 2026-07-17 | NP-601–NP-602 | Done | Main 与独立 Settings scene 共用 `AppPresentationEnvironment`，locale、preferred color scheme、tint 均由同一 `Settings` 持久化真相源派生；Commands 与 Phase 6 可见 Text/Button/Menu/help/a11y 文案收敛到 Copy/String Catalog，i18n advisory 从 35 降为 0。新增文案均具备简中、繁中、英文值，三语言签名 UI smoke 1/1 与 catalog dry-run 通过 | 已关闭；进入 NP-603 |
| 2026-07-17 | NP-603–NP-605 | Done | Settings 移除外层 scene padding，统一 540×420pt 最小尺寸、8pt 行距、12pt label/control 间距与收紧的 segmented/slider 宽度；搜索框使用 140/220/260pt min/ideal/max 策略与 AppKit compression/hugging priority，最小窗口由系统 overflow 承接；删除自制 `VisualEffectMaterial`，使用系统 material，Viewer、Inspector、toast、timeline 动效统一服从 Reduce Motion。策略/设置定向单测 5/5，最小窗口既有回归合同保持 | 已关闭；进入 NP-606 |
| 2026-07-17 | NP-606 | Done | 新增 `PHOTOS-VISUAL-BASELINE-CHECKLIST-2026-07-17.md`，固定环境、Photos 对标规则与六景矩阵；签名 UI 以目标窗口元素而非整个桌面为捕获对象，使用确定性非私人几何 fixture，自动保留 Library 默认/选择、Viewer、Inspector、Settings、Recently Deleted 六张截图，2/2 通过并人工复核；最终结果位于 `/tmp/ImageGallery-Phase6-signed/Logs/Test/Test-ImageGallery-2026.07.17_02-25-28-+0800.xcresult`。Phase 6 整体通过 Debug/test build、static gate、SwiftUI lint、release gate 8/8、String Catalog compile 与 `git diff --check` | Phase 6 已关闭；下一任务 NP-701 |
| 2026-07-17 | Phase 6 复审 | Reopened | 独立审查确认 NP-506/507 可保留，但 Phase 6 尚有四类验收缺口：`static let String(localized:)` 无法随 `.environment(locale)` 运行中刷新；panel/enum/navigation/toast 仍有可见中文硬编码；最小窗口 toolbar 行为未以签名 UI 验证；Aqua/Dark Aqua/Increase Contrast/Reduce Motion 矩阵缺可复现证据 | 恢复 NP-601、NP-602、NP-604、NP-605 为 In Progress；修复后重跑 Phase 6 Gate，再转 NP-701 |
| 2026-07-17 | Phase 6 复审勘误 | Done | 语言改为“保存后下次启动生效”的冻结 launch-language 合同，Main/Settings/Commands 不再半切换；补齐 panel、navigation、table、markup、toast/error、启动失败与导入窗口标题的 Copy/String Catalog，i18n gate 296 个 production Swift 文件 0 issue。Library 将 Search 以 trailing confirmation placement 提前声明，最小宽度仍保留 140–260pt Search，低频项由 macOS 原生“更多工具栏项”overflow 承接，无覆盖内容。测试专用 appearance override 生成并人工确认 Aqua/Dark Aqua，Increase Contrast/Reduce Motion 亦生成独立附件。定向单测 6/6，签名 Phase 6 UI 5/5，最终 appearance UI 1/1，static gate、release gate 8/8、String Catalog compile 与 `git diff --check` 通过；最终外观证据 `/tmp/ImageGallery-Phase6-final/Logs/Test/Test-ImageGallery-2026.07.17_08-34-30-+0800.xcresult` | Phase 6 再次关闭；当前任务 NP-701 |
| 2026-07-17 | Phase 6 最终复审 | Reopened | 全量对照 production 中 766 个 `String(localized:)` 实际引用 key 后，确认尚有 173 个缺 en、347 个缺 zh-Hant；现有 inline i18n scanner 0 issue 只能证明硬编码形态已清理，不能支撑“所有生产可见 Copy 三语无混用”。另明确分离证据：签名 Phase 6 UI 5/5 位于 `/tmp/ImageGallery-Phase6-final/Logs/Test/Test-ImageGallery-2026.07.17_08-25-53-+0800.xcresult`；最终 Aqua/Dark Aqua/Increase Contrast/Reduce Motion 1/1 位于 `/tmp/ImageGallery-Phase6-final/Logs/Test/Test-ImageGallery-2026.07.17_08-34-30-+0800.xcresult` | 恢复 NP-602 为 In Progress；先建立 referenced-key 三语完整性门禁并清零缺口，再关闭 Phase 6 |
| 2026-07-17 | NP-604 最终验收补强 | Done | 最小支持宽度下真实展开 macOS 原生“更多工具栏项”，确认 Search 仍保持 140–260pt、未覆盖首个缩略图，并从 overflow 实际发现低频操作“在 Finder 中显示”；消除只验证 overflow 按钮存在、未验证其中功能可达的逃逸分支。签名 UI 1/1 通过，结果位于 `/tmp/ImageGallery-Phase6-toolbar-correction/Logs/Test/Test-ImageGallery-2026.07.17_08-54-57-+0800.xcresult` | NP-604 保持 Done；继续 NP-602 |
| 2026-07-17 | NP-602 / NP-605 复核 | In Progress | 新增 `scripts/localization-catalog-audit.py`，按 production 实际 `String(localized:)` 引用输出缺失语言值；当前结果为 en 缺 173、zh-Hant 缺 347、总计 520，尚不可启用零缺口 gate。审计已作为 static workflow 的 advisory 项运行，并以合同测试证明 `--check` 会对 production 引用缺值失败、不会被未引用 Catalog 债务误伤；static contract 13/13、static gate 通过。Aqua/Dark Aqua 已有可辨别证据，但 `-NSIncreaseContrast YES` / `-NSReduceMotion YES` 启动参数本身不能证明对应系统辅助状态确实生效，因此 NP-605 不再提前标记完成 | 先清零 NP-602；随后以应用实际消费的状态和可观察结果收口 NP-605，再运行完整 Phase 6 Gate |
| 2026-07-17 | NP-602 | Done | 为 production 实际引用的 Catalog key 补齐 en 173 项、zh-Hant 347 项；繁中迁移使用 macOS ICU 字符转换并施加既有 macOS 术语表与关键文案人工覆盖，所有格式占位符保持一致。`localization-catalog-audit.py --check` 当前为 0 missing，并已从 advisory 升级为 static gate；Catalog JSON、`xcstringstool` 三语言 dry-run、static contract 13/13、static gate 与 `git diff --check` 通过。三语言签名 launch smoke 1/1 通过，证据位于 `/tmp/ImageGallery-NP602-final/Logs/Test/Test-ImageGallery-2026.07.17_09-13-42-+0800.xcresult` | NP-602 已关闭；转入 NP-605 辅助显示模式验收收口 |
| 2026-07-17 | NP-605 / Phase 6 | Done | AppDelegate 通过同一 `AccessibilityDisplayPreferencePolicy` 消费 `NSWorkspace` 的 Reduce Motion / Increase Contrast 状态，并用应用内通知让已显示的 AppKit grid cell 实时刷新；隔离 UI-test override 只在有效 Debug UI 测试配置中生效。Reduce Motion 会使共享 animation tokens 返回 nil，Viewer 入场也复用同一策略；Increase Contrast 会将自定义 AppKit grid 的 selection 3→4pt、focus 3→4pt / 1.5→2.5pt。测试态 AX 证据明确报告实际解析状态，辅助显示截图选择首图并人工确认终态。按用户复核在“通用”设置新增系统 segmented 外观入口“跟随系统 / 浅色 / 深色”，选择即时生效且关闭重开后保持。定向策略/视觉单测通过；最终签名 Phase 6 UI 5/5、Catalog 0 missing、static gate、SwiftUI lint、release gate 8/8 与 `git diff --check` 通过；最终结果 `/private/tmp/ImageGallery-Phase6-reviewed-final/Logs/Test/Test-ImageGallery-2026.07.17_09-59-30-+0800.xcresult` | Phase 6 关闭；当前任务转为 NP-701 |
| 2026-07-17 | NP-701 | Done | 新增严格隔离的 Release 大图库协议与 `prepare-phase7-library.sh`：仅接受 10k/50k，固定 schema v1 / seed 701，生成 32 个相簿、24 个标签、12 个 1920×1080 JPEG variant，并以硬链接提供每张照片唯一 URL；确定性 UUID、时间、评分、标签、相簿、重复/回收站分布进入 SHA-256 logical digest。生成根必须是应用容器 `PerformanceRuns` 的 UUID 子目录，且同时要求显式环境变量与专用 defaults suite。首次单 `ModelContext` 50k 在 28,323 张附近退出，修正为每 500 张独立上下文后完成 50k。Release 应用重新打开并验证 SwiftData 实体数、原图路径数和 digest：10k=`73209b0c…a82729`，50k=`5fa49a72…00652`；合同测试 4/4、Release build 与 `git diff --check` 通过 | NP-701 关闭；转入 NP-702 Release Instruments 基线 |
| 2026-07-17 | NP-702 | Done | 使用固定 10k/50k fixture 记录当前 Release 的 App Launch、Time Profiler、Activity Monitor/RSS 与冷缩略图缓存；10k/50k 首帧约 157.5/158.9ms。50k 稳态 filter/scroll/resize/viewer 主线程运行 CPU 分别为 284/279/281/283ms；physical footprint/RSS 峰值为 506.5/838.2MiB。冷缓存 54 张 decode 平均 1.713ms、最大 7.837ms。统一日志 archive 损坏导致 signpost 表为空，使用不含用户数据的隔离聚合 JSON 补齐；正式 Release 不为 Allocations 注入改签 | 基线与环境限制写入 `PHASE7-PERFORMANCE-BASELINE-2026-07-17.md`；转 NP-703 |
| 2026-07-17 | NP-703 | Done | 分段聚合确认 50k 根视图深 `PhotoMetadataSnapshot` 在同一场景构建 3 次、累计 1,455.2ms；AppKit grid ID/Photo 字典构建 13 次、累计 249.6ms；可见集合最大 82.6ms；文件记录 fetch/scan 为 1,143.3/1,430.5ms。启动回收站清理仅 5.1ms，不命中瓶颈 | 只领取深快照、重复 grid 映射与主线程文件 fetch 三项进入 NP-704；不修改回收站清理，不提前分页 |
| 2026-07-17 | NP-704 | Done | 深元数据复制改为 query 身份快照，并补齐 Viewer 相簿移动、相簿改名、标签改名的显式缓存 invalidation；grid 以 `visiblePhotosRevision` 仅在集合变化时构建 ID/Photo/index，selection 由全量遍历改为按 ID 查索引；文件 fetch+scan 移至独立 utility `ModelContext`。50k filter 主线程 CPU 284→142ms（-50.0%）、快照 1,455.2→74.2ms（-94.9%）、grid map 13→2 次、physical footprint 506.5→453.1MiB。Release build、定向回归 85/85、static gate 通过 | 指标和功能均通过；转 NP-705 |
| 2026-07-17 | NP-705 / Phase 7 | Done | 10k/50k 各取 3 次应用内聚合样本中位数，建立 `PHASE7-PERFORMANCE-BUDGET.json`：相对阈值为基线×1.30，并有绝对安全预算；默认 advisory，只有同环境、至少三样本时显式 `--check` 阻断。预算 checker 合同 3/3，两种规模实测 `--check` 均通过。手工 Gate：50k footprint/RSS <600/950MiB，filter/scroll/viewer 主线程 CPU <250/350/350ms，冷 decode 平均/最大 <3/12ms，grid apply <8ms | Phase 7 关闭；当前任务转 NP-801 完整回归矩阵 |
| 2026-07-18 | NP-309.1 | Done | 失败回归确认旧 44pt 常量在 NP-311 的 50pt 档下会使侧边栏展开进入临时减列分支。现按 500pt 主内容最小宽度、420pt 侧边栏最大宽度、当前档位、间距与 inset 动态计算紧急下限；目标列数只由初始布局/用户缩放改变，极窄时的有效列数不写回目标。五档×三间距×三侧栏宽度定向单测、完整 `SidebarGridResizeTest` UI 回归、Release build、static gate 与 `git diff --check` 通过 | NP-309.1 关闭；当前任务恢复 NP-801 |
| 2026-07-19 | NP-801 / Phase 8 | Done | 在当前生产路径上完成发布回归：修复 Viewer 左滑被子层缩放/平移手势吞掉的竞争，补充 100 次 Viewer 导航状态压力，并清理缩略图默认档位、Lazy Grid 可见项与 macOS 临时上下文菜单的旧测试假设。最终 Debug 单元 866/866、UI 37/37、Release build、private-accessor gate、i18n 0 issue、Localization Catalog 0 missing、release gate 8/8、Phase 7 性能预算合同 3/3 与 `git diff --check` 通过；UI 结果 `/tmp/ImageGallery-NP801-Final-UI-3.xcresult`，单元结果 `/tmp/ImageGallery-NP801-Final-Unit-2.xcresult` | NP-801 关闭；当前任务转 NP-802 |
| 2026-07-19 | NP-802 / Phase 8 | Done | 将 `README.md`、`ARCHITECTURE.md`、`TESTING.md`、`HANDOFF.md`、`docs/ROADMAP.md` 与 `docs/TROUBLESHOOTING.md` 重构为当前生产路径：统一 MainWindowMode/toolbar、Native grid 输入边界、nominal thumbnail tier → target columns → effective width、journal/staging、Viewer、当前测试矩阵与安全排障说明；ROADMAP/HANDOFF 不再复制执行队列。本地 Markdown 链接全部可解析，点名脚本/类型存在；三组无上下文读者分别对架构、操作/安全、任务路由两轮复审后无阻断。static gate、i18n 0 issue、Catalog 0 missing、release gate 8/8 与 `git diff --check` 通过 | NP-802 关闭；当前任务转 NP-803 |
| 2026-07-19 | NP-803 / Phase 8 | Done | 删除空 `Copy+Settings.swift`、4 个零调用 a11y Copy 及 String Catalog 项、旧 `Palette` 兼容跳板和失效的当前架构审计；缩略图占位色收敛到 `Surface.thumbnailPlaceholder`，App Accent environment 拆为独立责任。旧 regex `access-scan.py` 在可编译基线上误报 24 HIGH/125 total 且依赖 16 条源码豁免，已连同豁免和 advisory 入口移除，改以编译器、private-accessor、bug-scan 与回归为准。偏好清理、旧导入位置、最近项 URL 和 schema 迁移仍有明确 owner，保留不动。扫描器契约 12/12、static/i18n/Catalog/bug-scan、release gate 8/8、Debug 单元 866/866、UI 37/37、Release build 与 `git diff --check` 通过；结果 `/tmp/ImageGallery-NP803-Unit.xcresult`、`/tmp/ImageGallery-NP803-UI.xcresult` | NP-803 关闭；当前任务转 NP-804 |
| 2026-07-19 | NP-804 / Phase 8 | Done | 依固定 fixture 重新捕获并逐张验收 Library 默认/选中、Viewer、Viewer + Inspector、Settings、Recently Deleted、Aqua、Dark Aqua、Increase Contrast 与 Reduce Motion 共 10 张证据。未发现未解释 P1/P2；接受三项 P3：Search 长占位可压缩截断、Viewer 保留同窗口侧栏、Settings 信息密度高于 Photos。完整审查见 `NP-804-FINAL-PHOTOS-AUDIT-2026-07-19.md`，证据位于 `evidence/NP-804/`。固定矩阵 5/5、static/i18n/Catalog/bug-scan、release gate 8/8 与 `git diff --check` 通过；完整功能边界继承 NP-801/NP-803 的 866 单元 + 37 UI 基线 | NP-804 关闭；当前任务转 NP-805 |
| 2026-07-19 | NP-805 / Phase 8 | Blocked | 成功生成版本 1.0 (1) 的 universal arm64+x86_64 Release archive；ad-hoc + Hardened Runtime 临时安装副本通过严格签名校验，DMG 校验、挂载、重新复制与隔离 Release 启动通过，SHA-256=`c78e4abd1b9428d02b48a91b7874ae47542c0d5b11cc183af8081107b01a7ba7`。修复 release workflow 的失效 Team ID 提取、未初始化临时 keychain 密码、缺失 secrets 预检、archive 后签名验证及 dry-run 发布泄漏；release gate 8/8、static/i18n/Catalog、bug-scan、YAML parse 与 `git diff --check` 通过。完整记录见 `NP-805-RELEASE-CANDIDATE-2026-07-19.md` | 本机 0 个 Developer ID 身份且无 Apple 公证凭据；等待配置 6 个 GitHub Secrets 后执行 dry run、正式 notarize、staple 与 Gatekeeper 验证 |
| 2026-07-19 | 产品完成度复审 / 计划重排 | Done | 使用当前代码重新运行 Library/Selection/Viewer/Inspector/Settings/Recently Deleted 六景隔离 UI 基线，2/2 通过并逐张检查。确认视觉与基础管理路径已成熟，主要完成度缺口转为长期数据可信度：整库备份恢复、拍摄时间/元数据真相源、照片多相簿关系、可解释健康修复和重复图比较清理。按用户决定将正式发布后移，新增 Phase 9 NP-901–NP-905，NP-805 转入 Phase 10 Pending；审查见 `PRODUCT-COMPLETENESS-AUDIT-2026-07-19.md` | 当前任务转 NP-901；不在本阶段加入人脸识别、云同步或完整 RAW 编辑等高风险范围 |
| 2026-07-20 | NP-902.1 | Done | 复用 V2 `Photo.note` 在 Viewer Inspector 增加全宽多行备注；650ms 防抖自动保存，失焦/切图/关闭立即提交；保存失败恢复最后成功值，共享撤销/重做均再次落盘，保存后立即刷新普通搜索。主窗口与 Viewer 快捷键在文本输入时统一让出焦点，解决空格被“打开/切换照片”抢占，同时保留 Viewer Space 切换。持久化/搜索/撤销/失败回滚定向单测 16/16，Viewer 备注重开+返回搜索 UI 1/1，Release build、static gate、Catalog 0 missing 与 `git diff --check` 通过；结果 `/tmp/ImageGallery-NP9021-Unit2.xcresult`、`/tmp/ImageGallery-NP9021-UI7.xcresult` | NP-902.1 关闭；当前任务转 NP-901 |
| 2026-07-20 | 工作区整合 | Done | 先将 278 个文件的当前树保存为安全快照 `codex/worktree-safety-2026-07-20` / `91665b77`，再从 `e49df753` 建立独立 worktree，按产品代码与测试、质量/性能工具、发布自动化、项目文档和 16 张视觉证据拆分正式历史。整合树与快照的产品文件一致，只排除本地历史 `HANDOFFtmd` 并收口三份文档的状态/空白。最终单元 870/870、UI 37/37、工具契约 15/15、Release build、static gate、Catalog 0 missing、release gate 8/8 与 `git diff --check` 通过；结果 `/tmp/ImageGallery-Consolidation-Unit.xcresult`、`/tmp/ImageGallery-Consolidation-UI.xcresult` | 正式整合分支 `codex/worktree-consolidated-2026-07-20`；安全快照保留；当前任务仍为 NP-901 |

## 8. 当前执行入口与任务队列

本节是后续每一轮工作的唯一入口。若本节与第 7 节的历史“下一步”不同，以本节为准。

### 8.1 当前任务：NP-901 图库备份、恢复与迁移

**状态：Pending / Ready**

**NP-901 图库备份、恢复与迁移**。交付自描述的版本化图库包，将数据库、托管原片、必要设置与 manifest 纳入同一个可校验边界。创建与恢复前需完成空间预检，过程需有进度、取消、失败回滚与恢复报告。

验收必须在隔离图库执行“备份 → 清空测试环境 → 恢复 → 逐项校验”，并比对原片、相簿、标签、评分、备注、回收站状态和哈希。取消、磁盘空间不足或备份包损坏均不得改变当前图库。

### 8.2 下一任务：NP-902.2

NP-901 通过后进入 **NP-902.2 拍摄时间与元数据真相源剩余范围**，持久化拍摄时间、原始时区/文件创建时间与核心 EXIF 摘要，统一导入、时间线、排序、搜索和 Inspector 的数据来源。

### 8.3 后续队列

在没有新增 P0/P1 风险或用户显式调整主计划的情况下，顺序固定为：

1. NP-901：图库备份、恢复与迁移。
2. NP-902.2：拍摄时间与元数据真相源剩余范围。
3. NP-903：多相簿关系与批量归档。
4. NP-904：图库健康检查与修复中心。
5. NP-905：重复照片比较与安全清理。
6. NP-805：在增强阶段全量回归后形成正式发布候选。

任何插队、拆分或新增任务都必须先修改本节和第 4 节状态表，再开始实现。
