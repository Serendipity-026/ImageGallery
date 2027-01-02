# 工程工具入口

[AI-00 独立沙盒探针](../docs/evidence/ai/AI-00/README.md)使用 `bash scripts/ai/run.sh 3` 做本机冒烟验证。

从包含 ImageGallery.xcodeproj 的 Git 根运行。保留 CI 与开发环境已有的入口，按职责查找工具。

使用 `scripts/verify.sh quick`、`standard` 或 `full` 运行[分级验证](../docs/standards/quality-gates.md)。`python3 scripts/engineering-health.py` 输出 Swift 统计与待审候选。加 `--check` 检查受控跨层引用与存量例外。加 `--compare-root <基线检出目录>` 输出前后规模、复杂函数、超长文件与重复窗口的增减 JSON。函数元组依次为路径、名称、行数、分支、嵌套深度及参数数，指标改变时同时记录旧项移除和新项加入。重复片段按规范化内容匹配，位置仅供定位。文档头和主计划分别由 check_documents.py 和 document-status-audit.py 检查。后者同时核对 NP-1906 的 40 个设计子项、执行顺序和完成证据，并输出首个未完成项。

|职责|入口与约束|
|---|---|
|本机启动|本地可选的 script/build_and_run.sh 由 .codex 环境引用，两者均被忽略。独立检出可直接用 Xcode 打开工程，选择 ImageGallery scheme|
|日常验证|[目录检查](check-project-layout.py)（>400 行文件、>15 文件目录与 >800 行跨片段类型按 [size-budgets.json](size-budgets.json) 只减不增，拆分后跑 `--update-budgets` 收紧）、[复杂度预算](check-complexity.py)（候选函数的分支/嵌套/行数/参数按 [complexity-budgets.json](complexity-budgets.json) 只减不增，拆分后跑 `--update-budgets` 收紧）、[静态门禁](run-static-analysis.py)、[swift-format 只读检查](lint-swift-format.sh)（默认检查改动的 Swift 文件；CI 的 `Build and Test` job 用 `--changed-since` 强制检查本次改动文件，浅克隆下直接对比两棵树、diff 失败显式退出，`workflow_dispatch` 无变更集时跳过，无基线时退回 `--head-commit`（无父提交则跳过）；配置见 [.swift-format](../.swift-format)，不回写源码）、[UI 冒烟子集](run-ui-smoke.sh)（发布前必跑；`--suite` 在可交互图形会话运行完整 `ImageGalleryUITests` 目标，记录见[发布清单](../docs/v1.0-release-checklist.md)）、[验收矩阵](run-acceptance.sh)、[结果摘要](summarize-xcresult.py)、[扫描器测试](tests/)|
|质量|[根扫描器](../bug-scan.py) 是 CI 固定入口，其他源码扫描放入 [scans](scans/)。[文档状态](document-status-audit.py)、[本地链接](check-docs-links.py)、[覆盖率摘要](coverage-summary.py)（读取 `xcrun xccov` JSON 输出分层与关键事务基线；`--baseline coverage-baseline.json` 对 `ImageGallery.app` 行覆盖率设保守下限，低于基线 −1pp 时失败）、[注释规范](check-comment-style.py)（新文件头/英文注释、`@unchecked Sendable` 同步纪律，基线见 [comment-style-baseline.json](comment-style-baseline.json)；`--stats` 输出豁免与中文注释存量，跟踪见 [engineering-health.md](../docs/quality/engineering-health.md)）、[测试文案导出](export-test-strings.py)（把 `Localizable.xcstrings` 投影为 `TestSupport/TestLocalizations.json`，供测试按语言解析预期文案；`--check` 由静态门禁调用）、[本地化](localization-catalog-audit.py)、[受控资产预算](check-tracked-asset-budget.py)（大文件默认 420 MB，超限时先迁出或复审后再调阈值）在此维护|
|图标|[符号清册](scans/symbol-inventory.sh)使用 Xcode 自带的 SwiftSyntax 和 AppKit，复跑方式见 [DS-10.4](../docs/evidence/phase19/ds21/DS-10.4/README.md)|
|浏览器|[扩展同步](sync-browser-extensions.sh) 从 Safari Resources 单向覆盖 Chrome 的七个镜像。另有 [Chrome 打包](package-chrome-extension.sh)、[宿主构建](build-native-host.sh) 与 [安装](install-chrome-native-host.py)。日常验证只比对，不安装|
|性能|phase7、record-phase7、summarize-phase7 系列共用[运行环境](phase7-runtime.sh)，对照[性能基准](../PERFORMANCE_BASELINES.md)|
|发布|[预检](release-preflight.sh)、[发布门禁](release-gate.rb) 与[发布指南](../docs/notarized-distribution-runbook.md)|
|维护|[缓存脚本](clean-build-caches.sh) 默认仅预览。带 --apply 会删除整个匹配目录，包括日志。先确认无活跃构建并备份测试结果。旧名 ReviewDerivedData 与 BrowserVerification 需单独核对|
|提交|[提交消息检查](check-commit-msg-noise.sh) 与 [hooks](hooks/) 的相对链接须同时保留|

新增入口先检查 GitHub Actions、脚本间调用、Xcode、文档与 scripts/tests 中的路径约定。只用于本机的输出放在忽略的 build/ 或系统临时目录。每次 Xcode 验证使用新的派生目录，日志与结果包按运行编号归档。
