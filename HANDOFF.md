# ImageGallery 开发交接

2026-12-27 · 从含 .git 和 ImageGallery.xcodeproj 的目录开始。在外层工作区先执行 `cd ImageGallery`。应用源码为仓库内的 ImageGallery/。

## 继续工作

1. 读取[主计划 §1–2](docs/plans/master-plan.md)。[Phase 18.6 十批 40 项](docs/quality/engineering-health.md)已验收，[轻量复核](docs/quality/engineering-health.md)已完成，恢复点 646c79ca，工程复核提交 9437e025。
2. [工程治理记录](docs/reviews/ENGINEERING-GOVERNANCE-2026-12-13.md)包含迁移和恢复边界。旧路径从[目录地图](docs/architecture/directory-structure.md)查找。运行[工具索引](scripts/README.md)及[测试指南](TESTING.md)中的对应检查。
3. [整体体验验收与设计冻结](docs/evidence/phase19/06/freeze/README.md)已记录正式基线。继续 NP-1906，按第 2–4 批补验边界场景，AI-03 暂缓。新增界面回归参照[本地视觉分析验收](docs/evidence/ai/AI-02/README.md)和[数据边界](docs/design/ai-assistance.md)。[Design System 2.1 的 40 项](docs/plans/master-plan.md#ds21)已完成[交付核验](docs/evidence/phase19/ds21/DS-10.4/README.md)。[页面 06 首轮](docs/evidence/phase19/06/README.md)已修复混合多选与跨格式文案，并验证长短列表。[工作区减法](docs/evidence/phase19/06/workspace/README.md)已收敛工具栏、侧栏计数、批量详情和设置入口。[页面 06 明暗目标](docs/evidence/phase19/06/freeze/index.html)采用实际运行窗口。[视觉层级与色彩克制](docs/evidence/phase19/06/hierarchy/README.md)已接入多选浅底与左缘标识、面板背景和两档分隔线。[空间秩序与阅读节奏](docs/evidence/phase19/06/rhythm/README.md)调整侧栏组距与详情标题层级，列表按 48 pt 估算行高。[控件质感与交互细节](docs/evidence/phase19/06/controls/README.md)统一工具栏按钮点击区、按压反馈、批量详情选中态与原生单选菜单。[动效节奏与状态过渡](docs/evidence/phase19/06/motion/README.md)统一筛选与批量详情的开合状态，收敛页面切换、预览加载和完成提示。[跨格式体验一致性](docs/evidence/phase19/06/formats/README.md)改用文件名与可浏览序号，统一五类文件的详情入口和通用字段，媒体附时长。[视觉统一与最终减法](docs/evidence/phase19/06/refinement/README.md)精简详情标题、批量日期提示和设置说明，保留选中范围与恢复入口。[文档转场](docs/evidence/phase19/06/documents/README.md)已复核宽窄 Markdown 和多页 PDF，[文档阅读精修](docs/evidence/phase19/06/reading/README.md)补验 1,200 段正文和复杂矢量页。[阅读交互](docs/evidence/phase19/06/interaction/README.md)覆盖缩放、窗口内续读和 Markdown 块内操作。[文档阅读一致性验收](docs/evidence/phase19/06/continuity/README.md)记录本轮收口和复测边界。[跨格式、跨页面终审](docs/evidence/phase19/06/workspace-review/README.md)补验长图库网格与列表往返、窄窗详情和五种格式切换。[产品成熟度与最终减法](docs/evidence/phase19/06/simplify/README.md)统一选择工具栏与评分菜单。[信息精简与默认体验](docs/evidence/phase19/06/defaults/README.md)记录简体中文导入、零计数和路径折叠。[操作路径与使用直觉](docs/evidence/phase19/06/flow/README.md)记录默认导入位置、带选区创建项目与多选往返。[反馈确定性与操作安全感](docs/evidence/phase19/06/feedback-safety/README.md)记录分阶段进度、文件明细与撤销范围。[消息面板](docs/evidence/phase19/06/messages/README.md)记录统一后的行布局、展开明细和键盘返回。[精简版](docs/evidence/phase19/06/messages-compact/README.md)改为单项直接显示文件名、整行展开导入记录。[面板细节](docs/evidence/phase19/06/messages-polish/README.md)记录字重、状态色及按钮点击范围。[视频快速预览与播放](docs/evidence/phase19/06/video/README.md)保留通栏进度条，补充悬停取帧、前后跳转和倍速。[音频查看器](docs/evidence/phase19/06/audio/README.md)与视频共用进度条、播放控件和快捷键。升级 macOS 后复测原生表格行距、滚动到底后反复开合详情、窗口失焦和辅助功能。

**2.0 基线**　输入与编辑、弹层与反馈已接入共享组件，交互与动效已接入首轮参数，[组件迁移清单](docs/evidence/phase19/component-migration/README.md)已归档，[设计系统全局视觉验收](docs/evidence/phase19/visual-acceptance/README.md)已完成定向复测。[组件展示页](docs/evidence/phase19/design-gallery/README.md)已可独立运行。[05 设置](docs/evidence/phase19/05/README.md)已接入四页正式源码，含图库恢复区和独立窗口验收记录。[04 沉浸查看](docs/evidence/phase19/04/README.md)已归档背景、缩放与返回对照。[03 图库与筛选](docs/evidence/phase19/03/README.md)已归档宽窄明暗对照。[02 图库与详情](docs/evidence/phase19/02/README.md)已记录真实窗口回归与候选排版。已有[三组试验和定向验证](docs/evidence/phase19/README.md)作为基线。按[设计系统 2.0](docs/design/design-system.md)交付六组明暗目标样稿和组件展示页。保留暖灰、暖棕、深墨、用户偏好及常驻评分和色标。

原 Phase 18.7 提案的 48 项检查已分配到 [Phase 20–22](docs/plans/functional-health.md)，不单设插入阶段。

## 必须保留的边界

- 每轮先核对工作树。按明确路径审核新增、移动、删除和资源，不能仅提交已跟踪文件。不要整体清理、重置或覆盖工作区。治理前本地快照包含未提交资料，不可发布。
- [架构边界](ARCHITECTURE.md)保护 SwiftData、文件事务、恢复和原片。测试使用隔离图库。扩展共享资源以 Safari Resources 为源，按脚本同步到 Chrome。
- NP-805 仍需 Developer ID 和公证凭据。Time Machine 属性需签名版人工复验。NP-1408 已取消，NP-1204、1205、1207–1209 和文档共享转场画面替换继续暂缓。胶片带维持停用。
- 产品决策读[设计总册](docs/design/product-design.md)。此前审查与旧执行记录读[历史交接](docs/archive/2026/12/handoff-before-governance.md)。旧快照中的任务、命令与分支状态只作历史参考。
