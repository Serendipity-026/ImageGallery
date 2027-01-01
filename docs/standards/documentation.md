---
id: STANDARD-DOCUMENTATION
title: 工程文档规范
type: standard
status: active
version: 1.1
created: 2026-12-13
updated: 2027-01-01
scope: 工程维护
---

# 工程文档规范

从[文档索引](../README.md)进入。[主计划](../plans/master-plan.md)维护任务状态，[设计总册](../design/product-design.md)解释设计，[架构](../../ARCHITECTURE.md)描述已实现边界，[测试指南](../../TESTING.md)规定如何复验。结论应链接到证据与对应任务。

## 写作与校验

从[模板目录](../templates/README.md)复制相应文件。首段为两行 `---` 包围的单行键值字段，使用 UTF-8。id 由类型大写、短横线和稳定英文标识组成，全库唯一。title 对应一级标题。type 取模板类型或 standard。version 使用主次版本号。scope 明确组件或场景。created 和 updated 使用 YYYY-MM-DD，迁入前无可靠日期的文件按规范化首版记。变更结论时递增版本并更新日期。

status 从 draft 到 active，待验证参数使用 candidate，验收记录定稿为 accepted，替代后为 archived。template 仅供复制。文档状态与任务状态独立。归档保留当时结论，补充替代入口。已有历史材料沿用原格式。现行入口、模板、规范和新增带字段文档由 `python3 scripts/check_documents.py` 检查，链接和任务一致性由静态门禁另行检查。

## 分区边界

文档按三种时效分区维护，目录结构与入口见[文档索引](../README.md#动态--归档--证据的边界)：

- **现行**：顶层使用文档、`docs/design` 现行规范、`plans`、`standards`、`quality`、`architecture`、`adr`。随代码同步更新；结论被替代时改为指向新入口。
- **归档**：`docs/archive/`、`docs/audit/archive/` 与已替代的阶段评审。冻结当时结论，只在顶部补充替代入口，不在原正文回改。
- **证据**：`docs/evidence/` 与 `docs/audit/evidence/`。只证明当时看到的结果，不自动等于当前实现。每个批次目录必须有 `README.md` 摘要页，写清日期、范围、关联报告、结果与未测边界；`scripts/tests/test_docs_contracts.py` 检查这一约定。

`docs/reviews/` 是过程材料：索引只突出当前结论入口，其余按日期归档；新报告文件名使用 `YYYY-MM-DD-<主题>.md`，存量旧名保留以免破坏引用。证据中的截图与录屏二进制按 2026-12-31 的决定冻结存量，新增大批量二进制受 `scripts/check-tracked-asset-budget.py` 的 420 MB 预算约束，入库前先复核或迁出。

## 证据要求

区分已验证、未验证、失败与跳过。审查记录影响和复现条件，测试记录环境、命令及预期，验收只引用实际结果。删除或迁移入口时更新索引、脚本与反向链接。日期和计数只在有对应证据的报告维护。
