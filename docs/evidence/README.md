# 证据目录索引

> 本目录保存审查、打磨和验收的截图与命令输出摘要。  
> 证据只证明「当时看到的」，不自动等于当前实现；当前行为以代码和最新验收为准。


[Phase 18 窗口基线](phase18/README.md) · [Phase 19 定向验证](phase19/README.md) · [验收指南](../../TESTING.md)

现有日期目录和 [审计附件](../audit/evidence/) 保留，避免历史报告失去引用。新资料按阶段、批次、场景归档。例如 phase19/01-design-system/ 下区分 before、target、after，文件名含场景、外观与窗口尺寸。每批 README 记录测试命令、版本、素材权限、实测结果和未测边界；顶层每个批次目录都有摘要 README，`scripts/tests/test_docs_contracts.py` 会检查。原始 xcresult、日志和调试截图留在本地，入库前去除个人路径和无关窗口。

存量截图与录屏按 2026-12-31 的决定冻结（README 以相对路径引用它们，搬移会断链）；新增大批量二进制受 `scripts/check-tracked-asset-budget.py` 的 420 MB 预算约束。

早期[设置资料](p0-settings-2026-12-02/README.md)增加四个 hover-strip 图像。[扩展弹窗](p1-popup-2026-12-03/)沿用原副本。相同像素的前后图、图标槽位、浏览器镜像仍分别保留。

[工程治理路径对照](governance-20261213/swift-paths.tsv)

## 2026-12

| 目录 | 对应工作 |
|---|---|
| [p1-popup-2026-12-03/](p1-popup-2026-12-03/) | Chrome / Safari popup 暖棕化、单一主按钮、深色模式与对比度修复；含 P2-3 深色截图 |
| [p1a-empty-state-2026-12-03/](p1a-empty-state-2026-12-03/) | 音频 / 文档等范围空状态的文案与图标 |
| [p2-settings-2026-12-03/](p2-settings-2026-12-03/) | 设置页 P2：分组标题、行对齐、浏览器帮助链接 |
| [p0-audit-2026-12-02/](p0-audit-2026-12-02/) | P0/P1 审查的对比截图：网格、列表、查看器、设置、popup、文档转场 |
| [p0-settings-2026-12-02/](p0-settings-2026-12-02/) | 设置页 P0：对比度、侧栏键盘焦点 |
| [p1-settings-2026-12-02/](p1-settings-2026-12-02/) | 设置页 P1：分段控件、滑杆三层、路径值列、行距 |
| [chrome-toolbar-panels-2026-12-02/](chrome-toolbar-panels-2026-12-02/) | 工具栏、筛选、批量详情、查看器检查器、缩放滑杆 |
| [content-canvas-2026-12-01/](content-canvas-2026-12-01/) | 内容画布与浅色 / 深色网格、列表、空状态、PDF 查看器 |
| [custom-sidebar-2026-12-01/](custom-sidebar-2026-12-01/) | 自定义侧栏与主窗口 / 设置页浅深色 |
| [document-preview-2026-12-01/](document-preview-2026-12-01/) | 文档网格与查看器：Markdown、Word、表格、PDF |
| [document-thumbnail-grid-fix-2026-12-01/](document-thumbnail-grid-fix-2026-12-01/) | 文档缩略图网格修复前后 |
| [grid-leading-alignment-2026-12-01/](grid-leading-alignment-2026-12-01/) | 网格首行左对齐修复前后 |
| [markdown-paper-view-2026-12-01/](markdown-paper-view-2026-12-01/) | Markdown 纸页查看器浅色 / 深色 |
| [p0-paper-canvas-2026-12-01/](p0-paper-canvas-2026-12-01/) | 纸感画布下的文档查看器与文档网格 |
| [pdf-native-viewer-2026-12-01/](pdf-native-viewer-2026-12-01/) | 原生 PDF 查看器 |

## 2026-11

| 目录 | 对应工作 |
|---|---|
| [browser-extension-baseline-2026-11-24/](browser-extension-baseline-2026-11-24/) | Safari / Chromium 扩展的内部测试基线 |

## 说明

- `p0-audit-2026-12-02/` 同时包含 P0 与 P1 的对比证据，不是单一阶段目录。
- P1-3「评分 / 色标按需显隐」已按用户要求回退，因此没有该行为的「隐藏后」证据；网格 / 列表保持常驻点阵。
- 阶段以外的独立专题可建 `<主题>-<日期>/` 目录，并在目录内放一个 `README.md` 说明截图对应的报告与状态。
