# ImageGallery 当前交接

> 更新日期：2026-07-20
> 本文是快速入口，不是任务状态事实源。

当前正式整合分支为 `codex/worktree-consolidated-2026-07-20`。它从 `e49df753` 继续，将 2026-07-20 前累积工作拆分为产品代码与测试、质量/性能工具、发布自动化、项目文档和视觉证据五个可审查提交。完整验证为单元测试 870/870、UI 测试 37/37、Release build、static gate、Catalog 0 missing 和 release gate 8/8 通过。
> 任务状态、排序和验收只以 [`docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md`](docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md) 第 4 节与第 8 节为准。

## 1. 当前任务

请直接读取主计划第 8 节。交接文档不复制当前/下一任务，防止形成第二份队列。

## 2. 当前可信基线

NP-801 已完成发布回归：

- Swift Testing：866/866。
- XCUITest：37/37。
- Release build：通过。
- private-accessor gate：0 issue。
- i18n：0 issue。
- Localization Catalog：0 missing。
- release gate：8/8。
- Phase 7 性能预算 checker 合同：3/3。
- `git diff --check`：通过。

最终结果：

- Unit：`/tmp/ImageGallery-NP801-Final-Unit-2.xcresult`
- UI：`/tmp/ImageGallery-NP801-Final-UI-3.xcresult`

`/tmp` 中的结果可被系统清理；长期证据以主计划第 7 节的记录为准。

## 3. 当前生产边界

- 单主窗口，关闭后 App 保持运行，可通过 Dock/Window 重开。
- `MainWindowMode` 统一路由 Library、Viewer 和 Recycle Bin 的内容、标题和 toolbar。
- `LibraryToolbar`、`ViewerToolbar`、`RecycleBinToolbar` 为独立 surface。
- 网格使用 `NativePhotosCollectionGrid`；已删除 legacy SwiftUI grid/layout wrapper。
- 缩略图五档为 50 / 70 / 110 / 200 / 240 pt，默认 200 pt。
- 侧边栏 resize 保留目标列数，不把临时有效列数写回。
- Viewer 支持指针中心双击缩放、平移、键盘/按钮/手势导航，inspector 不覆盖 toolbar。
- 文件导入、重命名和永久删除保留 recovery journal / staging。
- Settings 为独立 utility scene，外观可选跟随系统/浅色/深色。
- 当前语言为 en / zh-Hans / zh-Hant；语言修改下次启动生效。

详细架构见 [`ARCHITECTURE.md`](ARCHITECTURE.md)。

## 4. 常用命令

```bash
# 统一静态检查
python3 scripts/run-static-analysis.py

# 单元测试
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests \
  test

# UI 测试
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests \
  test

# Release 配置门禁
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Release \
  -destination 'platform=macOS' \
  build
ruby scripts/release-gate.rb
git diff --check
```

完整说明见 [`TESTING.md`](TESTING.md)。

## 5. 数据与工作树安全

- 2026-07-20 前累积的大型工作树已在独立整合分支中分批收口；安全快照分支 `codex/worktree-safety-2026-07-20` 仅用于防丢失，不得改写或并入正式历史。
- 不得在测试中读写默认图库或删除用户托管原片。
- 不得删除 SwiftData store、recovery journal、`Photos/` 或 `PendingDeletion/` 以规避失败。
- 若本地存在未跟踪的 `HANDOFFtmd`，它只是历史快照，不是当前入口，不应加入生产提交。

## 6. 后续任务领取

1. 打开主计划第 4 节，确认任务状态。
2. 打开主计划第 8 节，只领取唯一“当前任务”。
3. 用同一 NP 编号同步实现、验证和文档。
4. 全部 gate 通过后，同一轮更新主计划第 4、7、8 节。
