# ImageGallery · macOS 原生体验与 Apple Photos 对标专项审查 V1.0

> 范围：只读摸底 + 对标基线，第一轮不重构、不迁移、不改破坏性语义。
> 依据：`ImageGallery_macOS原生体验与ApplePhotos对标专项审查_V1.0.md`（任务书）。
> 状态：**S0（只读摸底）已完成，S1（对标与测量）产出代码证据版矩阵与待实测采样计划。**

## 文档索引

| 文件 | 阶段 | 内容 | 状态 |
|---|---|---|---|
| `00-README.md` | — | 范围、运行方式、版本与索引 | 本文 |
| `01-项目现状与架构盘点.md` | S0 | 技术栈、入口、网格、图片服务、存储、导入/删除、测试，附文件/符号路径 | ✅ 已完成 |
| `02-Apple-Photos对标矩阵.md` | S1 | 逐场景「已实现 / 部分 / 未实现 / 不适用 / 待实测」 | ✅ 代码证据版 |
| `03-交互与性能基线.md` | S1 | 既有基线 + 待实测采样计划 + 环境限制说明 | ✅ 框架版 |

## 本轮结论摘要

1. **技术栈确认**：Swift + SwiftUI 为主，AppKit 只用于原生照片网格等窄边界；SwiftData
   版本化 schema（V1–V4）持久化；deployment target macOS 15.5、Swift 5.9、严格并发 complete。
2. **一处重要决策分歧（已解决）**：任务书 REQ-02 假设「连续滑块缩放」，但项目已**有意**改为
   离散预设。2026-11-17 用户拍板：坚持离散，110–240pt 扩为 5 档（110/142/175/207/240，
   工具栏 ⌘± + 设置 Picker），`ThumbnailDensity.swift` 注释明写「替代原来的连续 Slider」。
   这与 Apple Photos 的离散缩放步骤一致（详见 02 矩阵 REQ-02 行）。
3. **架构文档滞后（已校正）**：`ARCHITECTURE.md` 曾写五档 50/70/110/200/240 与「Timeline
   渲染器已移除」等旧描述；本次已校正 §3.3 档位表为新五档 110/142/175/207/240。
4. **待实测**：Apple Photos 并排录屏、Instruments 帧率/内存基线、真实数据集（5k/50k）
   滚动/缩放/选择时序，本执行环境无法运行 GUI 与 Apple Photos，全部标注「待实测」，
   需在普通终端按 03 采样计划补采。

## 运行方式

- 本机验证一律走 `scripts/run-acceptance.sh --report docs/evidence/…`（直接 `xcodebuild test`
  在本机 runner 会秒退，详见 01 §9）。
- 性能基线为 opt-in，见 `PERFORMANCE_BASELINES.md` 与 03。

## 版本

- 编制：2026-11-17
- 基线提交：`fd441fe2`（分支 `codex/worktree-consolidated-2026-07-20`）
- 工作树：干净（无未提交改动）
