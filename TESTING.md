# ImageGallery 测试指南

> 更新日期：2026-11-16
> 本文只描述当前测试入口。历史数量和旧套件名不作为验收依据。

## 1. 发布前默认矩阵

一条命令跑完整矩阵，并给出可判定的结论：

```bash
scripts/run-acceptance.sh                 # 静态门禁 + 扫描器自测 + 单元 + UI + Release 构建 + 发布门禁
scripts/run-acceptance.sh --static-only   # 只跑静态部分，秒级
scripts/run-acceptance.sh --unit-only     # 静态 + 单元/集成
scripts/run-acceptance.sh --skip-ui       # UI 需要可交互图形会话
```

脚本逐项记录 exit code，把每个 stage 的 PASS/FAIL、耗时与结果包路径打成一张表；任何一项失败都以非 0 退出，`--report <path>` 额外输出 Markdown 结论，`--keep` 保留派生数据以便排查。单个用例的排查仍按 §3 的定向命令进行。

需要完全自定义路径时，手写矩阵如下（每项都必须单独检查 exit code）：

```bash
# 每轮矩阵使用唯一 ID；后续每一项都必须单独检查 exit code。
RUN_ID="release-$(date +%Y%m%d-%H%M%S)"

# 1. 静态与本地化检查
python3 scripts/run-static-analysis.py

# 2. 扫描器自测
python3 -m unittest discover -s scripts/tests -v

# 3. 单元/集成测试
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-Unit-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID-Unit.xcresult" \
  test

# 4. UI 测试
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-UI-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID-UI.xcresult" \
  test

# 5. Release 配置和项目门禁
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Release \
  -destination 'platform=macOS' \
  build
ruby scripts/release-gate.rb

# 6. 差异格式
git diff --check
```

NP-801 最终基线是 866 项 Swift Testing 测试和 37 项 XCUITest 通过。数量会随后续任务变化；验收看当次矩阵的 Unit/UI result bundle 组合，不要把“单一全绿”误解为两个 target 必须写入同一 bundle，也不用文档中的旧数字反推成功。

## 1.1 本机可运行性：Debug 与 Release 的签名差异

仓库没有配置 `DEVELOPMENT_TEAM`，也没有描述文件，构建走 **ad-hoc 签名**。在这种签名下同时开启 App Sandbox，应用会在启动瞬间以 SIGTRAP 退出（exit 133），test runner 根本无法建立连接——这是本套测试长期“从未在本机跑过”的根因。因此两类配置从 2026-11-16 起明确分工：

| 设置 | Debug（app target） | Release（app target） |
|---|---|---|
| `CODE_SIGN_ENTITLEMENTS` | `ImageGallery/ImageGallery-Debug.entitlements`（无 app-sandbox） | `ImageGallery/ImageGallery.entitlements`（含 app-sandbox） |
| `ENABLE_APP_SANDBOX` | `NO` | `YES` |
| `ENABLE_HARDENED_RUNTIME` | `NO` | `YES` |
| `CODE_SIGN_INJECT_BASE_ENTITLEMENTS` | `YES`（注入 `get-task-allow`，否则测试包注入被拒） | `NO` |

规则：

1. **只有 Release 产物需要沙盒与硬化运行时**。`scripts/release-gate.rb` 的 C1/C2 只校验 Release 侧；把这两项在 Debug 打开会立刻让本地测试失效。
2. Safari 扩展 target 两侧都保持 sandbox + hardened runtime，它由 Safari 加载，不参与测试宿主注入。
3. 若将来配置了正式开发团队与描述文件，可以把 Debug 恢复为沙盒 + 硬化运行时、删除 `ImageGallery-Debug.entitlements`，同时把 C1/C2 改回双侧校验。
4. `get-task-allow` 只出现在 Debug 签名里。验证方法：`codesign -d --entitlements - --xml <app>` 应能看到该键。

### 启动即退出的另一种可能：旧 schema 的 SwiftData store

如果应用（非测试宿主）启动后立刻退出，先看 stderr 是否出现：

```
CoreData: error: Cannot use staged migration with an unknown model version.
URL: file:///Users/<user>/Library/Application Support/default.store
```

这说明默认图库的 store 是旧 schema，当前 `ImageGallerySchema` 不接受这种 staged migration。**不要直接删除 store**：先备份 `default.store`（含 `-wal` / `-shm`）再决定是迁移还是重建。单元测试宿主使用内存库（`isUnitTesting()` → `ModelConfiguration(isStoredInMemoryOnly: true)`），不受该问题影响。

## 1.2 runner 起不来时的排查顺序

按报错原文对号入座，不要凭“测试挂了”去改产品代码：

| 报错 | 含义 | 处理 |
|---|---|---|
| `hung before establishing connection`（约 6 分钟后） | 测试会话容器创建被拒，runner 一直等握手 | 检查 `~/Library/Daemon Containers` 是否可写；沙盒化的终端/自动化环境（包括 Agent 会话）里必然失败，换普通终端 |
| `exited with code 0 before establishing connection` | 宿主 app 启动后立刻退出 | 直接运行 `.app/Contents/MacOS/ImageGallery` 看 stderr，先排除 §1.1 的签名与 store 问题 |
| 结果包 `total=0` | 没有测试记录，runner 未执行 | `scripts/summarize-xcresult.py` 会报 `EMPTY`，按上两行排查 |
| `目标应用未进入前台（state=…）` | 隔离根未被 app 接受，app 回落到开发者真实图库并因旧 store 退出 | 见 §1.3：runner 只发 UUID，目录由 app 创建 |
| 编译期 `external macro implementation type 'ObservationMacros...' could not be found` | 宏插件服务器被沙盒拒绝 | 加 `--disable-swift-sandbox`（等价于 `OTHER_SWIFT_FLAGS=-disable-sandbox`），普通终端不要开 |

任何一项失败都用 `--keep` 重跑一次保留现场，再按 §3 与 §7 做定向复跑与归因；不要用“重跑一次就绿”收尾。

## 1.3 UI 测试隔离根的创建权

`ImageGalleryUITests-Runner.app` 自身跑在 `com.iridescent.ImageGalleryUITests.xctrunner` 沙盒里，**它在 app 的容器和真实用户目录下都建不了目录**（`EPERM`）。因此：

- runner 只负责生成 UUID 并把它作为 `-uitest-storage-root` 传进去；
- 目录由目标 app 在 `AppRuntimeEnvironment.modelConfiguration()` 里创建，位置固定为 `<自己可见的 Application Support>/ImageGallery/UITestRuns/<UUID>`；
- app 侧 `validTestStorageRoot()` 只接受上述两种基址（真实家目录 / 自己的容器）下的 UUID 子目录，其他路径一律拒绝，所以 Debug 启动参数无法把图库重定向到别处；
- 每次跑完会留下一个 UUID 根，runner 删不掉，因此 app 在隔离启动时清理 **2 小时前** 的兄弟目录（`purgeStaleUITestRoots`），并发运行不会被误删。

早期实现让 runner 自己 `mkdir`，一旦 Debug 去掉 App Sandbox，这一步就必然失败，表现为每个用例空等 60 秒后报 `has not loaded accessibility`。

## 2. 分层

### 2.1 静态门禁

`scripts/run-static-analysis.py` 统一运行：

- private accessor 跨文件访问 gate。
- i18n 扫描 advisory。
- Localization Catalog 缺失值 gate。

旧 `access-scan.py` 基于正则推断 Swift 语义，在已通过编译器与回归的当前代码上仍会产生大量高级别误报，已于 NP-803 移除。访问控制以编译器和 private-accessor gate 为准，其他源码模式使用 `bug-scan.py`。

`scripts/release-gate.rb` 检查 sandbox、hardened runtime、entitlements、Privacy Manifest、公证 CI 入口和 Xcode project 结构。

`bug-scan.py` 仍可用于源码模式扫描，但发布请优先使用上述统一入口，避免漏掉 Catalog 和 private-accessor gate。

### 2.2 `ImageGalleryTests`

单元和集成测试使用 Swift Testing，主要覆盖：

- SwiftData schema、migration policy 与模型默认值。
- `ContentViewModel`、`GridViewModel`、`UserSettings` 状态转移。
- 选择、排序、筛选、搜索、拖放、批处理和缩略图档位策略。
- 导入、托管文件、回收站、恢复日志、缩略图缓存。
- Viewer 缩放、导航、toolbar action 和 inspector presentation。
- 菜单/键盘路由、AX 状态、Copy/Term 和设置可用性。
- 10k/50k fixture 生成器和 Phase 7 性能预算 checker 合同。

不要恢复已删除的 `GridLayoutTests`、`MasonryMathTests`、`ThumbnailLayoutModeTests` 或 `ThumbnailVisibleRegionTests`；这些对应的生产类型已不在当前路径。

### 2.3 `ImageGalleryUITests`

UI 套件使用真实 App 和隔离 fixture，覆盖：

- 导入、选择、上下文菜单、删除/撤销、回收站恢复与清空。
- 相簿、标签、智能文件夹和搜索。
- 桌面式网格选择、键盘焦点和侧边栏 resize 列数稳定性。
- Library/Viewer toolbar 替换、Viewer 按钮/键盘/手势导航和返回定位。
- 设置窗口隔离、菜单命令、外观、本地化和辅助显示状态。
- 视觉基线附件与启动性能指标。

UI 测试用例之间不共享默认库。`BaseUITestCase` 为每个测试生成独立的：

- SwiftData store。
- PhotoStorage 根目录。
- UserDefaults suite。
- 启动参数中的小型照片 fixture。

## 3. 运行定向测试

```bash
# 单个 Swift Testing suite
RUN_ID="selection-$(date +%Y%m%d-%H%M%S)"
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/ContentViewModelSelectionTests \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID.xcresult" \
  test

# 单个 UI test class
RUN_ID="viewer-$(date +%Y%m%d-%H%M%S)"
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID.xcresult" \
  test
```

每次使用独立 `-derivedDataPath` 和 `-resultBundlePath`，防止旧结果或并行 runner 干扰归因。Xcode 要求 result bundle 目标不存在；重跑时使用新名称，不覆盖用于归因的旧 bundle。

这条规则每次运行会留下约 500 MB 的派生数据。**跑完一轮后执行 `scripts/clean-build-caches.sh`（默认干跑，加 `--apply` 才删）**，只保留最新的 1 个目录。不要等到磁盘告警才清理：磁盘紧张时 `xcodebuild` 会以不直观的方式失败，容易把环境问题误判成测试失败。

## 4. 测试隔离规则

1. 不使用生产 `UserDefaults.standard` 作为测试状态。
2. 涉及 `ModelContainer` 或全局缓存的 suite 按需使用 `@Suite(.serialized)`。
3. 清理在测试开始前执行，保证“start clean”。
4. UI 测试只通过 `AppRuntimeEnvironment` 的受限启动参数使用隔离路径。
5. 测试不得删除、重命名或扫描用户默认图库。
6. 测试 fixture 只使用小型生成图片或项目内非用户数据。

## 5. UI 测试稳定性

- 优先查询稳定 AX identifier，不根据坐标或层级序号判断。
- Lazy Grid 只向 AX 发布可见 cell。需要多 cell 交互时先标准化缩略图档位或滚动到目标。
- AppKit 上下文菜单是临时 AX 树。先确认菜单出现，必要时重试一次右键操作，再从照片 cell 的 menu 子树点击，避免和主菜单同名项冲突。
- 窗口标题、`viewerToolbarBack`、`nativePhotoGrid` 等是跨视图状态标记，不依赖 SwiftUI 容器自动生成的 AX 类型。
- 不以“重跑一次通过”直接判定 flaky。至少保留原失败 bundle，在同一环境独立复跑失败用例 3 次，每次使用不同的 `RUN_ID`/产物路径，比较失败点是否漂移，并用代码/AX 证据说明失效假设。同一生产行为重复失败必须修复产品。

## 6. 性能测试

Phase 7 使用可复现的 10k/50k 隔离图库。入口：

```bash
scripts/prepare-phase7-library.sh 10000
scripts/prepare-phase7-library.sh 50000
scripts/record-phase7-launch.sh 50000
scripts/record-phase7-interaction.sh 50000 filter
scripts/record-phase7-memory.sh 50000
```

预算与基线：

- `docs/audit/PHASE7-PERFORMANCE-BASELINE-2026-07-17.md`
- `docs/audit/PHASE7-PERFORMANCE-BUDGET.json`
- `scripts/check-phase7-performance-budget.py`

预算 checker 使用由 fixture 运行产生的三个或更多 aggregate metrics JSON：

```bash
python3 scripts/check-phase7-performance-budget.py \
  docs/audit/PHASE7-PERFORMANCE-BUDGET.json \
  --photo-count 50000 \
  --metrics /path/to/run-1.json /path/to/run-2.json /path/to/run-3.json \
  --check
```

只有同机型/同环境且每个规模至少 3 个有效样本时才使用 `--check` 作为阻断门禁；其他环境仅 advisory。

## 7. 失败归因

1. 先读 result bundle 的具体失败断言。
2. 定向复跑失败用例，判断是确定性回归还是 runner/AX 时序。
3. 确定性产品问题回到拥有该行为的模块修复。
4. 修改测试前先证明原断言依赖了失效的环境、AX 或数据假设。
5. 定向测试通过后重跑所属矩阵；Phase 8 关闭需要同一次最终矩阵生成的 Unit/UI bundle 组合全绿。

## 8. 新增测试

- 纯策略/计算：优先 Swift Testing。
- ViewModel/service 数据安全：使用隔离 ModelContainer 和临时 PhotoStorage。
- 菜单、toolbar、first responder、窗口、真实拖放或 AX：使用 XCUITest。
- 性能：先定义 signpost/aggregate 指标和数据集，再采样。
- 视觉：保留截图附件，同时需要活动窗口人工复核；snapshot 不单独关闭视觉项。
