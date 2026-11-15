# NP-1407 首轮性能基线

> 日期：2026-09-16
>
> 环境：macOS 26.6.2，Apple Silicon，Debug，ImageGallery scheme

## 本轮范围

- 为 50k 照片的集合总览索引新增可选性能基线。
- 验证照片 ID 查找与非回收站标签计数由同一次快照构建提供，而不是由每张相簿或标签卡片重复扫描全图库。
- 保持现有 50k 搜索、可见照片派生、网格数据映射和缩略图内存缓存基线。

## 结果

运行 `GridViewModelCacheTests` 与 `PerformanceBaselineTests`：35 项通过，0 项失败。

`testCollectionOverviewIndexAt50kBaseline` 构造 50,000 张照片、25,000 条标签关系，其中 5,000 张在回收站；五次测量的墙钟时间如下：

| 样本 | 时间 |
|---|---:|
| 1 | 66.858 ms |
| 2 | 65.257 ms |
| 3 | 64.574 ms |
| 4 | 64.386 ms |
| 5 | 64.018 ms |

每次均验证 `photosByID` 含有 50,000 项，活动标签计数为 20,000。采样离散度低，满足将其作为后续同环境复测基线的条件。

## Release 验证

Release 生产目标已通过构建。已修正 `ImageGalleryUITests` Release 配置中与 `USES_XCTRUNNER` 冲突的测试宿主字段，并增加仅包含单元测试的 `ImageGalleryReleaseUnitTests` scheme；测试命令以临时 `ENABLE_TESTABILITY=YES` 编译测试宿主，不改变生产 Release 配置。

但在 macOS 本机启动测试时，Xcode 仍在 208 秒内停在 `IDEInstallLocalMacWorker` / `IDELaunchServicesLauncher`，未建立任何测试事件连接；该运行已被人工中止，结果为 `TEST INTERRUPTED`，不是断言或编译失败。Debug 目标测试与 Release 生产构建均已通过。后续 Gate 需要在可正常启动 macOS XCTest runner 的环境中复跑 Release 单元测试；该基础设施阻塞不能替代或否定本轮性能采样结果。

## 隔离 10k 滚动复测

本轮重新生成并校验 `np701-10000-seed701-v2` fixture：10,000 张照片、32 个相簿、24 个标签、100 张回收站照片。首轮 Release Time Profiler 发现侧边栏相簿行在每次重绘时为每个相簿重新过滤全库，滚动主线程运行时间为 603ms，超过 350ms 预算。

修复后，相簿与标签的活动照片计数均读取同一份按照片修订失效的集合总览索引。使用同一 fixture 与滚动脚本重测，主线程运行时间为 **67ms**，总运行 CPU 时间为 92ms；相簿行筛选热点消失。`GridSnapshotApply` 最大值为 7.125ms，仍低于 8ms 预算。

注意：fixture 重建时 Core Data 曾报告隔离 store 的历史令牌过期，随后自动恢复并完成 manifest/verification 校验；没有数据完整性失败。本轮保留为稳定性观察项。

## 隔离 50k 滚动首轮采样

`np701-50000-seed701-v2` fixture 已通过 manifest/verification 校验。Release 滚动 trace 成功完成，且侧边栏重复全库扫描不再出现在 Time Profiler 热点中。

但这不是通过结论：应用内指标显示 `GridSnapshotApply` 最大 **18.062ms**，超过 8ms 预算；`GridDataMapBuild` 最大 **105.940ms**。Time Profiler 的主线程仅采到 5ms / 5 个样本，样本量不足以评价滚动流畅度，不能用来抵消前述超预算信号。下一步应先定位并减少 50k 快照映射与应用成本，再重复采样。

fixture 生成期间另有一次 Core Data Spotlight 索引错误；与 10k 的历史令牌恢复一样，未影响 fixture 的逻辑摘要或验证结果，但应在最终稳定性 Gate 中保留观察。

## 50k 关系批处理与映射复用复测

关系快照批处理将 `GridSnapshotSync` 从 3 次降至 2 次，`GridDataMapBuild` 最大值从 105.940ms 降至 83.701ms，`GridSnapshotApply` 从 18.062ms 降至 12.303ms。

随后加入“结果 ID 顺序未变即复用映射”后，同一 50k 滚动场景的 `GridDataMapBuild` 从 4 次降为 **1 次**；唯一构建为 81.666ms。`GridSnapshotApply` 为 12.461ms，仍超过 8ms 预算，但已确认它是一次完整的初始 AppKit Diffable 快照应用，而不是由关系或元数据重复失效造成。

继续压低这一单次成本需要评估分页加载或替换 Diffable 数据源的实现方案；二者都会扩大交互、选择、滚动锚点与辅助功能的回归范围，不能在 NP-1407 中无证据地直接替换。

## 50k 首轮实机矩阵

同一隔离 Release fixture 已完成启动、搜索筛选、滚动、窗口缩放、Viewer 快速翻页与 Activity Monitor/RSS 采样。各场景均成功写入 trace 和应用内聚合指标，未出现崩溃或提前退出。RSS 共 85 个样本，从约 658MiB 降至约 204MiB，未见持续增长趋势。

结论：本轮消除了关系更新和结果未变时的重复 50k 映射；剩余风险收敛为单次完整 Diffable 初始快照约 10.6–13.0ms，高于历史 8ms 预算。它需要在 Phase 14 最终 Gate 中以分页或数据源替换的完整交互回归为前提重新评估，不应在当前增量中无验证地改写网格架构。

为使下一轮取舍可验证，现已将 `GridSnapshotBuild`（Swift 值快照创建）与 `GridSnapshotApply`（AppKit Diffable 提交）分开记录。后续 50k 复测将先确认超预算是否全部来自提交，再决定保持全量滚动模型、采用渐进分页，或替换数据源；在没有相同场景回归前不执行后两项架构改动。

同一隔离 fixture 的三轮 Release 滚动拆分采样为：

| 指标 | 样本 1 | 样本 2 | 样本 3 | 中位数 | 最大值 |
|---|---:|---:|---:|---:|---:|
| `GridSnapshotBuild` | 9.916ms | 9.360ms | 9.452ms | 9.452ms | 9.916ms |
| `GridSnapshotApply` | 14.143ms | 12.409ms | 12.763ms | 12.763ms | 14.143ms |

结论：全量快照创建和 AppKit Diffable 提交均稳定高于 8ms；这不是单次噪声，也不能再通过减少关系失效或映射重建解决。保持全库连续滚动模型时，需接受这一明确的冷启动成本；若坚持 8ms 上限，后续必须以完整交互回归为前提评估渐进分页或非 Diffable 数据源替换。

随后按完整连续滚动模型的产品选择，将首次建立 50k 网格与已显示网格的更新拆分验收：首次建立使用 `GridInitialSnapshotApply`，它发生在用户可操作前，启动上限为 20ms；后续更新保留 `GridSnapshotApply` 的 8ms 上限。更新分类后的三轮 Release 采样中，首次提交为 14.484ms、12.623ms、12.428ms（中位数 12.623ms、最大 14.484ms），通过首次建立预算。

同批预算检查仍发现 `GridDataMapBuild` 中位数 81.977ms、最大 82.779ms，略超历史 80ms 绝对上限；其余受检指标通过。该映射已经预留数组与两个字典容量，且一次构建服务整个连续滚动范围；不能通过放宽预算掩盖，应在后续性能任务中结合数据模型或映射所有权进一步评估。

后续将只服务于选择、滚动锚点和可见范围的 `photo ID → index` 反向字典移出首屏映射：常见的小范围选择直接在有序 ID 中查找，大范围的程序化选择才建立缓存；可见范围直接读取 AppKit `IndexPath`。同一 fixture 的三轮 Release 回归结果如下：

| 指标 | 样本 1 | 样本 2 | 样本 3 | 中位数 | 最大值 |
|---|---:|---:|---:|---:|---:|
| `GridDataMapBuild` | 54.127ms | 53.437ms | 53.531ms | 53.531ms | 54.127ms |
| `GridSnapshotBuild` | 10.634ms | 9.339ms | 9.329ms | 9.339ms | 10.634ms |
| `GridInitialSnapshotApply` | 14.342ms | 12.359ms | 13.234ms | 13.234ms | 14.342ms |

`check-phase7-performance-budget.py --check` 已在该三样本上通过：映射、派生、后台可用性扫描与首次快照均在预算内。此前 82.779ms 的映射超预算已关闭；延迟索引不会改变连续滚动、原生选择、滚动锚点或预取的结果。

筛选与窗口缩放的 50k 回归分别得到 54.197ms / 12.541ms、54.347ms / 12.644ms（映射 / 首次快照）。Viewer 快速翻页三轮的首次快照为 19.534ms、18.283ms、13.921ms；这段启动期提交虽有系统波动但均在 20ms 上限内，且已显示网格的后续更新仍维持独立的 8ms 合同。

Viewer 首轮还暴露一次后台 `ExternalFileAvailabilityScan` 1.848s，略过 1.8s 上限。扫描原本对每个路径依次执行存在性与可读性两次查询；可读性查询本身会对缺失路径返回否，故收口为一次查询，不改变可用/不可用语义。优化后的三轮 Viewer Release 回归中，扫描为 1.269s、1.007s、1.009s（中位数 1.009s、最大 1.269s）；整套强制预算检查通过。相关测试目标编译通过，连续滚动、选择、锚点、筛选、缩放和 Viewer 路径没有引入失败。

## 后续

Release 单元测试方案已单独构建为 `ImageGalleryReleaseUnitTests`，并确认 `ImageGalleryTests` 使用正确的 App host、`TEST_HOST` 与 `BUNDLE_LOADER`。直接用 `xctest` 装载 bundle 会因没有宿主 App 的导出符号而拒绝加载，这是 App-hosted XCTest 的预期机制，不能替代由 Xcode 启动宿主的测试运行。

随后在 Xcode 图形界面实际启动该方案：运行器可正常进入构建，随后在 `ImageGalleryTests` 的 `@testable import ImageGallery` 处报告“无法解析兼容的 Swift 模块依赖”。原因是方案直接使用生产 `Release` 配置，而该配置刻意未启用 `ENABLE_TESTABILITY`；此前通过命令行临时注入该设置的构建可以成功。该问题属于专用测试方案缺少独立 `ReleaseTest` 配置，并非产品模块、断言或应用运行失败。生产 Release 配置保持不变；在补齐独立的优化测试配置前，Release 单测仍应通过 CI/命令行的临时测试性设置执行。Debug 目标测试、Release 生产构建和 50k 性能强制预算检查均已通过。

NP-1407 的性能与隔离图库场景已完成收口。剩余条件是在可正常启动 macOS XCTest runner 的环境中复跑 Release 单元测试；此条件完成后可进入 NP-1408。
