# ImageGallery 全局审视 · 本地文件查看、整理与管理

2026-12-26 · 8841764f 加当前工作区改动 · macOS Debug，简体中文。核对产品边界、信息架构、可见性、键盘与辅助功能语义，使用隔离图库运行 XCUITest，结合当前源码检查。**本轮更新文档，应用行为未改。** [33 张本轮实窗及复跑说明](../evidence/phase19/product-review-2026-12-26/README.md) · [结果摘录](../evidence/phase19/product-review-2026-12-26/results.txt)

**后续追踪**　[页面 06 首轮复测](../evidence/phase19/06/README.md)记录审视之后实施的修改。以下结果保留为改动前基线。

## 核心判断

建议保留现有窗口结构。用一个资源库、两种浏览方式、一套整理规则承载不同文件，复杂度可控。本轮最值得解决的是同一个动作在不同位置产生不同结果。先统一多选行为，再减少无效信息。此结论只涉及产品和界面，未测安装包体积、启动速度或长期资源消耗。

| 已有的好设计 | 为什么保留 |
|---|---|
| 图片、视频、音频、PDF、Markdown 共用查看器 | 九步前后切换中，位置、详情和当前文件一起走。需要操作媒体时才出现播放控件。无需按格式拆成多个工作区 |
| 项目、标签、筛选、智能项目各有职责 | 归属、跨项目描述、临时缩小范围、保存条件分别对应不同需要。[智能项目](../../ImageGallery/Domain/Models/SmartFolder.swift)复用[筛选条件](../../ImageGallery/Domain/Models/FilterState.swift)，无需再造一套分类系统 |
| 搜索和筛选可以分别撤掉 | 窄窗零结果时保留当前范围，用户可只解除一层约束。比只给一个全部重置更利于继续工作 |
| 删除、恢复和撤销分开处理 | 本轮确认 Return 不误删、Esc 可取消，恢复后可从消息撤销。保留这些安全步骤 |

## 优先处理的三件事

### 1 · 混合选择会被意外清空　高优先级，已复现

选中 A 和 B，C 保持未选。A 为三星、B 为二星。点击 A 的第三颗星，按 ⌘Z，再从批量详情点第三颗星。再次撤销，切换到列表重复。每次都以原来的两项为起点。

| 网格点击前 | 网格点击后 | 批量详情点击后 |
|---|---|---|
| ![三星和二星](../evidence/phase19/product-review-2026-12-26/mixed-before.png) | ![两项清空](../evidence/phase19/product-review-2026-12-26/mixed-grid.png) | ![两项三星](../evidence/phase19/product-review-2026-12-26/mixed-batch.png) |

| 入口 | 实际结果 | 影响 |
|---|---|---|
| 网格和列表 | 3、2 → 0、0 | 一个文件上的开关决定了整组的值 |
| 批量详情 | 3、2 → 3、3 | 与[设计规范](../design/design-system.md)的混合值规则一致 |
| 网格色标 | 红、蓝 → 在红色项上选红 → 两项无色标 | 同类问题。网格评分及色标均可撤销，第三项保持原值 |

辅助功能树给出的动作名为「清除 import-fixture-1.png 的评级」，实际改变两项。这里缺少范围信息。仅查验了辅助功能属性，没有听测 VoiceOver。

[网格](../../ImageGallery/Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoCollectionItem+Metadata.swift)和[列表](../../ImageGallery/Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift)按单项值判断是否清除。[选择桥接](../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainContent/Content/PhotosMainContentView+Grid.swift)保留已选集合，[写入层](../../ImageGallery/Presentation/ViewModels/Grid/Editing/GridViewModel+Rating.swift)更新整组。[批量详情](../../ImageGallery/Features/PhotoViewer/Views/Inspector/BatchPhotoInfoInspectorView.swift)则先求共同值。列表色标有相似判断，尚未实点验证。

**建议作为页面 06 首个修正。** 保持每项显示自己的值，执行动作时先确定目标集合，再用共同值判断。混合值统一赋值，只有整组已相同且再次选择该值才清空。点击未选项仍只操作该项。多选提示和辅助功能名称说明项数。复测同值、混合、未评、点选范围外项目、筛选后选项消失、撤销重做与重启持久化。网格、列表、紧凑菜单、右键和详情都要覆盖。

### 2 · 从“素材”退回“照片”　中高优先级，已复现

| 同一批五个文件的详情 | 重命名预览 |
|---|---|
| ![顶部为素材，下方为已选照片](../evidence/phase19/product-review-2026-12-26/formats-batch.png) | ![混合选择被称为五张照片](../evidence/phase19/product-review-2026-12-26/formats-rename.png) |

只有一张图片，另有 MP4、M4A、PDF、Markdown。面板顶部「已选 5 项素材」与分组「已选照片」并存。重命名标题为「重命名 5 张照片」，前三个预览名称却明确包含视频和音频。用户很难判断其余文件会不会跟着变。此处仅预览并取消，没有写入文件。

- 批量详情建议用「所选素材」或直接省去重复标题。文件操作用「重命名 5 个文件」。图片专属工具继续用「图片」。同步复核[操作提示](../../ImageGallery/Domain/Localization/Copy/Copy+Batch.swift)、[标题](../../ImageGallery/Domain/Localization/Copy/Navigation/Copy+ContextMenu.swift)、[批量分组](../../ImageGallery/Domain/Localization/Copy/Library/Copy+ExperiencePhase12.swift)与辅助功能名称，避免机械替换内部 Photo 类型。
- 混选时尺寸一栏显示「混合」，音频和文档没有同义的像素尺寸。建议在不适用时省略，或说明统计覆盖范围。保留总大小与文件数。
- [预览](../../ImageGallery/Features/Sheets/BatchRenameSheet.swift)只计算前三项中的重名，[执行计划](../../ImageGallery/Presentation/ViewModels/Grid/Editing/GridViewModel+Rename.swift)遍历全部并检查磁盘。建议把示例和整批冲突数明确区分。补测前 3 项扩展名不同、第 4 项起重名的情况。本轮未验证实际改名和磁盘冲突，不据此推断有覆盖风险。

### 3 · 托管副本需要更早说明　中优先级，设计判断

[空图库](../evidence/phase19/product-review-2026-12-26/start.png)提示可导入的内容与快捷键，[图库设置](../evidence/phase19/product-review-2026-12-26/library.png)并列数据文件夹和默认导入文件夹。首次使用者需要在导入前知道文件是否会移动、操作影响哪一份。

建议在已有导入说明内写「文件会复制到图库，原文件留在原处。」设置将来源标为「默认打开的导入位置」，将存储位置标为「图库数据位置」。沿用现有位置入口，不新增存储模式或确认弹窗。用隔离文件从导入、定位、改名、移出项目到删除恢复，逐步对照来源和托管路径。

依据为[导入校验及复制](../../ImageGallery/Services/Import/Core/ImageImporter+Import.swift)、[托管文件操作](../../ImageGallery/Services/FileOperations/PhotoStorage.swift)。[扩展名清单](../../ImageGallery/Services/Import/Core/ImageImporter.swift)与[内容校验](../../ImageGallery/Services/Import/Core/MediaFileValidator.swift)共同决定可导入范围。Office 格式的入口不保证各系统能完整预览。网页由浏览器打开。未发现面向任意磁盘目录的同步管理承诺。

## 哪些地方可以做减法

| 场景 | 本轮观察与建议 | 验收时防止的退步 |
|---|---|---|
| 列表 | 五行文件下方仍有大量空条纹。保留有效行的阅读辅助，末行以下恢复连续画布。[缩放组](../../ImageGallery/Scenes/MainWindow/Workspace/Toolbar/NativePhotosToolbar.swift)在列表里全禁用，窄窗优先试验收起 | 保留表头、键盘导航、常驻评分色标和列表滚动定位。切换视图时搜索与详情位置尽量稳定 |
| 筛选 | 窄窗零结果能分别解除条件，但正文看不到正在匹配的词。可在现有说明内带上截断后的搜索词 | 不增加常驻状态栏。保留键盘清除、范围和筛选状态 |
| 单项与批量详情 | 保留共用字段轴线，单项展示文件本身，批量突出共同值、覆盖范围、差异 | 不能用颜色单独表达混合值。长文件名保留扩展名 |
| 图库与查看设置 | 两页的「显示高级设置」实际绑定同一个偏好，[图库](../../ImageGallery/Scenes/Settings/Views/SettingsView+Library.swift)与[查看](../../ImageGallery/Scenes/Settings/Views/SettingsView+Thumbnail.swift)都会受影响 | 优先写清「同时影响图库和查看」。再评估是否合并入口，保留原偏好与维护操作可发现性 |
| AI 与浏览器 | 本机检测已可用，三项外部应用状态占据显著位置。浏览器页有多段安装说明 | 本机能力优先，外部检测按需展开。浏览器优先呈现状态与下一步，把细节放入已有指南。保留隐私说明与失败恢复 |
| 图片专属能力 | 旋转、标注留在图片上下文。查看器按内容切换播放或阅读控件 | 不扩展创作工具，不新增独立媒体工作区，不为每种格式复制一套设置 |

## 验收边界与后续

沿用[主计划](../plans/master-plan.md)和[功能矩阵](../plans/functional-health.md)，不另建执行队列。页面 06 先处理范围和文案，再对照列表明暗、宽窄窗。后续 NP-1907 复验媒体查看，NP-1908 复核设置与维护，NP-1909 复核提示和撤销。NP-1912 保留真实素材与完整回归。

本轮使用简中、隔离样本，主工作区为深色，设置另采浅色。覆盖定向交互、代码及局部辅助功能属性。未逐页完成明暗三语、实体触控板、VoiceOver、增强对比度、真实大型库、长期性能、扩展安装与采集、完整备份恢复、项目层级及去重合并实测。PDF 样本只用于导航和详情同步，不能证明长文档渲染质量。无证据支持对整体性能或无障碍达标作结论。
