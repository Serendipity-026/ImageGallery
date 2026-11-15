# ImageGallery 桌面体验与质量升级计划

> 版本：1.0
>
> 建立日期：2026-09-12
>
> 状态：Active
>
> 执行阶段：Phase 14
>
> 任务状态与领取顺序以 [`PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md) 为唯一事实源；本文负责 Phase 14 的范围、验收与证据合同。

## 1. 目标

本阶段不扩展照片能力和数据模型，集中把现有桌面端打磨为一套可预测、统一、稳定的 macOS 操作体验：

- 同一动作在工具栏、菜单栏、右键菜单和快捷键中含义一致。
- 单击、双击、多选、返回、取消、恢复和永久删除符合常见桌面软件习惯。
- 图库、相簿、标签、查看器、最近删除和设置使用统一的布局、间距与信息层级。
- 窄窗口、侧边栏、检查器和工具栏 overflow 不挤压核心内容或造成跳变。
- 先恢复测试与本地化可信基线，再优化性能；“流畅”必须有可复现数据和实机证据。

## 2. 当前判断与基线

2026-09-12 的代码、测试与真实界面复核形成以下起点：

| 范围 | 当前结果 | Phase 14 含义 |
|---|---|---|
| Debug 构建与启动 | 通过 | 可以继续在当前架构上收口，不需要重写 |
| 静态与本地化门禁 | 未通过；String Catalog 有 95 个英文或繁体中文缺失值 | 先补齐文案，恢复门禁可信度 |
| 单元/集成测试 | 发现 8 个不同失败点 | 先区分产品回归、测试合同漂移和性能测试中的正确性失败 |
| 图库工具栏 | 搜索、浏览、缩放、筛选、排序和选择动作同时出现，窄宽度下负担偏重 | 改为少量稳定主组与上下文动作 |
| 相簿与标签总览 | 标题、搜索、创建动作和卡片样式不一致；相簿页存在重复标题感 | 建立共用的 collection overview 骨架 |
| Viewer | 侧边栏和检查器同时打开时显著压缩图片 | 建立按可用宽度响应的列显示规则 |
| 最近删除 | 网格与 Viewer 的动作语义不一致；Viewer 仍暴露普通照片动作 | 最近删除上下文只保留恢复、永久删除和导航 |
| Settings | 页面高度利用不均，代码、测试和历史文档中的尺寸合同不一致 | 确定一个真实合同并同步实现、测试和文档 |
| 大图库派生 | 标签计数和相簿封面存在重复全量扫描风险 | 在不改变结果的前提下改为共享索引/单遍派生 |

本阶段开始时保存一份可追溯的基线记录。已知失败不是验收豁免；任务关闭前必须全部解释并清零。

## 3. 不在本阶段处理

- 不新增地图、人物识别、云同步、多人协作或编辑能力。
- 不修改 SwiftData schema、托管原片规则或永久删除事务。
- 不以自定义卡片、浮层或动画替代系统 Toolbar、Sidebar、Inspector、Menu 和原生控件。
- 不顺带恢复 NP-1204–NP-1205、NP-1207–NP-1209。
- 不以 ad-hoc 签名代替 NP-805 所需的 Developer ID、公证和 Gatekeeper 验证。

## 4. 执行顺序

任务严格按下列顺序领取。只有前一项达到完成标准后，下一项才进入 `In Progress`。

| ID | 任务 | 主要结果 | 依赖 | 初始状态 |
|---|---|---|---|---|
| NP-1401 | 恢复可信基线 | 本地化、搜索合同和现有失败全部归因并修复 | 无 | Done |
| NP-1402 | 交互合同统一 | 建立跨页面动作矩阵并统一鼠标、键盘、菜单和焦点行为 | NP-1401 | Done |
| NP-1403 | 工具栏与上下文动作收口 | 稳定主工具栏、选择态动作和窄窗口 overflow | NP-1402 | Done |
| NP-1404 | 浏览与整理页面布局统一 | 相簿、标签、图库标题、搜索、卡片和空状态共用视觉骨架 | NP-1403 | Done |
| NP-1405 | Viewer、Inspector 与最近删除收口 | 自适应列策略、统一查看器 chrome、修正回收站上下文 | NP-1404 | Done |
| NP-1406 | Settings 紧凑布局合同 | 三页尺寸、分组、对齐、滚动和键盘行为一致 | NP-1405 | Done |
| NP-1407 | 大图库性能与运行稳定性 | 消除重复扫描，复核搜索、快照、滚动、缩放和内存预算 | NP-1406 | Done |
| NP-1408 | 辅助功能与三语言验收 | VoiceOver、键盘、辅助显示和三语言完整通过 | NP-1407 | In Progress |
| NP-1409 | Phase 14 最终 Gate | 全量构建、测试、性能、实机矩阵和文档同步通过 | NP-1408 | Pending |

建议工期为单人 3–4 周；以验收结果而不是日期作为任务流转依据。

## 5. 分任务实施与验收

### NP-1401：恢复可信基线

实施范围：

- 补齐 String Catalog 中全部英文与繁体中文缺失值，并检查术语一致性。
- 明确 `searchText` 与 `trimmedSearchText` 的唯一真相源；搜索变更必须使可见结果和缓存同步失效。
- 修复 50k 搜索用例“返回全部照片”的正确性问题，再讨论性能数字。
- 对 Settings 高度、Inspector 行距、时间线选择边框三组差异作产品判断，并同步代码、测试和文档，禁止只改断言求绿。
- 建立 `docs/audit/evidence/PHASE14/NP-1401/` 证据目录，保存命令结果摘要和失败归因。

完成标准：静态/本地化门禁通过；本阶段开始时识别的 8 个不同测试失败全部关闭；Debug 构建和完整 `ImageGalleryTests` 通过；没有静默跳过或放宽现有正确性断言。

完成证据：[`evidence/PHASE14/NP-1401/BASELINE-RECOVERY-2026-09-12.md`](evidence/PHASE14/NP-1401/BASELINE-RECOVERY-2026-09-12.md)。

### NP-1402：交互合同统一

实施范围：

- 建立“页面 × 选择状态 × 输入方式 × 动作结果”矩阵，覆盖图库、相簿、标签、Viewer 和最近删除。
- 固定通用行为：单击选择、双击或 Return 打开、Space 快速查看/打开、Command 多选、Shift 连选、Esc 按上下文逐层退出。
- 同一动作共享可用性、标题、图标、快捷键、撤销和确认规则；菜单栏必须提供工具栏主要命令的等价入口。
- 文本输入获得焦点时，浏览快捷键不得误触；selection 与 keyboard focus 继续保持独立。

完成标准：矩阵中没有无解释差异；每个 P0/P1 行为至少有单元测试或 UI 自动化；用鼠标、键盘和右键完成同一动作得到同一结果。

交互矩阵：[`PHASE14-INTERACTION-CONTRACT-2026-09-12.md`](PHASE14-INTERACTION-CONTRACT-2026-09-12.md)。

完成证据：[`evidence/PHASE14/NP-1402/INTERACTION-CONTRACT-2026-09-13.md`](evidence/PHASE14/NP-1402/INTERACTION-CONTRACT-2026-09-13.md)。

### NP-1403：工具栏与上下文动作收口

实施范围：

- 将常驻工具栏限制为导航/搜索、浏览显示、少量高频动作三个逻辑组，其余动作进入系统 overflow、菜单或上下文菜单。
- 无选择时不保留一排不可用的批量按钮；选中照片后用稳定的上下文动作区呈现收藏、评分、标签、相簿、信息和删除。
- 工具栏状态切换不改变内容区锚点，不导致照片网格上下跳动。
- 验证约 900pt 与产品最小宽度下的 overflow、标签截断、辅助功能名称和键盘入口。

完成标准：常规与选择态层级清楚；所有移出工具栏的动作仍可在菜单或上下文菜单发现；宽窄窗口都不存在重叠、裁切或无法触达的命令。

完成证据：[`evidence/PHASE14/NP-1403/TOOLBAR-CONTEXT-ACTIONS-2026-09-13.md`](evidence/PHASE14/NP-1403/TOOLBAR-CONTEXT-ACTIONS-2026-09-13.md)。

### NP-1404：浏览与整理页面布局统一

实施范围：

- 为图库、相簿和标签总览建立共享页面标题、说明、搜索、创建动作、内容间距、卡片和空状态骨架。
- 消除窗口标题与页面大标题的重复表达；只有页面级主动作使用强调样式。
- 相簿与标签卡片统一封面比例、标题基线、数量信息、选中/悬停/焦点反馈和右键入口。
- 保留系统 Sidebar 的 source-list 外观，不新增装饰容器。

完成标准：三个入口在相同窗口宽度下有一致轴线和节奏；创建、重命名、删除、搜索和空状态均有可预测位置；三语言和长文本不破坏布局。

完成证据：[`evidence/PHASE14/NP-1404/BROWSING-LAYOUT-2026-09-13.md`](evidence/PHASE14/NP-1404/BROWSING-LAYOUT-2026-09-13.md)。

### NP-1405：Viewer、Inspector 与最近删除收口

实施范围：

- 建立 Viewer 可用宽度策略：优先保留图片，空间不足时先收起持久侧边栏，再限制或收起 Inspector；返回图库时恢复原状态。
- 统一 Viewer 标题、返回、翻页、缩放、信息和更多菜单层级；切图与元数据更新不重置用户缩放或平移。
- 最近删除 Viewer 切换为专属上下文，只显示恢复、永久删除、返回和导航；移除收藏、评分、旋转、分享等普通图库动作。
- 恢复后选择与返回位置可预测；永久删除继续显式确认且不可伪装为可撤销操作。

完成标准：侧栏、Inspector、filmstrip 和窄窗口组合无内容遮挡或布局跳变；最近删除网格与 Viewer 动作一致；快速翻页、Esc、恢复和永久删除 UI 回归通过。

完成证据：[`evidence/PHASE14/NP-1405/VIEWER-INSPECTOR-RECYCLE-BIN-2026-09-13.md`](evidence/PHASE14/NP-1405/VIEWER-INSPECTOR-RECYCLE-BIN-2026-09-13.md)。

### NP-1406：Settings 紧凑布局合同

实施范围：

- 以真实三页内容确定一个共享窗口尺寸合同，并同步生产代码、测试和设计文档。
- General、Library、View 使用同一表单轴线、组间距、说明文本宽度和控件对齐。
- 短页面不显空洞，长页面不裁切；确需滚动时只滚内容区，窗口切页不跳动。
- 恢复默认只影响偏好设置，危险维护动作继续独立分组并明确确认边界。

完成标准：三页来回切换尺寸稳定；产品最小窗口、三语言、动态文本和全键盘操作通过；不存在依靠隐藏裁切维持固定尺寸的情况。

完成证据：[`evidence/PHASE14/NP-1406/SETTINGS-COMPACT-LAYOUT-2026-09-13.md`](evidence/PHASE14/NP-1406/SETTINGS-COMPACT-LAYOUT-2026-09-13.md)。

### NP-1407：大图库性能与运行稳定性

实施范围：

- 将标签计数改为单遍聚合；将相簿封面解析改为复用共享 photo-ID 索引，避免每张卡片重复扫描图库。
- 保证搜索、排序、筛选、选择和快照派生只有必要失效；后台预取不得占满可见缩略图解码能力。
- 复跑 10k/50k Release 基线，记录至少三次同环境样本；覆盖首屏、搜索、筛选、相簿/标签总览、快速滚动、窗口缩放和 Viewer 快速翻页。
- 使用 Instruments 或等价采样定位主线程停顿和内存增长；没有证据时不进行大范围架构重写。

完成标准：结果正确性测试先通过；既有 50k 预算不回退。首次建立完整 50k Diffable 网格发生在用户可操作前，启动上限不超过 20ms；已显示网格的后续快照更新继续满足 8ms 上限；新增相簿/标签派生基线可重复且无随卡片数成倍增长的全库扫描；连续操作无崩溃、明显卡死或持续内存增长。

完成证据：[`evidence/PHASE14/NP-1407/PERFORMANCE-BASELINE-2026-09-16.md`](evidence/PHASE14/NP-1407/PERFORMANCE-BASELINE-2026-09-16.md)。

### NP-1408：辅助功能与三语言验收

实施范围：

- 对英文、简体中文、繁体中文逐页检查标题、菜单、工具提示、空状态、确认对话框和截断。
- 使用 VoiceOver 验证阅读顺序、控件名称/值/帮助、选中状态、展开状态和异步结果播报。
- 验证全键盘路径、Aqua、Dark Aqua、Increase Contrast 和 Reduce Motion。
- selection、hover、focus 和 disabled 不得只依赖颜色区分。

完成标准：Localization Catalog 缺失值为 0；关键路径无需鼠标即可完成；VoiceOver 无空标签、重复标签或错误上下文；辅助显示矩阵无阻断问题。

### NP-1409：Phase 14 最终 Gate

实施范围与完成标准：

- 完整执行 [`TESTING.md`](../../TESTING.md) 的静态、本地化、扫描器自测、Unit、UI、Release、发布门禁和差异格式检查，全部通过且 exit code 单独确认。
- 以隔离图库实机重放：全部照片闲置/单选/多选/窄窗，相簿总览，标签总览，普通 Viewer/Inspector/filmstrip，最近删除网格与 Viewer，以及 Settings 三页。
- 保存截图、AX 树、性能样本、测试 result bundle 摘要与已知限制；任何重跑都保留首次失败证据并解释原因。
- 将主计划中的 NP-1401–NP-1409 状态、最近完成项和下一步同步更新后，才可将 Phase 14 标为 `Done`。

## 6. 固定验收矩阵

| 维度 | 必测状态 |
|---|---|
| 内容页面 | 全部照片、相簿总览、标签总览、最近删除 |
| 选择 | 无选择、单选、多选、键盘焦点、搜索输入焦点 |
| Viewer | 普通、Inspector、filmstrip、侧边栏、窄窗口、最近删除 |
| Settings | General、Library、View，页间往返 |
| 窗口 | 常用宽度、约 900pt、产品最小宽度、全屏 |
| 外观 | Aqua、Dark Aqua、Increase Contrast、Reduce Motion |
| 语言 | English、简体中文、繁体中文 |
| 输入 | 鼠标、触控板、键盘、右键菜单、菜单栏、VoiceOver |
| 规模 | 小型隔离 fixture、10k、50k |

## 7. 执行纪律与证据

1. 开始任务时，先在主计划把该任务改为 `In Progress`；同一时间只允许一个当前任务。
2. 先记录失败测试或可重复的界面步骤，再修改实现；视觉任务必须同时保留前后截图。
3. 每项改动限定在本任务范围内；发现独立问题时记录为候选，不跨任务顺手扩张。
4. 测试断言与生产代码冲突时，先依据产品合同判断哪一方正确，并在提交说明中记录理由。
5. 完成任务时保存代码范围、测试结果、实机结果、性能数据和未解决限制；证据目录按任务 ID 命名。
6. 只有完成标准全部满足，主计划状态才能改为 `Done` 并领取下一项。
7. 工作树中的既有修改默认属于用户；不得 reset、checkout 或覆盖与当前任务无关的改动。

## 8. 对标原则

- Apple 的 macOS Toolbar 原则用于约束分组、overflow 和命令可发现性：<https://developer.apple.com/design/human-interface-guidelines/toolbars>
- Apple 的 Sidebar、Focus and Selection、Context Menus 原则用于约束导航、选择/焦点和右键动作：<https://developer.apple.com/design/human-interface-guidelines/sidebars>、<https://developer.apple.com/design/human-interface-guidelines/focus-and-selection/>、<https://developer.apple.com/design/human-interface-guidelines/context-menus>
- Apple Photos 用于校验图库、Viewer 与最近删除的用户预期：<https://support.apple.com/guide/photos/welcome/mac>
- Adobe Bridge 与 Eagle 只作为高密度元数据、工作区和整理动作的参考，不复制其视觉：<https://helpx.adobe.com/bridge/using/workspace.html>、<https://en.eagle.cool/support/desktop/organize>

对标结果必须回到 ImageGallery 的现有产品边界：本地优先、数据可逆、内容优先、渐进披露和原生控件优先。
