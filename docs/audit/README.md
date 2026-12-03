# 审计与验收记录（索引）

> 本目录是过程材料：记录某个时间点的判断和证据，不保证与当前实现同步。需要「现在是什么样」时，以 `../features.md`、`../configuration.md`、`../../ARCHITECTURE.md` 为准。

## 当前有效

| 文档 | 用途 |
|---|---|
| [PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md](PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md) | 唯一主计划：Phase 状态、当前任务、暂停与取消项 |
| [MULTIMEDIA-REFACTOR-CLOSURE-CHECKLIST-2026-11-30.md](MULTIMEDIA-REFACTOR-CLOSURE-CHECKLIST-2026-11-30.md) | 在途改造的收口清单：提交边界、门禁红灯、schema 简化待办 |
| [../v1.0-release-checklist.md](../v1.0-release-checklist.md) | v1.0 发布前检查项与凭据要求 |

相关索引：

- [../reviews/README.md](../reviews/README.md)：体验评审、打磨方案与落地状态。
- [../evidence/README.md](../evidence/README.md)：截图与验收证据目录。

## 归档

一次性批次报告完成后移入 `archive/`，目录保留批次主题和日期，便于按时间回溯。

| 目录 | 内容 |
|---|---|
| [archive/2026-10-post-review/](archive/2026-10-post-review/) | 2026-10-20/21 的 POST-REVIEW 第一批与第二批结果共 22 篇 |
| [archive/2026-07-v6-summaries/](archive/2026-07-v6-summaries/) | V6.175–V6.233 的 9 篇阶段总结（原放在 docs/ 根目录） |

## 约定

- 新的审计、验收报告放本目录根下，文件名带日期与主题；截图与命令输出等证据放 `../evidence/`。
- 一次性批次完成后移入 `archive/<年月>-<主题>/`，并在上表补一行；成建制仍有效的计划/清单留在根下。
- 过程材料不作为发布依据；发布门禁以 `scripts/release-gate.rb`、`scripts/run-static-analysis.py` 与 CI 结果为准。
