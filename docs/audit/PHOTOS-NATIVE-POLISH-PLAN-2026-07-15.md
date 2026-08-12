# ImageGallery macOS Photos 原生化优化执行计划

> 状态：Active
>
> 建立日期：2026-07-15
>
> 最近整理：2026-07-29
>
> 适用范围：ImageGallery 的可靠性、macOS 原生交互与 Photos 风格收敛
>
> 计划权威：本文件是任务领取、状态判断、验收和排序的唯一主计划

## 0. 阅读入口

后续工作只需要依次阅读：

1. [当前状态](#1-当前状态)：确认唯一当前任务和下一步。
2. [活跃路线图](#2-活跃路线图)：查看尚未关闭的任务、交付物和状态。
3. [最近完成任务](#3-最近完成np-905-重复照片比较与安全清理)：复核刚关闭任务的范围、结果与证据。
4. [通用验收门禁](#7-通用验收门禁)：完成任务前执行对应验证。
5. [项目设计总册](../design/PROJECT-DESIGN-BOOK-2026-08-01.md)：理解产品定位、设计原则、信息架构与稳定边界。

历史阶段与逐日流水已经压缩到[历史摘要与证据索引](#10-历史摘要与证据索引)，不再参与任务路由。若 `HANDOFF.md`、`docs/ROADMAP.md`、历史对话或旧提交说明与本文件冲突，以第 1–3 节为准。

## 1. 当前状态

### 1.1 执行快照

| 项目 | 当前值 |
|---|---|
| 当前任务 | **NP-805 正式签名、公证与发布候选** |
| 当前状态 | **Blocked** |
| 最近完成 | NP-1216 Phase 13 最终验收与后续优先级复核 |
| 下一任务 | 获得 Developer ID 与 Apple 公证凭据后恢复 NP-805 |
| 暂停任务 | NP-1204–NP-1205、NP-1207–NP-1209（按产品优先级暂缓） |
| 发布阻塞 | NP-805，等待 Developer ID 与 Apple 公证凭据 |

### 1.2 唯一执行顺序

1. NP-805：正式签名、公证与发布候选（等待 Developer ID 与 Apple 公证凭据后恢复）。
2. NP-1204–NP-1205、NP-1207–NP-1209（暂停，只有产品优先级明确恢复后才重新领取）。

### 1.3 状态说明

原文同时把 NP-1001 和 NP-1003 标为 `In Progress`。本次整理不虚构 NP-1001 已通过，而是明确：

- NP-1001–NP-1005 已完成，Phase 10 关闭。
- NP-902.2 的固定 50k Release 性能与内存预算已通过，父任务 NP-902 同步关闭。
- NP-903 已完成 V4 多相簿关系、迁移与批量加入/移出闭环。
- NP-904 已完成只读扫描、可解释报告、安全修复、取消与失败回滚闭环。
- NP-905 已完成逐组比较、可解释推荐、元数据合并与移入最近删除闭环，Phase 9 关闭。
- Phase 12 的既有体验闭环已完成；新增能力任务按当前产品优先级暂停，后续转入不改变数据模型的现有功能完成度打磨。
- NP-1210–NP-1214 已完成跨页面连续性、视觉层级、动画稳定性、恢复反馈和辅助功能收口；NP-1215 已接入 AppKit 原生缩略图预取、前台优先的解码调度、可取消推测任务和单遍 Grid 映射，并固化 50k 筛选、映射、快速滚动、窗口缩放与快照提交回归基线。
- NP-1216 已完成本轮真实界面、完整单元/UI、50k 性能、静态与发布门禁验收；Phase 13 关闭。
- NP-805 仍受外部发布凭据阻塞，不阻止本地产品体验任务按 Phase 12 顺序推进。

状态仅使用：`Pending`、`In Progress`、`Blocked`、`Done`。

## 2. 活跃路线图

### 2.1 Phase 12：整理、回顾与发现

目标：在既有稳定性、数据可信度和 macOS 原生框架之上，把 ImageGallery 从可靠的照片文件管理器提升为可持续使用的个人照片整理工具。默认界面继续保持克制；任务进度、导入结果、筛选条件和比较工具只在相关上下文中出现。

#### P0：整理闭环

| ID | 任务 | 核心交付物 | 状态 |
|---|---|---|---|
| NP-1201 | 待整理工作台 | 将“待整理”升级为可开始、继续和完成的整理会话；显示剩余量与进度；在 Viewer 中提供快速加入相簿并自动进入下一张 | Done |
| NP-1202 | 导入收件箱 | 使用现有 `ImportReport` 展示导入、跳过、失败和取消结果；支持查看明细、关闭结果和继续整理 | Done |
| NP-1202.1 | 导入流程收紧 | 在内容区提供可取消进度；取消与放弃重复项时保留可读结果；成功导入后可进入待整理工作台 | Done |
| NP-1203 | 可视化搜索与筛选 | 在内容区显示当前相簿、标签、形状和评分条件；支持逐项移除、全部清除并保持与筛选弹窗同步 | Done |

P0 关闭条件：

- “待整理”不再只是静态筛选；开始、继续、加入相簿、跳过、返回和完成路径明确。
- 导入完成后无需依赖短暂 toast 即可确认新增、跳过和失败结果；重复照片跳过数量准确。
- 当前筛选条件在关闭筛选弹窗后仍然可见、可逐项撤销，且不挤压窄窗口工具栏。
- 三项均提供键盘和 VoiceOver 可理解的动作；Aqua、Dark Aqua、Increase Contrast 与 Reduce Motion 下可读。
- 不修改托管原图，不新增永久删除入口，不引入照片 schema 迁移。

当前推进记录（2026-07-31）：

- NP-1201 已建立“待整理”上下文工作栏、会话进度和开始/继续入口。
- 从待整理 Viewer 可直接加入相簿；当前照片离开待整理集合后自动进入下一张，末张完成后返回图库。
- NP-1201 实机确认加入相簿后待整理计数由 752 降至 751、Viewer 自动进入下一张；随后通过撤销恢复验收前数据。视觉和 AX 证据保存在 `evidence/PHASE12-P0-2026-07-31/`，任务关闭。
- NP-1202 已接入现有 `ImportReport` 的底部结果栏与明细弹窗，并修正“跳过全部重复照片”没有结果报告的问题。实机使用一张已存在照片完成重复项验收：选择“全部跳过（保留现有）”后显示“导入 0 · 跳过 1 · 失败 0”，明细正确标记“已跳过”；图库数量保持 752，任务关闭。
- NP-1203 已建立当前筛选条，相簿、标签、形状和最低评分可见并可逐项移除。实机启用“横向”后，内容区持续显示“当前筛选 / 横向”条件条，工具栏同步显示 1 项筛选；执行“全部清除”后条件条消失、完整图库恢复，任务关闭。
- NP-1202 与 NP-1203 的视觉和 AX 证据保存在 `evidence/PHASE12-P0-2026-07-31/03-np1202-import-inbox.jpeg`、`04-np1202-import-details.jpeg` 与 `05-np1203-active-filters.jpeg`。
- Debug 构建和 23 项定向测试通过；NP-1201–NP-1203 全部完成，Phase 12 P0 正式关闭。
- 2026-08-12：按产品优先级暂停 NP-1204，完成 NP-1202.1 导入流程收紧。实现内容区进度与取消、取消/放弃重复项的结果记录，以及成功导入后的“继续整理”入口；25 项定向单元测试、静态检查与发布门禁通过。真实 macOS UI 回归已确认：导入完成后点击“继续整理”会进入待整理工作区、移除结果横幅，并保留界面快照附件 `import-result-continue-organizing`。
- 2026-08-12：完成 NP-1206 批量信息面板。多选“显示信息”不再强制进入单张大图，而是打开独立原生检查器；面板清晰显示共有或混合的标签、相簿、评分、尺寸和拍摄时间。评分、拍摄时间、标签与相簿编辑沿用可撤销事务；30 项定向单元测试与真实 macOS UI 回归通过，并保留 `batch-info-inspector-multi-selection` 面板快照。
- 2026-08-12：按当前产品优先级暂缓 NP-1205 回顾与发现；它未关闭、也未删除，可在后续恢复。Phase 12 从 NP-1207 地图与位置继续推进。
- 2026-08-12：完成 NP-1210 核心交互与状态连续性。图库、大图与时间线共用窗口级当前照片锚点；多选保留最后点击项作为锚点，大图翻页后返回或切换浏览方式仍会显露同一照片。29 项定向单元测试与真实 macOS UI 回归通过。
- 2026-08-12：完成 NP-1211 视觉层级与布局系统统一。设置页移除独立卡片表面，改用原生表单分组与系统分隔线；设置项、侧边栏和单张/批量检查器复用统一字号、颜色和间距层级。10 项定向逻辑测试与 2 项真实 macOS 窗口 UI 测试通过，未改变功能、数据模型或持久化格式。
- 2026-08-12：完成 NP-1212 动画、缩放与布局稳定性。大图翻页改为保留上一帧直至目标预览解码完成，再执行单次图片层替换；移除会连带插值工具栏和视口的全局翻页动画。窗口或 split-view 尺寸变化时在同一布局周期无动画重算缩放边界，避免平移滞后和反弹。37 项定向测试与 4 项真实 macOS UI 压力测试通过，覆盖多方式翻页、返回锚点、20 次图库/大图往返以及侧边栏显隐列数稳定。
- 2026-08-12：完成 NP-1213 错误反馈、撤销与恢复体验。保留既有导入进度、取消、明细与继续整理闭环；从最近删除恢复照片后提供即时撤销并支持重做；外部原片恢复可用时给出结果摘要；图库健康检查取消后明确说明未更改数据，失败改为就地说明并可重试，修复取消继续保证回滚。27 项定向测试与 2 项真实 macOS UI 路径通过，覆盖恢复—撤销—再次恢复和健康扫描界面；未改变数据模型、事务顺序或持久化格式。
- 2026-08-12：完成 NP-1214 键盘和辅助功能闭环。退出大图后将原生键盘第一响应者恢复到刚查看的缩略图，同时保持后台网格在大图内不暴露焦点；大图进入和翻页播报文件名与当前位置；导入结果、取消状态及图库健康结果统一使用不抢焦点的窗口级系统播报。时间线照片补齐可聚焦控件、文件名/评分/选中语义、Return 打开和明确焦点环，并继续服从高对比度与减少动态效果。52 项定向测试与 5 条真实 macOS UI 路径通过，覆盖大图 Esc/按钮返回、连续翻页、时间线 Return 打开、文本编辑快捷键隔离和辅助显示矩阵。
- 2026-08-13：完成 NP-1215 大图库感知性能与长期回归保护。图库接入 `NSCollectionViewPrefetching`，在缩略图即将进入视区时低优先解码，离开预取区、筛选结果或缓存档位变更时精确取消；可见单元的请求优先于已排队的预取，避免快速滚动时后台任务阻塞眼前照片。50k Grid 身份映射改为单遍构建，减少大规模临时数组；5 轮基线中映射为 64.3–66.7ms，搜索筛选为 173.7–175.0ms。既有 50k 三样本重放通过，Grid 快照最大 5.712ms（预算 8ms）；快速滚动和窗口缩放已进入可选 UI 性能基线，目标中冷启动、侧边栏、窗口缩放与快速滚动均通过。定向功能测试、预算检查、静态检查与发布门禁通过；UI Runner 首次启动曾遇系统 automation mode 超时，重试后通过。

#### P1：挑选与重新发现

| ID | 任务 | 核心交付物 | 状态 |
|---|---|---|---|
| NP-1204 | 通用照片比较模式 | 2 张 Compare 与 3–6 张 Survey；同步缩放；评分、保留、删除和元数据差异 | Pending |
| NP-1205 | 回顾与发现 | 去年今日、本月往年、最近导入、高评分未回顾和确定性事件聚类 | Pending |
| NP-1206 | 批量信息面板 | 展示共有与混合标签、相簿、评分和拍摄信息；安全批量编辑并支持撤销 | Done |

#### P2：长期能力

| ID | 任务 | 核心交付物 | 状态 |
|---|---|---|---|
| NP-1207 | 地图与位置 | 持久化 GPS 元数据、地图浏览、缺失位置补录与隐私边界 | Pending |
| NP-1208 | 本地智能搜索 | 设备内 OCR、场景分类与可选人物索引；进度、暂停、重建和清除 | Pending |
| NP-1209 | 基础非破坏性编辑 | 裁剪、拉直、曝光与色温参数栈；原图不变并可随时恢复 | Pending |

### Phase 13：现有功能完成度

目标：不增加新的照片能力，不改变 SwiftData Schema；以跨页面连续性、视觉一致性、稳定反馈、辅助功能和大图库表现提升产品成熟度。

| ID | 任务 | 核心交付物 | 状态 |
|---|---|---|---|
| NP-1210 | 核心交互与状态连续性 | 图库、列表、时间线与大图共享选中项和滚动锚点；保持侧边栏与检查器上下文 | Done |
| NP-1211 | 视觉层级与布局系统统一 | 收口窗口、工具栏、侧边栏、检查器、设置页、空状态的间距、字体、分隔与操作层级 | Done |
| NP-1212 | 动画、缩放与布局稳定性 | 消除大图往返、侧边栏/检查器开关、窗口缩放和浏览方式切换中的闪烁、跳变与非预期反弹 | Done |
| NP-1213 | 错误反馈、撤销与恢复体验 | 统一导入、整理、回收站和文件健康路径的进度、取消、失败、重试、撤销与结果摘要 | Done |
| NP-1214 | 键盘和辅助功能闭环 | 收口焦点、快捷键、VoiceOver 阅读顺序、状态播报与高对比度/减少动态效果 | Done |
| NP-1215 | 大图库感知性能与长期回归保护 | 优化首屏、快速滚动、窗口缩放、筛选和预取，并固化高频交互性能/UI 回归 | Done |
| NP-1216 | Phase 13 最终验收与后续优先级复核 | 完整重放现有功能、视觉、辅助功能、性能与发布门禁，并重新确认暂停项 | Done |

Phase 12 约束：

- 不以增加常驻工具栏按钮作为主要入口；优先使用上下文栏、Inspector、菜单和键盘。
- P0 完成前不启动需要 schema 迁移或长期后台索引的 P2。
- 人物识别必须单独选择启用；云同步、多人协作和完整 RAW 编辑不属于本阶段。
- 每个任务关闭时同步实现、测试、视觉证据和本文件状态。

### 2.2 Phase 10：第二轮 macOS 原生感打磨

目标：删除多余 chrome，恢复桌面信息密度，保证本地化自适应、AX 语义同步和内容可读性。优先使用系统 Toolbar、ControlGroup、Sidebar、Inspector、Picker、Toggle、Slider 与 overflow，不以新增玻璃、卡片或装饰层代替原生感。

| ID | 任务 | 核心交付物 | 状态 |
|---|---|---|---|
| NP-1001 | 工具栏层级、语义同步与最近删除 | 修复 Library ↔ Viewer 往返后的 toolbar AX 错位；缩短搜索占位；统一最近删除语义；验证窄窗口 overflow | Done |
| NP-1002 | Settings 紧凑、稳定的原生表单 | 统一三页信息架构、布局轴线与控件层级；固定 600×360pt 内容尺寸；消除切页回弹 | Done |
| NP-1003 | Viewer 聚焦与 Inspector 信息收敛 | Viewer 自动收起/恢复侧栏；收敛标题与动作层级；统一 Inspector 表单并补齐 Finder 定位 | Done |
| NP-1004 | 选择态、侧边栏与辅助功能精修 | 减轻照片压暗；分离 selection/focus；收敛侧边栏外围样式；验证对比度、VoiceOver 与 Reduce Motion | Done |
| NP-1005 | 最终视觉与行为 Gate | 固定 fixture 10 景 + 4 个行为探针；只验收和记录缺口，不吸收遗留实现 | Done |

Phase 10 关闭条件：

- NP-1001–NP-1005 全部为 `Done`。
- 无未解释 P0/P1；P2 已关闭或具有书面延期依据。
- Aqua、Dark Aqua、Increase Contrast、Reduce Motion、三语言、键盘与 VoiceOver 验收通过。
- 约 900pt、产品最小宽度、Toolbar overflow、Viewer 往返和 Settings 切页均稳定。
- Phase 10 不引入新的数据路径或性能回退；50k Release 专项取证按既有边界由 NP-902.2 关闭。

### 2.3 Phase 9：长期数据可信度

| ID | 任务 | 核心交付物 | 状态 |
|---|---|---|---|
| NP-901 | 图库备份、恢复与迁移 | 版本化图库包、校验、空间预检、进度、取消和失败回滚 | Done |
| NP-902.1 | 可编辑信息面板与备注闭环 | 备注自动保存、搜索、失败恢复和撤销/重做 | Done |
| NP-902.2 | 拍摄时间与元数据真相源 | V3 元数据、确定性迁移、统一排序/搜索/时间线/Inspector；50k Release 性能与内存取证 | Done |
| NP-903 | 多相簿关系与批量归档 | 一张照片加入多个相簿；迁移、批量加入/移出和一致的菜单/AX 状态 | Done |
| NP-904 | 图库健康检查与修复中心 | 只读扫描、可解释问题、明确修复、取消与回滚边界 | Done |
| NP-905 | 重复照片比较与安全清理 | 哈希分组比较、可解释保留建议、元数据合并和移入回收站 | Done |

Phase 9 关闭条件：

- NP-901–NP-905 全部为 `Done`；关闭 NP-902.2 时同步关闭父任务 NP-902。
- schema 迁移、备份恢复、相簿关系、修复与重复图清理均通过隔离图库的数据一致性和失败回滚测试。
- Build、Unit、UI、Static、i18n、String Catalog 全部通过，不依赖 flaky 重跑。
- 10k/50k Release 回归不突破 Phase 7 预算。

### 2.4 Phase 11：最终发布

| ID | 任务 | 当前结果 | 状态 |
|---|---|---|---|
| NP-805 | 正式发布候选 | Universal Release archive、Hardened Runtime、DMG 往返和本地签名验证已通过；缺少 Developer ID 和 Apple 公证凭据 | Blocked |

配置发布凭据后，必须重新执行正式签名、notarize、staple、Gatekeeper、安装/升级与完整发布回归。不得用 ad-hoc 签名结果替代正式发布 Gate。

### 2.5 已关闭阶段

| 阶段 | 范围 | 状态 |
|---|---|---|
| Phase 0 | 构建、单测、UI 测试与静态门禁可信化 | Done |
| Phase 1 | 单一窗口模式、上下文工具栏、Commands 与搜索焦点 | Done |
| Phase 2 | 原生窗口生命周期与 Settings 隔离 | Done |
| Phase 3 | 缩略图策略、显示模式与 resize 行为 | Done |
| Phase 4 | Viewer 导航、工具栏、Inspector 与交互 | Done |
| Phase 5 | 网格、侧边栏、拖放、上下文菜单与辅助功能 | Done |
| Phase 6 | 设置、国际化、外观与视觉收敛 | Done |
| Phase 7 | 10k/50k 性能基线、优化与预算 | Done |
| Phase 8 | 完整回归、文档清理与 Photos 对标审查 | Done |

已关闭阶段不会因新的视觉标准被追溯重开；新发现进入 Phase 9、Phase 10 或独立子任务。

## 3. 最近完成：NP-905 重复照片比较与安全清理

### 3.1 最终结果

- 侧边栏“重复图”升级为逐组比较工作区，展示照片、文件和元数据差异，并允许用户逐组改选保留项。
- 推荐规则优先考虑原始文件可用、评分、信息完整度与导入时间，并在界面中显示可解释理由。
- 清理会合并评分、备注、标签、相簿和拍摄元数据；其余副本只移入最近删除，不执行永久删除。
- 清理使用独立 SwiftData context 的单次保存；失败注入确认不会留下部分合并或部分回收状态。
- 专项单元 4/4、完整单元 915/915、专项 UI 与完整 UI 45/45、Debug/Release、Static、i18n、String Catalog 全部通过；Phase 9 关闭。

最终证据：

- [`NP-905-DUPLICATE-REVIEW-2026-07-30.md`](NP-905-DUPLICATE-REVIEW-2026-07-30.md)
- [`evidence/NP-905-DUPLICATE-REVIEW-2026-07-30/01-duplicate-review.png`](evidence/NP-905-DUPLICATE-REVIEW-2026-07-30/01-duplicate-review.png)

## 4. 最近完成：NP-1005 Phase 10 最终 Gate

### 4.1 最终结果

- 固定 fixture 的 Library 默认/选择、Viewer、Viewer Inspector、Settings、最近删除、Aqua、Dark Aqua、Increase Contrast、Reduce Motion 共 10 景复审通过。
- Library ↔ Viewer 20 次往返、Settings 30 次切页、最小宽度 overflow、Viewer 导航与 Inspector/侧栏恢复共 4 类行为压力探针通过。
- 修复视觉 fixture 重复导入、瞬态导入提示污染基线、Viewer 测试专用窄窗前置条件、静态扫描生成物和缩略图请求测试优先级等 Gate 可信度问题。
- 完整单元测试 912 通过、1 项按既有人工发布验证合同跳过、0 失败；完整 UI 测试 41/41、Debug/Release build、Static/i18n/String Catalog 与 `git diff --check` 全部通过。
- 无未解释 P0/P1；人工 VoiceOver 逐项朗读和精确对比度测量保留为证据边界，不构成当前阻塞。

最终证据：

- [`NP-1005-FINAL-GATE-2026-07-29.md`](NP-1005-FINAL-GATE-2026-07-29.md)
- [`evidence/NP-1005-FINAL-GATE-2026-07-29/`](evidence/NP-1005-FINAL-GATE-2026-07-29/)

## 5. 最近完成：NP-1001 工具栏与最近删除

### 5.1 最终实现

- Library 工具栏的缩放、收藏、分享与删除动作使用稳定 AX identifier 和显式 label。
- 搜索框补齐 AX label/help，并使用 140–260pt 压缩合同和“搜索照片”短占位。
- Library ↔ Viewer 共用窗口 host 的 20 次往返后，工具栏 identifier、label 与可见动作保持同步。
- 最小窗口宽度下搜索框保持可用，低频动作进入 More 或系统 toolbar overflow。
- 侧边栏、窗口标题、空状态和删除动作统一使用“最近删除”。
- 最近删除有内容但未选择时只显示“全部删除”；选择照片后才显示“恢复”和“永久删除”；空状态不显示无效动作。

### 5.2 验收结果

- 42 项窗口模式、工具栏宽度、本地化与状态定向单元测试通过。
- Library ↔ Viewer 20 次往返 AX 语义压力测试通过。
- 产品最小宽度搜索和 native overflow UI 测试通过。
- 最近删除的内容、选择、恢复、空状态和动作显隐 UI 回归通过。
- 更新后的 Library/Settings/最近删除视觉基线通过。
- Release build 与 `git diff --check` 通过。

最终证据：

- [`NP-1001-TOOLBAR-RECENTLY-DELETED-2026-07-29/01-recently-deleted-empty.png`](evidence/NP-1001-TOOLBAR-RECENTLY-DELETED-2026-07-29/01-recently-deleted-empty.png)

## 6. 最近完成：NP-1002 Settings

### 6.1 最终实现

- 设置页收敛为“通用 / 图库 / 查看”三个工具栏页签。
- 建立共享 `SettingsPane`、`SettingsGroup` 和 `SettingsRow`。
- 三页统一为 32pt 水平边距、126pt 标签列、138pt 控件起始轴，以及一致的分组、行距、说明文字和滚动合同。
- 通用页分为“界面 / 默认行为”。
- 图库页分为“文件位置 / 维护”。
- 查看页分为“显示 / 缩略图”。
- 内容尺寸固定为 600×360pt，移除异步改帧和标签切换动画。
- 补齐英文、简体中文、繁体中文分组标题与独立 AX 节点。

### 6.2 验收结果

- 三页连续切换 30 次，无高度变化、过冲或回弹。
- 无水平滚动、标签裁切或双重列布局。
- 导入、重置、备份、恢复和日志为独立可访问动作。
- Debug build、签名启动验证、16 项定向测试与 `git diff --check` 通过。

最终证据：

- [`SETTINGS-SHARED-LAYOUT-2026-07-29/01-general.jpg`](evidence/SETTINGS-SHARED-LAYOUT-2026-07-29/01-general.jpg)
- [`SETTINGS-SHARED-LAYOUT-2026-07-29/02-library.jpg`](evidence/SETTINGS-SHARED-LAYOUT-2026-07-29/02-library.jpg)
- [`SETTINGS-SHARED-LAYOUT-2026-07-29/03-viewing.jpg`](evidence/SETTINGS-SHARED-LAYOUT-2026-07-29/03-viewing.jpg)

后续候选但不属于 NP-1002：缓存占用与清理、原图存储策略、最近备份时间、启动行为、导入后动作和删除确认。只有存在真实可配置快捷键时才新增“快捷键”页；About、更新和诊断不新增为设置标签。

## 7. 通用验收门禁

按任务风险选择验证，阶段关闭时必须覆盖完整矩阵。

| 范围 | 必须验证 |
|---|---|
| 构建 | Debug、Release；无新增编译警告 |
| 单元测试 | 相关定向测试；阶段关闭时完整 `ImageGalleryTests` |
| UI 测试 | 受影响流程；阶段关闭时完整 `ImageGalleryUITests` |
| 窗口 | 冷启动、关闭/重开、恢复、最小宽度、侧边栏显隐、Settings 与主窗口并存 |
| Viewer | 打开、前后导航、手势、返回定位、Inspector 开关与宽度 |
| 设置 | 三页切换、三语言、固定尺寸、滚动、备份恢复和错误语义 |
| 辅助功能 | AX label/help/identifier/value、焦点顺序、VoiceOver 主路径 |
| 外观 | Aqua、Dark Aqua、Increase Contrast、Reduce Motion |
| 数据安全 | 独立 store、托管原图、staging、journal、取消与失败回滚 |
| 性能 | Release + 固定 10k/50k fixture；使用 Phase 7 预算 |
| 静态质量 | static、i18n、String Catalog、private API、`git diff --check` |

视觉问题必须同时经过代码检查和签名 App 实机检查。性能问题必须先采样再优化。数据迁移、文件移动、删除和恢复始终以数据安全优先。

## 8. 执行与同步规则

1. 每次只领取第 1 节中的唯一当前任务。
2. 开始前检查工作树并保留用户现有修改；禁止 reset 或 checkout 覆盖。
3. 新反馈默认归入当前任务；只有范围实质独立时才新增子编号。
4. 实现前补最小失败测试，或记录可重复的实机复现步骤。
5. 实现只覆盖任务的“实施范围”，不得用“顺手整理”扩大改动。
6. 完成后执行与风险相称的 build、unit、UI、实机视觉、AX 和静态验证。
7. 所有 Gate 通过后才能标记 `Done` 并领取下一项。
8. 环境问题只阻塞无法执行的 Gate，不得伪装为功能失败或提前关闭。
9. 新的 P0/P1 数据风险立即暂停视觉工作，并插入数据安全任务。
10. 同一轮更新本文件的当前状态、任务状态、证据路径和下一步；`HANDOFF.md` 只能摘要，不能建立竞争队列。

任务流转：

`Pending → In Progress → Done`

只有外部凭据、设备、系统服务或无法在当前环境解决的依赖才使用 `Blocked`。

## 9. 当前审计结论

### 9.1 已确认健康

- 原生 NavigationSplitView/Sidebar 架构。
- Library 与 Viewer 的上下文 NSToolbar。
- 原生 NSSearchField、NSCollectionView、系统 overflow 和菜单命令。
- 单窗口 Viewer 与尾随 split Inspector。
- Viewer 默认聚焦照片、保留临时侧栏控制并在返回 Library 时恢复持久状态。
- Inspector 使用统一表单轴、单一拍摄时间与系统 DisclosureGroup。
- 网格与时间线使用非破坏性的选择标记，并将 selection 与 keyboard focus 分离。
- Sidebar 保持系统 source-list 外观，不叠加卡片或自定义根背景。
- Library ↔ Viewer 工具栏 AX 语义在重复往返中保持稳定。
- 最近删除的标题、空状态和条件动作已统一。
- Settings 固定窗口合同与共享布局系统。

### 9.2 尚需关闭

无未解释的 Phase 10 P0/P1。NP-901–NP-905 已全部关闭，Phase 9 完成。Phase 12 P0（NP-1201–NP-1203）和 NP-1206 已完成；NP-1210–NP-1216 已关闭，Phase 13 完成。NP-1204–NP-1205、NP-1207–NP-1209 暂缓。唯一当前任务 NP-805 继续受发布凭据阻塞。

审计来源：

- [`PRODUCT-DESIGN-MACOS-NATIVE-AUDIT-2026-07-24.md`](PRODUCT-DESIGN-MACOS-NATIVE-AUDIT-2026-07-24.md)
- [`evidence/PRODUCT-DESIGN-MACOS-NATIVE-2026-07-24/`](evidence/PRODUCT-DESIGN-MACOS-NATIVE-2026-07-24/)
- [`NP-1005-FINAL-GATE-2026-07-29.md`](NP-1005-FINAL-GATE-2026-07-29.md)
- [`evidence/NP-1005-FINAL-GATE-2026-07-29/`](evidence/NP-1005-FINAL-GATE-2026-07-29/)

## 10. 历史摘要与证据索引

### 10.1 关键里程碑

| 日期 | 里程碑 | 结果 |
|---|---|---|
| 2026-07-15 | 初始 Photos 原生化审计 | 建立 Phase 0–8；发现构建门禁、窗口模式、Viewer、Settings、辅助功能和性能缺口 |
| 2026-07-16 | Phase 0–5 | 完成可靠性、窗口/工具栏、缩略图、Viewer、网格、拖放与辅助功能重构 |
| 2026-07-17 | Phase 6–7 | 完成三语言、辅助显示模式与 10k/50k 性能预算 |
| 2026-07-19 | Phase 8 | 完成发布回归、文档清理和固定 Photos 对标审查 |
| 2026-07-20 | NP-901 / NP-902.1 / NP-902.2 | 备份恢复与备注闭环完成；V3 元数据主体通过，剩余 50k 取证 |
| 2026-07-24 | Product Design 审计 | 建立 Phase 10 原生感打磨 |
| 2026-07-29 | Phase 10 增量复审 | 收口工具栏、Settings、Viewer/Inspector、选择态与最终 Gate |
| 2026-07-29 | NP-1002 | Settings 共享布局、固定窗口与三语/AX 验收通过 |
| 2026-07-29 | NP-1003 | Viewer 聚焦、侧栏状态恢复与 Inspector 信息层级验收通过 |
| 2026-07-29 | NP-1004 | 非破坏性选择态、独立焦点态与辅助显示矩阵验收通过 |
| 2026-07-29 | NP-1001 | 工具栏 AX 往返、窄窗口 overflow 与最近删除语义收口通过 |
| 2026-07-29 | NP-1005 | 10 景视觉、4 类行为探针、912 单元通过与 41 UI 全量 Gate 通过；Phase 10 关闭 |
| 2026-07-29 | NP-902.2 | 固定 50k 三样本、内存预算和完整回归通过；NP-902 关闭 |
| 2026-07-29 | NP-903 | V4 多相簿关系、旧数据迁移、批量加入/移出及完整回归通过 |
| 2026-07-30 | NP-904 | 只读健康扫描、可解释问题、安全修复与事务回滚闭环通过 |
| 2026-07-30 | NP-905 | 重复组比较、可解释推荐、元数据合并、移入最近删除与完整回归通过；Phase 9 关闭 |

### 10.2 关键验证基线

- Phase 7：50k filter 主线程 CPU 由 284ms 降至 142ms；深快照由 1,455.2ms 降至 74.2ms；physical footprint 由 506.5MiB 降至 453.1MiB。
- Phase 8：完整单元测试 866/866、UI 测试 37/37；后续功能任务已提高基线，关闭新阶段时以当前测试集为准。
- NP-901：真实 V2 SwiftData 备份恢复、失败矩阵、完整单元 877/877、UI 38/38 通过。
- NP-902.2：固定 50k Release 三样本预算通过；identity snapshot 13.760ms、visible derivation 81.483ms、footprint 562.39MiB、RSS 896.34MiB；全量单元 912 通过/1 跳过、UI 41/41。
- NP-903：V4 多相簿迁移与关系闭环通过；完整单元 919 通过/1 跳过、既有 UI 41/41、新增多相簿 UI 1/1。
- NP-904：专项单元 4/4、完整单元 911/911、完整 UI 44/44、Debug/Release 与静态/本地化门禁通过。
- NP-905：专项单元 4/4、完整单元 915/915、完整 UI 45/45、Debug/Release 与静态/本地化门禁通过。
- NP-1002：签名 App 三页切换 30 次、16 项定向测试和共享布局视觉证据通过。
- NP-1003：10 项定向单元测试、Viewer 主路径 UI 测试、最终视觉基线 UI 测试、Debug/Release build 与静态差异检查通过。
- NP-1004：13 项定向单元测试、3 项 UI/视觉测试、四种显示环境、Release build 与静态差异检查通过。
- NP-1001：42 项定向单元测试、20 次 toolbar 往返、最小宽度 overflow、最近删除 UI/视觉、Release build 与静态差异检查通过。
- NP-1005：10 景视觉矩阵、4 类行为探针、完整单元 912 通过/1 既有合同跳过/0 失败、UI 41/41、Debug/Release、Static/i18n/Catalog 与静态差异检查通过。

### 10.3 长期证据

- [`PHASE7-PERFORMANCE-BASELINE-2026-07-17.md`](PHASE7-PERFORMANCE-BASELINE-2026-07-17.md)
- [`NP-804-FINAL-PHOTOS-AUDIT-2026-07-19.md`](NP-804-FINAL-PHOTOS-AUDIT-2026-07-19.md)
- [`NP-805-RELEASE-CANDIDATE-2026-07-19.md`](NP-805-RELEASE-CANDIDATE-2026-07-19.md)
- [`NP-902.2-50K-PERFORMANCE-2026-07-29.md`](NP-902.2-50K-PERFORMANCE-2026-07-29.md)
- [`evidence/NP-902.2-50K-PERFORMANCE-2026-07-29/`](evidence/NP-902.2-50K-PERFORMANCE-2026-07-29/)
- [`NP-903-MULTI-ALBUM-2026-07-29.md`](NP-903-MULTI-ALBUM-2026-07-29.md)
- [`NP-904-LIBRARY-HEALTH-2026-07-30.md`](NP-904-LIBRARY-HEALTH-2026-07-30.md)
- [`evidence/NP-904-LIBRARY-HEALTH-2026-07-30/`](evidence/NP-904-LIBRARY-HEALTH-2026-07-30/)
- [`NP-905-DUPLICATE-REVIEW-2026-07-30.md`](NP-905-DUPLICATE-REVIEW-2026-07-30.md)
- [`evidence/NP-905-DUPLICATE-REVIEW-2026-07-30/`](evidence/NP-905-DUPLICATE-REVIEW-2026-07-30/)
- [`PRODUCT-COMPLETENESS-AUDIT-2026-07-19.md`](PRODUCT-COMPLETENESS-AUDIT-2026-07-19.md)
- [`PRODUCT-DESIGN-MACOS-NATIVE-AUDIT-2026-07-24.md`](PRODUCT-DESIGN-MACOS-NATIVE-AUDIT-2026-07-24.md)
- [`evidence/NP-804/`](evidence/NP-804/)
- [`evidence/SETTINGS-SHARED-LAYOUT-2026-07-29/`](evidence/SETTINGS-SHARED-LAYOUT-2026-07-29/)
- [`evidence/NP-1003-VIEWER-FOCUS-2026-07-29/`](evidence/NP-1003-VIEWER-FOCUS-2026-07-29/)
- [`evidence/NP-1004-SELECTION-ACCESSIBILITY-2026-07-29/`](evidence/NP-1004-SELECTION-ACCESSIBILITY-2026-07-29/)
- [`evidence/NP-1001-TOOLBAR-RECENTLY-DELETED-2026-07-29/`](evidence/NP-1001-TOOLBAR-RECENTLY-DELETED-2026-07-29/)
- [`NP-1005-FINAL-GATE-2026-07-29.md`](NP-1005-FINAL-GATE-2026-07-29.md)
- [`evidence/NP-1005-FINAL-GATE-2026-07-29/`](evidence/NP-1005-FINAL-GATE-2026-07-29/)

详细逐日实现过程仍可通过版本历史和以上审计/证据文件追溯；它们不再复制到主计划中，以避免历史“下一步”与当前执行入口互相冲突。
