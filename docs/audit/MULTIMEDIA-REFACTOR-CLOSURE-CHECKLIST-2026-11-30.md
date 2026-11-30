# 多媒体统一图库改造：工作树收口清单

日期：2026-11-30 · HEAD `98746172`（检查点）· 分支 `codex/worktree-consolidated-2026-07-20`（未推送）
状态：改造在途（用户确认改造继续）。本清单只记录改造停笔后的收口顺序，不是第二份任务队列；任务状态仍以 `docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md` 为唯一事实源。
执行地图：提交单元、顺序、门禁矩阵与 221 个路径的归属见 `docs/audit/MULTIMEDIA-REFACTOR-CLOSURE-COMMIT-MAP-2026-11-30.md`。
进度：2026-11-30 21:35 已提交检查点 `98746172`（219 文件），收口第一阶段完成；剩余 F1–F5 修复批次，证据见 `docs/evidence/closure-checkpoint-2026-11-30.md`。

## 0. 收口前必须知道的两条事实

1. **28 个已暂存新增文件（`A`）是构建必需的改造文件**（schema V5/V6/V7 快照、`LibraryMediaKind`、`MediaFileValidator`、`VideoThumbnailGenerator`、`ExternalMediaOpener`、`SettingsSidebar`、扩展资源、相关测试与 `tiny-video.mp4` 等）。只提交它们（或其中一部分）HEAD 编不过：工作树里旧的实时 `ImageGallerySchemaV5` 定义已删除，但那个删除尚未提交，会报 `'ImageGallerySchemaV5' is ambiguous for type lookup`。
2. **不要一次性 `git add -A && git commit`**：工作树同时包含已完成的安全/测试修复、在途改造与证据文档。收口必须按逻辑边界分批，并用 pathspec 提交显式排除不想带的暂存项（`git commit -- <路径...>`）。

## 1. 提交边界

### 1.1 已提交的独立修复（不要重复做）

| 提交 | 内容 |
|---|---|
| `c59a1a95` | 恢复/导入 journal 目录不可读时大声失败；release-gate 计数 bug 与 lint 转义修正 |
| `f6827c7c` | 多媒体计划、扩展基线证据等 4 篇文档 |
| `478da353` | 9 个恢复/删除服务 44 个测试 + 单元测试基线证据 |

### 1.2 待提交（改造方）

- 工作树 191 M + 28 A + 1 D，全部属于在途改造（含已 staged 的 28 A）。建议由改造 agent 停笔后按「schema 快照 / 多媒体核心 / 扩展 / UI / 测试」等逻辑边界分批提交。
- 硬约束：`ImageGallery/UI/Models/ImageGallerySchemaV5.swift`、`V6`、`V7` 与 `ImageGallery/UI/Models/ImageGallerySchema.swift`（删除旧 V5 实时定义）必须同一提交，否则 HEAD 编译失败。
- `docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md` 已在索引中，随改造提交。

## 2. 门禁红灯（收口完成的判定标准）

| 项 | 2026-11-30 现状 | 收口动作 |
|---|---|---|
| `release-gate.rb` | 2 failures，均为 C6 | 拆分两处 `.task` 闭包 |
| `run-static-analysis.py` | PASS（本地化 12 键 ×3 语已补） | 保持 |
| `ImageGalleryTests` | 1156 tests / 135 suites 可运行，2 个既有断言滞后 | 更新断言 |
| `scripts/tests`（Python 契约） | 116 tests / 7 failures | 逐项对齐代码或契约 |
| `.mjs` DOM 测试 | i18n 已修；parity/CI 未接线 | 决定接线范围 |
| UI 测试 | 本轮未跑（需 GUI 会话） | 收口验收重跑 |

### 2.1 C6 两处（改造新增代码）

- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/AlbumOverviewView.swift:595` — `.task` 闭包 12 statements（限额 10）
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:322` — `.task` 闭包 13 statements

做法：把闭包体按语义拆成私有 async 方法（如数据准备 / 状态同步两段），`.task` 只调用。

### 2.2 两个滞后的单元测试断言

- `ImageGalleryTests/ContentViewModelStateTests.swift:191` — 仍断言 `grid.currentViewTitle == "全部照片"`，改造已改标题文案。
- `ImageGalleryTests/Phase6PresentationPolicyTests.swift:10-13` — 仍断言 `SettingsLayoutMetrics` 为 680/440/740/480，改造已调整窗口尺寸。

### 2.3 七个 Python 契约失败（改造代码与 HEAD 契约漂移）

- `test_settings_spacing_uses_design_tokens`
- `test_settings_views_use_typography_tokens_only`
- `test_production_text_uses_typography_tokens`
  ← 指向 `Scenes/Settings/Views/SettingsView+Components+SettingRow.swift` 回退 `ScrollView` + 硬编码字号（在途改造）
- `test_library_selection_cluster_is_always_mounted`
- `test_library_toolbar_exposes_document_actions`
  ← 工具栏 / 选区 cluster 改造（在途）
- `test_current_schema_is_the_live_model_owner`
  ← 改造把 V5 声明移出 `ImageGallery/UI/Models/ImageGallerySchema.swift`，契约仍按旧位置查找
- `test_background_reports_rejection_and_failure_counts`
  ← `background.js` 的 accepted/opened 组合判定与契约断言的字符串不一致

收口时二选一：把代码改回契约，或修改契约并写明动机；不允许保留红灯。

### 2.4 .mjs 与浏览器扩展

- `scripts/tests/web_extension_i18n_test.mjs` 已修（11 checks passed）：`background.js` 的 `getManifest` 读取移到本地化块之后，沙箱不再因缺 `api.runtime` 报错。
- `scripts/tests/safari_popup_test.mjs` 仍未跟踪、CI 未执行；`scanner.js` 与 `picker.js` 的规则 parity 尚未收口。CI 目前只跑 `python3 -m unittest discover -s scripts/tests -p 'test_*.py'`，所有 `.mjs` DOM 测试都未接线。
- 结论：扩展 parity 要么与 `scanner.js` 一起收口并接线 CI，要么明确记录为暂不接线，不能留"有测试但不跑"。

## 3. schema 与旧库兼容（已拍板：不兼容旧图库）

用户已确认项目仍处开发阶段、不需要旧图库兼容。决策记录：`docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md`（已暂存）。

待办（收口时一次做完，涉及改造方文件）：

1. 删除 V1→V7 死迁移段：`ImageGallery/UI/Models/ImageGalleryMigrationPlan.swift:44-50` 当前仍保留 7 段 `.lightweight`，但 V1–V7 已无任何可达起点。
2. 历史快照 `ImageGallerySchemaV5/V6/V7.swift` 标注为历史参考或删除；当前基线只保留 V8（`ImageGallerySchema.swift` 的 `ImageGallerySchema`）。
3. `ImageGallery/Core/Constants/ImageGalleryLibraryFormat.swift:10`：`currentSchemaVersion = "7.0.0"` → `"8.0.0"`；同步 `:5` 注释与 `:11` `readableBackupSchemaVersions`（只含 `"8.0.0"`）。
4. `ImageGalleryTests/ImageGallerySchemaTests.swift:101-105` 的 `"7.0.0"` 断言同步为 `"8.0.0"`。
5. 迁移测试改为「当前 schema 建库 → 关闭 → 重开」基线测试（`PhotoColorLabelMigrationTests`、`ProjectHierarchyMigrationTests` 目前用工作树旧快照新建库，快照一改测试就自洽，拦不住真实回归）。
6. 重写 `docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md`（当前 M，禁止并发写）：删掉「V5 绑定快照/V6 实时类、不修改 V1–V5」等过期表述，写明开发期不兼容与 loud-fail 策略。
7. 校正 `ARCHITECTURE.md:114`（仍写 V5）与 `docs/ROADMAP.md`（M，相位描述过期）。

必须保持的安全契约：旧库打不开时不得自动删除/移动/重建，只弹 critical alert（`ImageGallery/App/.../PersistentStoreBootstrap.swift`，注释 `Never resets, moves, or deletes a store merely because opening failed`）；DEBUG 才可提供需用户二次确认的重置入口。

## 4. 多媒体模型仍是临时方案（收口后继续）

- `Photo` 没有 `mediaKind` 列，媒体类型由文件地址推导（`LibraryMediaKind.candidate(for:)`）；非图片宽高固定写 0×0。
- 已修：查看器与幻灯片过滤非图片（`LibraryMediaKind.isRenderableInViewer` + `GridViewModel.immersivePhotos`）。
- 剩余 P1（来自 A 类只读评审，供后续批次）：
  - 「重新定位原片」未按类型分派，视频/音频/文档选原片必失败（`ContentViewModel+FileRelinking.swift:35-48`）。
  - 非图片 0×0 被当作 `.square` 参与形状筛选/智能文件夹（`PhotoStats+Filter.swift:101-104`）。
  - 视频缩略图失败没有负缓存、每帧重试（`VideoThumbnailGenerator.swift:31`）。
  - 审计 / 重复审查界面把 0×0 显示成「0 × 0」（`BatchPhotoInfoInspectorView.swift:288-289`、`DuplicateReviewView.swift:208`）。
  - 混合选择旋转把跳过的非图片计入失败。
  - 放宽 `ImageContentValidator` 后，扩展名与真实类型可能不一致（filename/导出/外开按错后缀）。
- 媒体类型 badge、`webLink` 死分支、`durationSeconds` 算出即丢属后续功能，不在收口范围。

## 5. 文档与治理

- 已修（2026-11-30）：`HANDOFF.md` 的「运行时测试无法执行」结论与基线数字、`CHANGELOG.md` 的开发期说明与「v1.0.0 未发布」事实、`docs/v1.0-release-checklist.md` 的 6 Secrets 预检与门禁现状。
- 收口后更新：`docs/README.md` 索引（M）、`docs/ROADMAP.md`（M）、`ARCHITECTURE.md:114`、`docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md`（M）。
- 治理现状：分支未推送、无 git tag、1054+ 未推送提交；Release 依赖 6 个 GitHub Secrets（见 `docs/v1.0-release-checklist.md` 第 2 / 2.1 节）。

## 6. 推荐收口顺序

1. 改造 agent 停笔，确认 `git status` 稳定。
2. 全量 `build-for-testing` + 单元 target（伪终端方式，见 `docs/evidence/unit-test-baseline-2026-11-30.md`）。
3. 修 2 个滞后断言 + 7 个 Python 契约 + 2 处 C6。
4. 按逻辑边界分批提交（pathspec 排除无关暂存项）。
5. schema 简化（第 3 节）与文档校正。
6. 重跑 `run-static-analysis.py`、`release-gate.rb`、Python 契约、`.mjs` 与 UI 测试。
7. 更新主计划、设计总册与证据。
8. 配 6 个 Secrets → dry_run → 打 tag 发布。
