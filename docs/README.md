# 文档索引

本目录是 ImageGallery 的文档入口。使用文档在 `docs/` 顶层，工程与决策记录在子目录，过程材料按评审、审计和证据分别归档。

[AI 专项](plans/master-plan.md#ai) · [智能选片设计](design/ai-assistance.md) · [AI-00 实验](evidence/ai/AI-00/README.md) · [AI-01 检测](evidence/ai/AI-01/README.md) · [AI-02 本地分析](evidence/ai/AI-02/README.md)

## 工程维护

先读[主计划](plans/master-plan.md)和[健康报告](quality/engineering-health.md)。[设计总册](design/product-design.md)记录长期方向，[现行规范](design/PHASE18-DESIGN-LANGUAGE-2026-12-13.md)与[候选参数](design/design-system.md)分开维护。

- [目录与依赖](standards/architecture-rules.md) · [Swift 规范](standards/code-style.md) · [命名与迁移表](standards/naming.md)
- [文档规范](standards/documentation.md) · [八类模板](templates/README.md) · [验证等级](standards/quality-gates.md)

## 面向使用者

| 文档 | 什么时候读 | 主要读者 |
|---|---|---|
| [install.md](install.md) | 第一次安装、首次打开被拦、装浏览器扩展 | 下载应用的用户 |
| [features.md](features.md) | 想知道有哪些能力、某个功能在哪 | 使用者、评估者 |
| [usage.md](usage.md) | 按场景上手：导入、整理、清理、导出、网页导入 | 使用者 |
| [configuration.md](configuration.md) | 调整设置项、确认数据与备份位置 | 使用者、排障者 |
| [faq.md](faq.md) | 遇到具体现象：打不开、找不到图、扩展不工作 | 使用者 |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | 上面都解决不了，需要按流程定位 | 使用者、维护者 |

## 面向贡献者

[任务主计划](plans/master-plan.md) · [工程目录地图](architecture/directory-structure.md) · [工程治理记录](reviews/ENGINEERING-GOVERNANCE-2026-12-13.md) · [工具索引](../scripts/README.md) · [设计入口](design/README.md) · [验收证据](evidence/README.md) · [历史资料](archive/README.md)

[Phase 19 十批执行指令](design/PHASE19-POLISH-2026-12-13.md)与[设计规范](design/design-system.md)规定六组明暗样稿、组件展示页和逐批验收。[设计系统 2.1](plans/master-plan.md#ds21)在 2.0 定向验收与页面 06 之间执行。前期参考为[三组排版样稿](evidence/phase19/studies.html)。用浏览器打开本地样稿，可切换排版方案与 Phase 18 窗口。

[全局设计语言](design/PHASE18-DESIGN-LANGUAGE-2026-12-13.md)记录界面基准、组件规则和分模块走查结论。

[12 月 12 日工作区审查](reviews/2026-12-12-worktree-review.md)汇总实测结果、未运行项目和待复现风险。完整结果见[工程健康验收](quality/engineering-health.md)，视觉基线见[Phase 18 验收](reviews/PHASE18-2026-12-13.md)和[Phase 19 定向验证](evidence/phase19/README.md)，复验步骤见[测试指南](../TESTING.md)。

| 文档 | 内容 |
|---|---|
| [../CONTRIBUTING.md](../CONTRIBUTING.md) | 开发环境、代码规范、提交约定、发布流程 |
| [../TESTING.md](../TESTING.md) | 测试分层、隔离存储、结果包 |
| [../ARCHITECTURE.md](../ARCHITECTURE.md) | 分层边界、数据流、关键决策 |
| [architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md](architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md) | schema 版本与冻结快照规则 |
| [architecture/spm-modularization-assessment.md](architecture/spm-modularization-assessment.md) | 单 app 模块向本地 SPM 拆分的可行性结论、模块图与分阶段迁移顺序 |
| [adr/](adr/) | 架构决策记录：发布流水线、零依赖、xcconfig |
| [../SECURITY.md](../SECURITY.md) | 安全边界与漏洞报告 |
| [design/BROWSER-EXTENSION-INTERNAL-TEST-PLAN-2026-11-20.md](design/BROWSER-EXTENSION-INTERNAL-TEST-PLAN-2026-11-20.md) | Safari 与 Chrome 扩展内部测试版实施计划 |
| [Phase 15–22 产品成熟度提升计划](design/PRODUCT-MATURITY-PLAN-2026-12-12.md) | 三轮设计目标、验收场景、工作量估计与范围边界 |
| [design/NEXT-STAGE-PRODUCT-OPTIMIZATION-PLAN-2026-11-24.md](design/NEXT-STAGE-PRODUCT-OPTIMIZATION-PLAN-2026-11-24.md) | 11 月候选方案，供工作流程优化参考 |
| [design/VIEWER-MEDIA-PLAYBACK-PLAN-2026-12-11.md](design/VIEWER-MEDIA-PLAYBACK-PLAN-2026-12-11.md) | 查看器内音视频播放现状、播放交互、定向测试与待验收场景 |
| [../CHANGELOG.md](../CHANGELOG.md) | 逐版本变更 |
| [reviews/README.md](reviews/README.md) | 体验评审、打磨方案与落地状态索引 |
| [evidence/README.md](evidence/README.md) | 截图与验收证据索引 |

## 2026-12 当前审查与完成记录

2026-12 的主窗口、设置页和浏览器扩展打磨记录如下；后续工作区仍有未提交改动，不能据此推断全局验收完成：

| 主题 | 报告 / 证据 | 当前状态 |
|---|---|---|
| 主窗口与 popup | [mainwindow-polish-plan](reviews/ImageGallery-mainwindow-polish-plan-2026-12-03.md)、[p1-popup](evidence/p1-popup-2026-12-03/) | P1 5 项完成，P1-3 按用户要求回退；P2 3 项完成 |
| 设置页 | [settings-polish-plan](reviews/ImageGallery-settings-polish-plan-2026-12-02.md)、[p2-settings](evidence/p2-settings-2026-12-03/) | P0 / P1 / P2 已落地 |
| P0 可访问性 | [p0-accessibility-audit](reviews/ImageGallery-p0-accessibility-audit-2026-12-02.md)、[p0-audit](evidence/p0-audit-2026-12-02/) | 已实施；侧栏焦点环为已知取舍 |
| 范围空状态 | [p1a-empty-state](evidence/p1a-empty-state-2026-12-03/) | 音频 / 视频 / 文档 / 网页按范围给文案 |
| 工程基础质量 | [2026-12-31 审查](reviews/2026-12-31-foundation-quality-audit.md)、[2027-01-01 审查](reviews/2027-01-01-foundation-quality-review.md) | 治理项按落地状态表推进；当前门禁与指标见[工程健康](quality/engineering-health.md) |

> 这些是过程记录，不是任务队列。当前 EH / FS / NP 任务状态仍以 `docs/plans/master-plan.md` 为准。

## 目录结构

```text
docs/
├─ README.md                本索引
├─ install.md               安装与首次运行
├─ features.md              功能说明
├─ usage.md                 使用示例与快捷键
├─ configuration.md         设置项与配置
├─ faq.md                   常见问题
├─ TROUBLESHOOTING.md      排障流程
├─ architecture/            架构契约（schema 迁移策略）
├─ adr/                     架构决策记录
├─ store/                   应用商店提交材料与隐私政策
│  ├─ chrome-web-store-submission.md
│  └─ privacy-policy.md
├─ design/                  设计总册与阶段设计稿
├─ archive/                 历史设计、构建验证与交接快照（冻结）
├─ audit/                   审计与验收记录（archive/ 下冻结）
├─ reviews/                 代码与体验评审（README.md 为索引，过程材料）
├─ evidence/                验收证据（README.md 为索引，每批带摘要 README）
└─ ROADMAP.md               路线入口
```

## 动态 / 归档 / 证据的边界

| 分区 | 范围 | 维护规则 |
|---|---|---|
| 现行 | 顶层使用文档、`design/` 现行规范、`plans/`、`standards/`、`quality/`、`architecture/`、`adr/` | 随代码同步更新，结论以这里为准；失效结论改为指向替代文档 |
| 归档 | `archive/`、`audit/archive/`、被替代的阶段评审 | 冻结当时结论，只在顶部补替代入口，不随代码回改 |
| 证据 | `evidence/`、`audit/evidence/` | 只证明当时看到的结果；新批次必须有 `README.md` 摘要（日期、范围、关联报告、结果与限制） |

- `reviews/` 是过程材料：索引把现行结论入口与历史记录分开；新报告文件名使用 `YYYY-MM-DD-<主题>.md`，既有旧名保留以免断链。
- `evidence/` 的截图与录屏存量按 2026-12-31 的决定冻结（README 以相对路径引用它们，搬移会断链）；受控大文件由 `scripts/check-tracked-asset-budget.py` 设 420 MB 预算，新增大批量二进制入库前先复核预算。
- 主计划和设计总册按当前工作持续更新。功能、配置和架构分别以 features.md、configuration.md 和 ARCHITECTURE.md 为准。

## 按角色阅读

**只想用起来**

1. [install.md](install.md) 装好并打开
2. [usage.md](usage.md) 走一遍导入 → 整理 → 导出
3. 遇到问题查 [faq.md](faq.md)

**想改代码**

1. [../CONTRIBUTING.md](../CONTRIBUTING.md) 把环境和规范立起来
2. [../ARCHITECTURE.md](../ARCHITECTURE.md) 建立分层地图
3. [../TESTING.md](../TESTING.md) 跑通测试
4. 动持久化字段前，先读 [architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md](architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md)

**想自己发一版**

1. [../CONTRIBUTING.md](../CONTRIBUTING.md) 的 Release process
2. [store/chrome-web-store-submission.md](store/chrome-web-store-submission.md) 如果要发浏览器扩展

## 维护约定

- **一篇一个主题**。新增功能写进 `features.md` 的对应小节，不新开文件；只有主题独立成型时才拆。
- **面向使用者与面向贡献者分开**。安装/使用文档不出现 Xcode 命令，构建文档不出现「点哪个按钮」。
- **链接用相对路径**，跨目录用 `../`，不用绝对路径或本机路径。
- **界面上出现的名称要和文档一致**。按钮叫「注册」，文档就写「注册」；改文案时同步改文档。
- **不写本机路径、账号、证书 ID、团队 ID**。示例路径一律用 `/Applications/ImageGallery.app` 这类通用位置。
- 改动文档后跑一次链接校验：

```bash
python3 scripts/check-docs-links.py
```
