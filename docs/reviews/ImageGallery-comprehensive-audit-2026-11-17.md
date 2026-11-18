# ImageGallery 全面审查报告 · 2026-11-17

> **审查范围**：功能逻辑与潜在 bug、未完成/缺失功能、交互流程、UI 一致性、排版与响应式、可访问性与用户体验。
> **审查方式**：源码静态审查 + 项目自带扫描工具（magic-number / enum-completeness / private-accessor / toolbar-i18n / swiftdata-query / animation-hotpath / localization-catalog）+ 契约测试（94 OK）。
> **结论基调**：这是一个工程成熟度很高的代码库（537 个 Swift 源文件、122 个单元测试文件、21 个 UI 测试文件、约 60 份历史审计文档）。数据安全关键路径（导入、回收站、彻底删除、文件重链）均有撤销 / toast / tombstone / 调和机制，**未发现 P0 阻断级缺陷**。主要问题集中在**文案治理一致性**与**少数功能缺口**，多为 P1/P2。

---

## 0. 执行摘要

| 级别 | 数量 | 主题 |
|---|---|---|
| P0 阻断（数据丢失 / 崩溃 / 状态错乱） | **0** | 未发现 |
| P1 重要（一致性 / 功能缺口 / 需产品决策） | 3 | 本地化文案割裂、RAW 导入与配对缺失、幻灯片间隔不可配置 |
| P2 体验优化 | 5 | 魔法间距字面量、魔法数字、重复 .help()、热路径动画、注释中英混用 |
| 待真机验证 | 4 | VoiceOver、缩略图锚点/框选手感、多显示器/深浅色、幻灯片节奏 |

---

## 1. 问题清单（按严重程度）

### P1-1 本地化文案体系割裂（一致性 · 中高影响）

**模块/页面**：相簿概览（`AlbumOverviewView.swift`）、标签概览（`TagOverviewView.swift`）、查看器工具栏（`ViewerToolbar.swift`）、胶片带（`PhotoViewerFilmstripView.swift`）。

**判断依据**：项目已建立 `Copy` 枚举文案体系（`UI/Models/Copy/`，约 30 个文件、1011 处引用），用于统一管理所有用户可见文案。但仍有多个视图绕过该体系，直接内联 `String(localized:defaultValue:)`：

- `AlbumOverviewView.swift`：**26 处**内联（如 L59/62 空状态、L214-215 置顶菜单、L220/230/236 文件夹菜单、L298 搜索提示、L376/384 管理菜单、L405/407/425/438 调整顺序 sheet、L476/478/483/491/503/516/537 文件夹管理 sheet）。
- `TagOverviewView.swift`：**13 处**内联（L53-57 空状态、L70/72 分区标题、L93 搜索提示、L174 合并菜单、L192-194/197-198/211 合并 sheet）。
- `ViewerToolbar.swift:167`：`String(localized: "viewerToggleSlideshow", ...)`。
- `PhotoViewerFilmstripView.swift`：4 处。

**对用户的影响**：
1. 文案无法在 `Copy` 枚举集中治理，容易与同义文案漂移（同一概念出现两种措辞）。
2. 使用**过于泛化的 key**（如 `"save"`、`"add"`、`"albumPin"`），在 `Localizable.xcstrings` 中与其他模块的 key 发生命名冲突或含义模糊的风险高，后续本地化（英/繁）易错。
3. 与全项目「Copy 枚举优先」的约定背离，新增维护者会混淆「何时用 Copy、何时内联」。

**建议（可执行）**：把这 4 个文件的内联文案全部迁入 `Copy` 枚举（新增 `Copy+AlbumOverview.swift` / `Copy+TagOverview.swift` 或并入现有 `Copy+SidebarText` / `Copy+EmptyState`），key 采用模块前缀（如 `albumOverviewEmptyTitle`、`tagMergeTitle`）避免泛化冲突；`defaultValue` 保留但 key 收敛到枚举。迁移后用 `localization-catalog-audit.py`（当前 0 missing）回归。

**优先级**：P1（一致性债务，非用户可见崩溃，但影响长期维护与 i18n 质量）。

---

### P1-2 RAW 导入与 RAW+JPEG 配对缺失（功能缺口 · 需产品决策）

**模块/页面**：导入模块（`Features/Import/Core/ImageImporter.swift`、`ImageContentValidator.swift`）。

**判断依据**：导入白名单硬编码为 `jpg, jpeg, png, heic, heif, tiff, tif, gif, bmp, webp`（`ImageImporter.swift:41`），**不含任何 RAW 格式**（CR2 / NEF / ARW / DNG / RAF 等）。全库无 RAW+JPEG 成对管理逻辑（grep `raw|sidecar|pairedAsset` 仅有无关的变量名命中）。顶层审查纲领 V1.0 已把「RAW/JPEG 是否作为一个逻辑照片」列为待确认项——现可确认：**当前完全未实现**。

**对用户的影响**：对标 Apple Photos 的图库管理产品，Photos 原生支持 RAW 导入与 RAW+JPEG 配对显示；缺失意味着：
1. 用相机拍 RAW+JPEG 的用户无法导入 RAW 文件，图库对专业/半专业用户不完整。
2. 「删除一张」的语义无需区分配对资产（当前单文件语义），但若未来补 RAW 支持时没有配对设计，会直接产生误删另一半文件的数据风险。

**建议（可执行）**：
- 短期：明确产品范围。若 RAW 不在本期范围，在 `docs/` 记录决策并关闭该待确认项（避免反复评估）。
- 若纳入：先补 RAW 白名单 + `ImageContentValidator` 的 UTType 判定，再设计「配对资产」身份模型（basename + 拍摄时间 + 目录多重校验，禁止仅按 basename 配对，V1.0 已有此约束），删除/导出走配对语义并加回归测试。

**优先级**：P1（范围确认后可能升级为数据安全相关 P0）。

---

### P1-3 幻灯片间隔不可配置（功能缺口）

**模块/页面**：查看器（`Features/PhotoViewer/Views/PhotoDetailView.swift:677-689`）。

**判断依据**：`runSlideshow()` 硬编码 `try? await Task.sleep(nanoseconds: 3_000_000_000)`（固定 3 秒），`UserDefaultsKeys` 中无任何幻灯片间隔 key，设置页无对应控件。Apple Photos 提供多档间隔（如 1/3/5/10 秒）。

**对用户的影响**：播放节奏不可调，长图/慢浏览用户无法控制；与「对标 Photos」的体验目标存在差距。

**建议（可执行）**：新增 `UserDefaultsKeys.slideshowIntervalSeconds`（默认 3），在设置页「查看」分组加一个分段控件（如 1/3/5/10 秒）；`runSlideshow()` 改读设置值；`Task.sleep` 时长用 `TimeInterval` 常量化。注意在 `accessibilityReduceMotion` 下可考虑默认关停或提示（当前无此处理）。

**优先级**：P1 偏低 / P2 偏高（功能缺口，但使用频率低）。

---

### P2-4 魔法间距字面量（一致性 · 项目扫描工具实测 7 处）

**模块/页面**：`ToastView.swift:102`、`DuplicateReviewView.swift:207/208/246`、`PhotoViewerFilmstripView.swift:142/143/314`。

**判断依据**：项目自带 `scripts/scans/magic-number-scan.py` 实测输出 7 处 `.padding` 字面量：

```
.padding(.vertical, 10)        ToastView.swift:102
.padding(.horizontal, 6)       DuplicateReviewView.swift:207
.padding(.vertical, 3)         DuplicateReviewView.swift:208
.padding(10)                   DuplicateReviewView.swift:246
.padding(.horizontal, 7)       PhotoViewerFilmstripView.swift:142
.padding(.vertical, 4)         PhotoViewerFilmstripView.swift:143
.padding(.horizontal, 6)       PhotoViewerFilmstripView.swift:314
```

**对用户的影响**：这些间距脱离项目 4pt/8pt 基础单位的 `Spacing` token 体系（xs=4/sm=8/md=12/lg=16），在字号缩放（Dynamic Type / fontScale）与深浅主题下与相邻元素产生视觉不一致。

**建议（可执行）**：改用 `Spacing` token（`Spacing.sm`/`Spacing.md` 等就近取整），跑 `magic-number-scan.py` 回归至 0。

**优先级**：P2。

---

### P2-5 魔法数字 440（缩略图目标像素硬编码）

**模块/页面**：`AlbumOverviewView.swift`（`AlbumCoverImage` 结构体，L602/606/622）。

**判断依据**：相簿封面缩略图请求硬编码 `targetPixelSize: 440`，与项目其它缩略图尺寸走 `ThumbnailRenderConfiguration` / `ThumbnailSizingPolicy` 的约定不一致。

**对用户的影响**：无直接可见问题；但该值未与缓存策略统一，不同缩放/Retina 倍率下封面清晰度可能不匹配，属维护隐患。

**建议（可执行）**：提为 `AlbumOverviewLayout.coverPixelSize` 常量（或复用 `ThumbnailRenderConfiguration`），加注释说明 440 的选取依据。

**优先级**：P2。

---

### P2-6 重复 `.help()` 修饰符（死代码）

**模块/页面**：`AlbumOverviewView.swift`（`AlbumFolderManagerSheet` 内删除文件夹按钮，L511/L513）。

**判断依据**：同一按钮连续应用两次**完全相同**的 `.help(String(localized: "albumFolderDeleteHint", ...))`，中间隔一行 `.accessibilityLabel(Copy.a11yDeleteAlbumFolder)`。

**对用户的影响**：功能上无害（第二次以相同值覆盖第一次），但属 copy-paste 残留，误导后续维护者。

**建议（可执行）**：删除 L513 的重复 `.help()`。

**优先级**：P2（一行改动，顺手修）。

---

### P2-7 热路径容器内动画（advisory）

**模块/页面**：`PhotoInfoInspectorView.swift:227`。

**判断依据**：`scripts/scans/animation-hotpath-scan.py` 实测 1 处——`.animation(value:)` 写在 hot path 容器（ScrollView/LazyVStack/Grid）上。扫描器本身标注「Photos 范式保留，不强改」，属 advisory 级。

**对用户的影响**：若该容器在长列表/高频刷新下触发动画，可能产生轻微布局抖动；当前未量化，不构成明确性能回退。

**建议（可执行）**：留观；若后续用 Instruments 发现该 inspector 在大图库下出现 Hitches，再将该动画下移到具体 leaf 控件。

**优先级**：P2（低）。

---

### P2-8 注释语言混用（风格）

**模块/页面**：全库（如 `PhotoDetailView.swift` 文件头为中文注释、行内为英文；`UserDefaultsKeys.swift` 头中文）。

**判断依据**：同一文件、同一函数层级内中英文注释混用，无统一约定。

**对用户的影响**：无运行时影响；仅影响代码可读性与团队协作一致性。

**建议（可执行）**：在 `CONTRIBUTING.md` 明确注释语言约定（建议：用户可见文案用中文说明、技术说明用英文或统一中文），此后新代码遵循，存量不强改。

**优先级**：P2（低，非功能）。

---

## 2. 各维度评估结论

### 2.1 功能逻辑与潜在 bug
**结论：健康。** 关键路径抽查（回收站 `ContentViewModel+Recycle.swift`、彻底删除 `GridViewModel+PermanentRemoval.swift`、导入、Quick Look `QuickLookController.swift`）均有：
- 撤销栈（`undoManager.registerUndoOnlyResult`）+ toast 反馈；
- 删除后选择/焦点/锚点调和（`PhotoRemovalReconciliation`、`removalTombstones`）；
- Quick Look 空格 toggle 抽为纯函数 `QuickLookTogglePolicy` 可单测。

**未发现**：`TODO`/`FIXME` 标记、`fatalError`（仅 `init(coder:)` 样板与 fixture 的 `precondition`）、`try!`/`as!` 强解包（仅 `#Preview` 与一个编译期常量正则）。

### 2.2 未完成/缺失功能
- RAW 导入与 RAW+JPEG 配对（见 P1-2）。
- 幻灯片间隔设置（见 P1-3）。
- 其余 V1.0 纲领中「待确认」的 RAW 相关语义已在上文闭环。

### 2.3 交互流程
**结论：设计充分。** 查看器（`PhotoDetailView`）具备：可中断切换（`prepareNextTransition`）、滑动翻页（`minimumDistance: 80` 水平主导判定）、胶片带/幻灯片/缩放反馈、响应式 inspector（宽窗口 drawer vs 窄窗口浮动面板 + 文本编辑时不重排父级）。网格 cell（`NativePhotoCollectionItem`）复用回收时同步恢复缓存缩略图避免闪占位。

### 2.4 UI 一致性
**结论：整体优秀，少数离群。** Design token 体系（`Typography`/`Spacing`/`Surface`/`Radius`/`Elevation`）覆盖全面，但存在上文 P2-4/5 的少量硬编码字面量，以及 P1-1 的文案体系割裂。

### 2.5 排版与响应式
**结论：已针对性打磨。** 设置页已改 `.formStyle(.grouped)`（禁用 `.columns` 的 label 列宽病）；查看器 inspector 有断点路由；相簿/标签概览用 `.adaptive` 网格；工具栏用原生 `ControlGroup` 簇。未发现新的跨窗口尺寸布局缺陷（需真机多宽度矩阵复核）。

### 2.6 可访问性
**结论：关键交互面覆盖良好，长尾待实测。** 网格 cell 通过 `NSCollectionViewItem` 的 `@objc accessibilityLabel` + `accessibilityPerformPress` 提供原生 AX group；侧边栏（21 处 AX 标注）、工具栏（`.help()` tooltip + AX）覆盖充分；查看器切图有 `AccessibilityAnnouncement` 播报。但部分容器视图（如 `PhotoDetailView` 自身）AX 依赖子控件合成，需 VoiceOver 真机走查确认「相片→选中状态→批量操作结果」链路完整。

### 2.7 用户体验
**结论：成熟。** 空状态（`EmptyStateView`）、错误（`GalleryError` + `fatalErrorAlert`）、加载（占位图/缓存降级）、反馈（toast）齐备；动画统一经 `Animations.resolved(_, reduceMotion:)`，`Reduce Motion` 下正确降级。

---

## 3. 分优先级整改路线

### 立即做（低风险、局部、可独立提交）
1. 修 P2-6：删重复 `.help()`（1 行）。
2. 修 P2-5：`440` 提为常量（3 处）。

### 短期（1 个小 PR / 批）
3. 修 P2-4：7 处 `.padding` 字面量 → `Spacing` token，`magic-number-scan.py` 回归至 0。
4. 推进 P1-1：`AlbumOverviewView` + `TagOverviewView` 文案迁入 `Copy` 枚举（工作量约 40 条 key），`localization-catalog-audit.py` 回归。

### 需产品决策后做
5. P1-2：确认 RAW 是否入范围；入则先设计配对身份模型再实现（数据安全敏感）。
6. P1-3：幻灯片间隔设置项（小改动，可与第 4 条同一批）。

### 真机验证清单（本环境无法跑 GUI，建议在普通终端完成）
- VoiceOver 完整走查：侧边栏 → 网格 cell → 打开 → 切图 → 返回。
- 缩略图滑块高频拖动、Command/Shift 多选、拖拽框选的锚点与选中保持（V1.0 基线 B/C/D）。
- 深浅色、多显示器、全屏、窄窗口下的布局稳定性。
- 幻灯片 3 秒节奏与 Reduce Motion 下的表现。

---

*报告结束 · 审查人：UI Designer · 数据来源：源码静态审查 + 项目扫描工具 + 契约测试（94 OK）*
