# Phase 7 大图库性能基线与优化结论

日期：2026-07-17
范围：NP-702～NP-705
数据源：NP-701 schema v1 / seed 701 的 10k、50k 隔离图库

## 1. 结论

Phase 7 Gate 通过。

- 10k 与 50k 都已使用 Release 构建记录 App Launch、Time Profiler、Activity Monitor、RSS 与冷缩略图缓存样本。
- 证据确认真正瓶颈是根视图重复深拷贝照片元数据、AppKit grid 每次更新都重建 50k ID/字典，以及主线程物化全部文件扫描记录；回收站启动清理不是本轮瓶颈。
- NP-704 后，50k 筛选场景主线程运行采样由 284 ms 降至 142 ms（-50.0%），深快照累计耗时由 1,455 ms 降至身份快照 74 ms（-94.9%），稳态物理 footprint 峰值由 506.5 MiB 降至 453.1 MiB（-10.5%）。
- NP-705 使用每个规模 3 次应用内聚合样本的中位数建立相对基线；默认模式只报告，显式 `--check` 才阻断，且同时保留绝对安全预算。

## 2. 固定环境与数据

| 项目 | 值 |
|---|---|
| 机器 | MacBook Air，Apple M4 10-core，16 GB |
| 系统 | macOS 26.5.2 (25F84) |
| Xcode / Instruments | 26.6 / 16.0 (17F113) |
| 构建 | `Release`，`/private/tmp/ImageGallery-Phase7-Release` |
| 10k digest | `73209b0c0e0b50569aad453775c0e421e8864b91c3004de211ddd45e24a82729` |
| 50k digest | `5fa49a72117cb4180990d2a277c99b4f9fd5a35f49d345d4badad5d225500652` |

所有运行都使用 `env -i` 的最小环境、应用容器内 UUID 隔离根和专用 defaults suite。trace 与指标不记录照片路径、文件名或其他用户内容。

## 3. NP-702 Release 基线

### 3.1 App Launch

| 图库 | 到 Foreground | Initial Frame Rendering |
|---:|---:|---:|
| 10k | 1,062.7 ms | 157.5 ms |
| 50k | 1,083.4 ms | 158.9 ms |

App Launch 的首帧不代表 50k 后台启动工作已完成；文件可用性扫描和根视图查询仍会继续。因此交互 trace 在 10k 等待 8 秒、50k 等待 25 秒后开始，启动重叠样本另行保留而不混入稳态基线。

### 3.2 稳态交互 Time Profiler（20 秒窗口）

表中为 `总运行 CPU / 主线程运行 CPU`：

| 场景 | 10k | 50k |
|---|---:|---:|
| 筛选 | 141 / 84 ms | 353 / 284 ms |
| 滚动 | 152 / 79 ms | 281 / 279 ms |
| resize | 66 / 2 ms | 302 / 281 ms |
| Viewer | 139 / 81 ms | 341 / 283 ms |

50k 的 grid 更新中，`Photo.id.getter` 和 `NativePhotosCollectionGrid.Coordinator.update(from:)`稳定出现；这与应用内分段指标一致。

### 3.3 内存

| 图库 | Activity Monitor physical footprint 峰值 | RSS 峰值 |
|---:|---:|---:|
| 10k | 151.0 MiB | 302.7 MiB |
| 50k | 506.5 MiB | 838.2 MiB |

生产签名 Release 的 Allocations 注入在本机被 Instruments 拒绝；不修改正式签名，改用不注入代码的 Activity Monitor 对真实 Release 进程记录 physical footprint，并以 `ps` RSS 时间序列交叉验证。

### 3.4 冷缩略图缓存

隔离 cache 清空后，两种规模都只解码当前可见的 54 张图，未随图库总数增长：

| 图库 | decode 平均 | decode 最大 | disk write 平均 | grid snapshot apply |
|---:|---:|---:|---:|---:|
| 10k | 1.346 ms | 4.811 ms | 1.804 ms | 4.381 ms |
| 50k | 1.713 ms | 7.837 ms | 1.662 ms | 4.546 ms |

解码在后台 pipeline 中执行；当前风险不是 ImageIO 单张解码，而是全量 SwiftData/SwiftUI/AppKit 状态派生。

## 4. NP-703 成本量化

同一 Release 筛选动作的应用内聚合结果：

| 路径 | 10k | 50k | 50k 调用数 |
|---|---:|---:|---:|
| `PhotoMetadataSnapshotBuild` | 307.7 ms | 1,455.2 ms | 3 |
| `GridDataMapBuild` | 50.7 ms | 249.6 ms | 13 |
| `VisiblePhotoDerivation` 最大单次 | 18.8 ms | 82.6 ms | 2 |
| 文件记录 fetch | 220.2 ms | 1,143.3 ms | 1 |
| 文件存在性 scan | 308.7 ms | 1,430.5 ms | 1 |
| `StartupRecyclePurge` | 1.0 ms | 5.1 ms | 1 |

决策：

1. 深元数据快照和重复 grid 映射命中瓶颈，必须增量化。
2. 文件 fetch 必须离开主线程；总扫描仍保留，因为它维护“外部删除原片”的正确性。
3. 回收站清理未命中瓶颈，不为追求 LOC 变化而修改。
4. 当前可见派生单次在 50k 为约 83 ms，先纳入预算观察，不立即引入分页以免改变 Photos 式全库浏览语义。

## 5. NP-704 优化与前后对比

实现：

- `PhotoMetadataSnapshot` 改为只观察 query 成员身份；所有应用内元数据修改继续在写入边界调用 `invalidatePhotoData()`，并补齐 Viewer 相簿移动、相簿改名、标签改名三处遗漏。
- AppKit grid 使用 `visiblePhotosRevision`，只在照片集合变化时重建 ID、Photo 字典和索引；selection 同步由遍历全部照片改为按选中 ID 查索引。
- 文件记录 fetch 与存在性扫描改到独立 `ModelContext` 的 utility task，主线程只消费 Sendable 结果。

| 指标（50k） | 优化前 | 优化后 | 变化 |
|---|---:|---:|---:|
| 筛选主线程运行 CPU | 284 ms | 142 ms | -50.0% |
| 筛选总运行 CPU | 353 ms | 222 ms | -37.1% |
| 深/身份快照累计 | 1,455.2 ms | 74.2 ms | -94.9% |
| grid 映射累计 / 次数 | 249.6 ms / 13 | 53.5 ms / 2 | -78.6% / -84.6% |
| physical footprint 峰值 | 506.5 MiB | 453.1 MiB | -10.5% |
| RSS 峰值 | 838.2 MiB | 781.7 MiB | -6.7% |

后台文件 fetch 的总耗时没有降低（单样本约 1.67 秒），但已不再占用主线程；这是响应性优化，不把后台总耗时误报为吞吐提升。

## 6. NP-705 回归预算

版本化预算位于 `PHASE7-PERFORMANCE-BUDGET.json`。10k 与 50k 各使用 3 个有效聚合样本；基线取中位数，相对阈值为 `baseline × 1.30`，并要求单样本不超过绝对预算。

| 指标中位数 | 10k | 50k |
|---|---:|---:|
| identity snapshot 累计 | 14.943 ms | 75.683 ms |
| grid map 累计 | 10.314 ms | 53.156 ms |
| visible derivation 最大 | 17.229 ms | 85.501 ms |
| availability fetch（后台） | 347.106 ms | 1,724.992 ms |
| availability scan（后台） | 244.564 ms | 1,186.947 ms |

`check-phase7-performance-budget.py --check` 对两种规模均通过。手工 Release 预算也通过：50k physical footprint `< 600 MiB`、RSS `< 950 MiB`、筛选/滚动/Viewer 主线程运行 CPU 分别 `< 250/350/350 ms`，冷 decode 平均 `< 3 ms`、最大 `< 12 ms`，grid snapshot apply `< 8 ms`。

默认运行不加 `--check`，只输出 advisory；异构 CI 不直接使用本机绝对时间阻断。只有同机型/同环境的专用性能任务、至少三样本齐全时才启用 `--check`。

## 7. 复现与证据位置

```sh
scripts/prepare-phase7-library.sh 10000
scripts/prepare-phase7-library.sh 50000
scripts/record-phase7-launch.sh 50000
scripts/record-phase7-interaction.sh 50000 filter
scripts/record-phase7-memory.sh 50000
scripts/summarize-phase7-recording.sh np702 50000 filter
```

- trace：`/private/tmp/ImageGallery-Phase7-Traces/`
- 摘要：`/private/tmp/ImageGallery-Phase7-Summaries/`
- fixture 协议：`PHASE7-LARGE-LIBRARY-FIXTURE.md`
- 性能预算：`PHASE7-PERFORMANCE-BUDGET.json`

本机 unified log archive 持续报告 “URL did not refer to a valid log archive”，因此 `os-signpost` 表为空；Time Profiler、App Launch、Activity Monitor 表仍有效。为避免把环境故障伪装成 App 缺少 signpost，隔离运行同时写入只含操作名、次数和聚合耗时的 JSON。App Launch trace 的 process catalog 偶尔解析到旧 Debug 路径，脚本以明确的 Release 启动命令和 fixture 参数生成，交互 trace 则额外校验 Release 二进制路径；该本机 Instruments 显示问题不用于性能结论。

## 8. 验证

- Release build：通过；仅保留既有 `RecycleBinService` actor warning。
- Phase 7 定向单元回归：85/85 通过。
- Python 预算合同：3/3 通过。
- 10k/50k `--check`：均通过。
- static gate：通过；advisory 债务不作为本轮新增失败。
- shell 语法、Python compile、`git diff --check`：通过。
