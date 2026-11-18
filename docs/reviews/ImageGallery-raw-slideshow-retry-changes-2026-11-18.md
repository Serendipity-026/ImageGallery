# RAW 导入与配对 + 幻灯片间隔 + retry 修复 — 改动总结

日期：2026-11-18

## 一、落地清单（三块）

### 1. storageUnavailable retry 空闭包修复
- `AppError+GalleryError.swift`：`storageUnavailable.recovery` 的 `.retry({})` 死代码占位 → 返回 `nil`，并注释说明 persistent banner 的 retry 由 UI 层 `checkStorage()` 接线，`.retry` 仅留给 `.fatal` 错误（`MainWindowFatalAlert`）。

### 2. 幻灯片间隔可配置
- 新增 `SlideshowInterval` 枚举（1/3/5/10 秒，`Int` rawValue 即秒数），对标 macOS Photos 档位。
- `UserDefaultsKeys.slideshowInterval` + `Settings.swift` 持久化 + `Settings+Appearance` typed computed + `Settings+Reset` 重置。
- 设置页「大图查看」分组新增 menu Picker；`PhotoDetailView.runSlideshow` 用 `interval.nanoseconds` 替代硬编码 `3_000_000_000`。
- `TimeConstants.nanosecondsPerSecond` 收口纳秒换算；修 `magic-number-scan.py` 豁免路径 bug（`Config/TimeConstants` → `TimeConstants`，实际文件在 `Core/Constants/`）。

### 3. RAW 导入白名单 + RAW+JPEG 配对（完整闭环）
**白名单**：`ImageImporter.supportedRAWExtensions` 新增 16 个格式（cr2/cr3/nef/nrw/arw/raf/orf/rw2/pef/dng/srw/3fr/erf/iiq/dcr/rwl）；`supportedImageExtensions = 常规 10 ∪ RAW`。经 `UTType` 实证**排除 x3f/mef/kdc**（动态 UTI，`conforms(to: .image)` 为 false，会被验证器拒绝）。拖拽入口 `ImportViewModel.supportedImageExtensions` 改为引用 `ImageImporter` 单一来源，消除重复白名单。

**配对（JPEG 为主 + 完整闭环，用户确认）**：
- `Photo.rawFileURL: URL?` —— **轻量迁移，不 bump schema**。项目惯例：字段级变化（rating/trashedAt/markupData）走 SwiftData 轻量迁移，V1→V4 版本号只对应「新增表」。
- `ImageImporter+Pairing.swift`：`detectRawJPEGPairs` 纯函数，同 basename（大小写不敏感）识别 RAW+JPEG 对。
- `ImageImporter+Import.swift`：配对 RAW 不作为独立 Photo，而是复制后存入对应 JPEG 的 `rawFileURL`；RAW 复制失败降级为纯 JPEG（不阻断主文件导入）；取消/失败补偿统一经 `allManagedFileURLs` 删除主文件 + 配对 RAW。
- `RecycleBinService.swift`：永久删除 candidate 构建 `compactMap → flatMap`，`survivingPaths` 纳入 `rawFileURL`，配对 RAW 随主文件一起 stage（journal 允许多条同 photoID，已确认）。

**无需改动的模块**（语义天然正确）：
- 软删除（recycle）只改 `trashedAt` 不动文件，RAW 随主文件软删/恢复。
- 导出用 `photo.fileURL`（JPEG 主文件），RAW 作为存档不随导出。
- 备份覆盖整个 `Photos/` 目录，RAW 自动纳入；恢复时 `rawFileURL` 字段随 SwiftData 自动恢复。

## 二、测试
- 新增 `ImageImporterPairingTests.swift`（5 用例：同名配对、大小写不敏感、孤立 RAW 不配对、一 JPEG 多 RAW 取首个、无关 basename 不配对）。
- 更新 `ContentViewModelImportTests`（扩展名计数 10 → 26）、`DomainModelTests`（拆分视频/RAW 断言，RAW 不再是 unsupported）。

## 三、验证结果（全绿）
- 契约测试 94 OK · `magic-number-scan` 0 issue · `git diff --check` 干净 · `localization-catalog-audit` 0 missing · `swift6-mode-scan` 无新增（既有 `@unchecked Sendable` 告警与本次无关）。

## 四、已知限制与后续验证点
- **编译/实机验证**：本环境跑不了完整 `xcodebuild`（超时），以上为静态契约 + 扫描验证。建议在普通终端跑一次 `xcodebuild build` 确认编译，再实机验证：导入 RAW、导入 RAW+JPEG 对（确认合并为单条、删除时 RAW 一并清理）。
- **RAW 解码能力边界**：白名单只保证 `UTType` 层面 `conforms(to: .image)`；个别新相机 codec（如某些 CR3）能否被当前 macOS 的 ImageIO 实际解码，取决于系统版本，解码失败会走正常导入失败路径。
- **独立 RAW 的尺寸精度**：无配对的 RAW 独立导入时，`width/height` 记录的是内嵌预览尺寸（ImageIO 返回的预览，非全像素）。配对场景不受影响（尺寸取自 JPEG）。
- **同名多 RAW**：一个 basename 下多个 RAW 时，仅第一个与 JPEG 配对，其余按独立 RAW 导入。
