# 文档索引

本目录是 ImageGallery 的文档入口。使用文档在 `docs/` 顶层，工程与决策记录在子目录，过程材料按评审、审计和证据分别归档。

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

| 文档 | 内容 |
|---|---|
| [../CONTRIBUTING.md](../CONTRIBUTING.md) | 开发环境、代码规范、提交约定、发布流程 |
| [../TESTING.md](../TESTING.md) | 测试分层、隔离存储、结果包 |
| [../ARCHITECTURE.md](../ARCHITECTURE.md) | 分层边界、数据流、关键决策 |
| [architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md](architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md) | schema 版本与冻结快照规则 |
| [adr/](adr/) | 架构决策记录：发布流水线、零依赖、xcconfig |
| [../SECURITY.md](../SECURITY.md) | 安全边界与漏洞报告 |
| [design/BROWSER-EXTENSION-INTERNAL-TEST-PLAN-2026-11-20.md](design/BROWSER-EXTENSION-INTERNAL-TEST-PLAN-2026-11-20.md) | Safari 与 Chrome 扩展内部测试版实施计划 |
| [design/NEXT-STAGE-PRODUCT-OPTIMIZATION-PLAN-2026-11-24.md](design/NEXT-STAGE-PRODUCT-OPTIMIZATION-PLAN-2026-11-24.md) | 下一阶段产品优化顺序、范围与验收标准 |
| [../CHANGELOG.md](../CHANGELOG.md) | 逐版本变更 |
| [reviews/README.md](reviews/README.md) | 体验评审、打磨方案与落地状态索引 |
| [evidence/README.md](evidence/README.md) | 截图与验收证据索引 |

## 2026-12 当前审查与完成记录

2026-12 的主窗口、设置页和浏览器扩展打磨已经收口，详细结论与状态不复制到本索引：

| 主题 | 报告 / 证据 | 当前状态 |
|---|---|---|
| 主窗口与 popup | [mainwindow-polish-plan](reviews/ImageGallery-mainwindow-polish-plan-2026-12-03.md)、[p1-popup](evidence/p1-popup-2026-12-03/) | P1 5 项完成，P1-3 按用户要求回退；P2 3 项完成 |
| 设置页 | [settings-polish-plan](reviews/ImageGallery-settings-polish-plan-2026-12-02.md)、[p2-settings](evidence/p2-settings-2026-12-03/) | P0 / P1 / P2 已落地 |
| P0 可访问性 | [p0-accessibility-audit](reviews/ImageGallery-p0-accessibility-audit-2026-12-02.md)、[p0-audit](evidence/p0-audit-2026-12-02/) | 已实施；侧栏焦点环为已知取舍 |
| 范围空状态 | [p1a-empty-state](evidence/p1a-empty-state-2026-12-03/) | 音频 / 视频 / 文档 / 网页按范围给文案 |

> 这些是过程记录，不是任务队列。当前 NP 任务状态仍以 `docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md` 为准。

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
├─ audit/                   审计与验收记录
├─ reviews/                 代码与体验评审（README.md 为索引）
├─ evidence/                验收证据（README.md 为索引）
└─ ROADMAP.md               路线入口
```

`design/`、`audit/`、`reviews/`、`evidence/` 是**过程材料**：记录某个时间点的判断和证据，不保证与当前实现同步。需要「现在是什么样」时，以 `features.md` / `configuration.md` / `ARCHITECTURE.md` 为准。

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
