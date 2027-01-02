---
id: ARCHITECTURE-SPM-MODULARIZATION-ASSESSMENT
title: SPM 模块化可行性评估
type: architecture
status: candidate
version: 1.0
created: 2027-01-02
updated: 2027-01-02
scope: 单 app 模块结构向本地 Swift Package 拆分的边界、成本与迁移顺序
---

# SPM 模块化可行性评估

2027-01-02 对 R-04（模块边界 / SPM）做只读评估。结论：**当前不拆分为 SPM 包**；先以脚本门禁固化分层依赖方向，待出现明确收益信号后再按本页的阶段顺序推进。本文只评估，不改动工程配置与源码。

## 现状

工程包含 5 个 Swift 目标：`ImageGallery`（app）、`ImageGalleryTests`、`ImageGalleryUITests`、`ImageGallerySafariExtension`、`ImageGalleryNativeHost`。生产代码是**单一 app 模块**，源码由 `PBXFileSystemSynchronizedRootGroup` 同步（`ImageGallery`、`ImageGalleryTests`、`ImageGalleryUITests`、`ImageGallerySafariExtension`、`NativeHost`、`Shared`、`TestSupport`），没有本地或远程 Swift Package。

生产代码 584 个 Swift 文件、约 6.5 万行，按目录分层如下：

| 层 | 文件 | 行数 | import SwiftUI | import SwiftData | import AppKit |
|---|---:|---:|---:|---:|---:|
| `App` | 15 | 1,720 | 7 | 6 | 8 |
| `Core` | 55 | 6,339 | 4 | 3 | 10 |
| `Data` | 3 | 182 | 0 | 3 | 0 |
| `Domain` | 79 | 6,045 | 1 | 7 | 0 |
| `Features` | 86 | 12,976 | 61 | 5 | 38 |
| `Presentation` | 73 | 7,731 | 28 | 18 | 6 |
| `Scenes` | 144 | 17,408 | 106 | 17 | 48 |
| `Services` | 62 | 7,800 | 0 | 22 | 12 |
| `UI` | 67 | 4,866 | 56 | 0 | 24 |

分层职责约定见[工程目录地图](directory-structure.md)。

## 支持拆分的信号

- **依赖方向大体干净**：`Services` 62 个文件 0 个 import SwiftUI；`UI` 67 个文件 0 个 import SwiftData；`Domain` 的 6 个 `@Model` 与 `@Query` 集中在模型与持久化层附近。`Services` 里有 7 个文件在注释中提到 `ContentViewModel`，但没有代码级引用。
- **门禁已覆盖体量与复杂度**：文件/目录/类型预算与复杂度预算均为只减不增，单文件最大 394 行，可移动的边界相对清晰。
- **跨层连接面集中**：`ModelContext` 出现在 Services 20、Presentation 10、Scenes 9 个文件；`Copy.` 在 8 个层被引用（Scenes 53、Features 34、Presentation 19、UI 11、App/Core/Services 各少量，定义在 Domain 44 个文件）；`Typography.`/`Spacing.` 只出现在 Features、Scenes、UI。这些是拆分时的主要 import 迁移面，而不是任意散落的耦合。

## 反对当前拆分的证据

- **边界渗漏需要先逐文件清理**：`Domain/Models/Tag.swift` 与 `Domain/Preferences/AppearanceMode.swift` import SwiftUI；`Core/Undo/` 4 个文件 import SwiftUI；`Core` 另有 3 个文件 import SwiftData；`Features` 有 5 个 Sheet/Inspector 文件直接 import SwiftData。`Presentation` 的 ViewModels 有 28 个文件 import SwiftUI、18 个 import SwiftData。这些文件不先归位，任何“纯模型/纯服务/纯 UI”模块都会被一个文件牵连出整条依赖链。
- **测试迁移面大**：`ImageGalleryTests` 有 169 个文件使用 `@testable import ImageGallery`。拆模块后跨模块内部符号不再被这个 import 暴露，需要逐文件补 `@testable import` 对应模块，并处理 `package`/`public` 访问控制（当前生产类型大多为 internal）。
- **本地化与资源仍在 app 包**：1385 个文案键位于 `ImageGallery/Localizable.xcstrings`，`Copy` 只在源码里拼 key；把 Domain/UI 移到 SPM 后，若包内单元测试或 Preview 需要独立运行，必须显式处理资源 bundle，否则运行时依赖 app 的 main bundle。
- **Swift 6 工具链风险**：Swift 6 语言模式刚在 Xcode 26.6 上绕过两处 `@isolated(any)` 闭包 reabstraction 的 IRGen 崩溃；拆分模块会引入新的跨模块 thunk 与 `@MainActor` 边界，老工具链（CI 的 Xcode 26.6）上出现同类编译器缺陷的概率未知。
- **收益信号尚未出现**：本机干净 `build-for-testing` 约 1 分钟（2027-01-02 多次实测 53–59 秒），CI 30–40 分钟中耗时主要在双语言测试运行与覆盖率收集，而非单模块编译并行度；当前是单人维护、只交付一个 macOS app、零远程依赖策略不变，模块化带来的编译期隔离收益还兑不成可感改善。
- **迁移成本**：需要新增 `Package.swift`、把目录移出同步根组、改 app 目标链接产品与资源、同步 `ImageGallery.xctestplan` 与 `scripts/check-project-layout.py` 的路径约定，并验证 Xcode 26.6 与 27.3 两套工具链。

## 若未来拆分：目标模块图

按依赖只能自外向内（箭头指向被依赖方）：

```text
ImageGallery (app: App, Scenes, Presentation ViewModels, Resources)
  ├─ ImageGalleryFeatureUI (Features, 可选)
  │     └─ ImageGalleryUI (DesignTokens, Components, 偏好/色标映射)
  │            └─ ImageGalleryDomain (Copy/Term/Language, Preferences, Feedback, Selection, 域模型)
  ├─ ImageGalleryServices (Library/Backup+Restore, Import, FileOperations, Editing, RecycleBin, AppleScript)
  │     ├─ ImageGalleryDomain
  │     └─ ImageGalleryCore (Formatting, Utilities, Cache, Metadata, 非 SwiftUI 的 Undo/runtime 辅助)
  └─ ImageGalleryCore
```

前置条件：`Tag` 的 SwiftUI 依赖下沉为 UI 层扩展、`AppearanceMode` 的 SwiftUI 映射移回 `UI/Models/Preferences`、`Core/Undo` 的 SwiftUI 扩展拆到 UI 层、`Features` 的 5 个 SwiftData 视图把查询交还 ViewModel 或注入值。完成这些归位后，`Domain`/`Services`/`UI` 三层可以做到只依赖 SwiftUI 或 SwiftData 其中一个，模块图才成立。

## 分阶段迁移顺序（触发后再启动）

| 阶段 | 内容 | 退出条件 |
|---|---|---|
| 0 | 归位边界渗漏文件；新增 import 方向静态契约，禁止 `Services`/`UI`/`Domain` 反向依赖 | 契约脚本在 `run-static-analysis.py` 中生效 |
| 1 | 抽取 `ImageGalleryDomain`（纯值类型、Copy、偏好枚举、反馈模型；先不含 SwiftData 模型） | 该包不 import SwiftUI/SwiftData，app 与测试全绿 |
| 2 | 抽取 `ImageGalleryUI`（DesignTokens + Components，依赖 Domain） | 包测试可独立运行；app 构建耗时变化有记录 |
| 3 | 抽取 `ImageGalleryServices`（保持 0 SwiftUI；依赖 Domain/Core + SwiftData 模型所在包） | 测试 import 迁移完成，双语言 `ImageGalleryTests` 全绿 |
| 4 | 视收益决定是否拆 `ImageGalleryFeatureUI`；`Scenes`/`Presentation`/`App` 留在 app 目标 | 单项收益（增量编译、预览隔离）有数据支撑，否则停在阶段 3 |

每个阶段单独提交、单独回退，不混合行为改动。迁移期间保持 `ImageGalleryTests` 双语言配置、覆盖率下限（`ImageGallery.app` 口径）与增量格式门禁有效；若覆盖率统计因目标拆分改变分母，需要同步更新 `scripts/coverage-baseline.json` 的记录方式。

## 当前建议（无明确收益信号时）

1. **先做阶段 0 的前半**：把上面的边界渗漏文件作为普通重构归位，不加包。这本身降低理解成本，也是“触碰即偿还”的自然延伸。
2. **用静态契约替代编译期边界**：在 `scripts/` 增加分层 import 方向检查（如 `Domain` 不 import SwiftUI/SwiftData、`UI` 不 import SwiftData、`Services` 不 import SwiftUI），接入 `run-static-analysis.py`；成本远低于拆包，且能防止耦合回流。
3. **触发信号**（任一出现再启动迁移）：生产目标干净构建超过 2–3 分钟并成为日常瓶颈；维护者增加到 3 人以上、需要按层并行改动；需要把某层复用到第二个 app/扩展目标；SwiftUI Preview 或测试编译时间明显受单模块拖累。
4. **工具链前置**：真正拆包前先确认 CI 工具链升级到已修复 `@isolated(any)` IRGen 崩溃的 Xcode 版本，并保持 Swift 6 严格并发与 `MainActor` 默认隔离设置在包目标上一致。
