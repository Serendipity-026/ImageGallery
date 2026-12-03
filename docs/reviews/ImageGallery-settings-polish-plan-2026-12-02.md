# ImageGallery 设置页审美与体验审查 · 打磨优化方案

- 日期：2026-12-02
- 审查对象：设置窗口，820×600，通用 / 图库 / 查看 / 浏览器四栏；浅色与深色
- 代码基线：`9043f5e2`（表中行号按此基线；P0 落地后部分行号已后移）
- 约束：先出方案；P0/P1/P2 均已按方案落地；报告另存 docs/reviews
- 路径：下文文件路径均相对于 ImageGallery/ 应用仓库根目录
- 方法：`frontend-design` 判断调性，`ui-ux-pro-max` 检索具体规则；以实际截图为证据，不以读代码想象画面

## 1. 实际看到了什么

### 通用
- 左侧栏选中“通用”是实心暖棕，右侧“外观”分段选中的“浅色”也是同一块实心暖棕。两个“当前项”同等用力。
- 内容只到“恢复全部为默认”，下方约三分之一是空白。内容区标题“通用”与侧栏选中项重复；这是 macOS 设置的常规做法，不单独列为问题。
- 下拉框右缘基本齐，但和查看页的粗滑杆、开关不是一套控件语言。

### 图库
- “数据文件夹”的路径 `Library/Application Support` 浮在左侧标题和右侧“在 Finder 中显示”之间，像第三个控件。
- “默认导入文件夹”的值“未设置”则靠近右侧按钮，和数据路径不在同一条值列。
- “创建备份…”是白字暖棕实心按钮，“恢复备份…”是边框按钮；主次关系明确，但白字对比度不足。
- 页面内容只到“恢复图库偏好”，右侧有滚动条；行与行之间靠细线分隔，密度是舒服的。

### 查看
- 两条 220pt 滑杆的已填充段和圆点都是近黑（深色模式近白），在整页棕色开关和棕色分段中间，像两根黑色进度条。
- 开关、分段、滑杆三种控件三种语言：开关是棕色胶囊，分段是棕色块，滑杆是墨色细线。视觉上不像同一套设置控件。
- 分组之间的 24pt 间距和行内 12pt 间距是稳定的，问题不在间距总量。

### 浏览器
- Safari 是棕色主按钮，Chrome 是次级按钮；状态“状态未知”是灰色小字。页面下半部大面积空白。
- 代码里 `SettingsLinks.helpDocs`、`issueTracker` 已经定义，但全项目没有调用。用户在这个页面遇到扩展问题时，没有“帮助文档 / 报告问题”的出口。
- Safari 启用状态和 Chromium “通信组件已登记”会用 `systemGreen` 作 11pt 文本前景；警告 notice 用 `systemOrange` 作 12pt 文本前景。它们有图标和文字，不只靠颜色，但小字号系统色在浅色底上读起来吃力。

### 键盘
- Tab 进入设置侧栏后，按 Home 可以把选中从“浏览器”切到“通用”，但画面上没有任何焦点环。
- 这是之前按“视觉安静”要求去掉行焦点环留下的结果；现在侧栏整列可聚焦、可用方向键，却没有替代的可见焦点提示。键盘用户不知道焦点在哪。

## 2. 定调：它现在像什么，应该像什么

**现在像：把 macOS 系统设置整体刷成暖棕。**
骨架、字体、行距都是对的，但侧栏选中、分段选中、开关、主按钮都在用同一块棕，像四个同等重要的“当前选择”。控件列没有共同的右栏，值、按钮、状态都挤在一个 HStack 里。结果不是“有品牌”，而是“每个地方都在提醒品牌”。

**应该像：ImageGallery 的暗房设置。**
页面是中性纸面，暖棕只出现在两个地方：我在哪（侧栏），以及我现在要确认什么（唯一主操作）。所有参数值排在一条稳定的右栏，状态色只做小面积提示，正文仍然是墨色。安静、精确，不靠卡片、渐变或插图撑场面。

## 3. skill 检索与取舍

### 实际执行的查询
- `settings preferences hierarchy`
- `settings form row alignment`
- `grouped form native`
- `sidebar settings navigation`
- `toggle switch row label`
- `form control spacing`
- `visible focus ring keyboard`
- `dark mode secondary contrast`
- `status color not only indicator`
- `"controls" --stack swiftui`、`"forms" --stack swiftui`
- `"photo management" --domain product`、`"settings panel desktop app" --domain product`
- `"photo library desktop calm" --design-system`

### 命中的规则
- `ux-guidelines`：color-contrast（正文 4.5:1）、focus-states（可见焦点）、form labels（标签与控件关系）、color only（不能只用颜色）、visual hierarchy（大小/间距/对比共同建立层级）、focus appearance（焦点外观）。
- `pro-rules`：Light/Dark 都要检查文字对比；颜色走 token；间距用 4/8 节奏；状态色在明暗两种模式下都要成立。
- `--stack swiftui "forms"`：唯一直接命中是 **Use Form for settings**（Low，iOS 16+），以及 `@FocusState`。前者是 iOS 基线，macOS 的 grouped Form 会改变当前平面观感；只作为结构参考，不直接照搬。

### 没有采用的结果
- `--design-system "photo library desktop calm"` 返回的是 Hero + Testimonials / Organic Biophilic 的落地页方案，和桌面设置页无关；已明确拒绝，未落盘、未采用。
- `--domain product "settings panel desktop app"`、`"photo management"` 为 0；没有用通用产品模板硬套。
- 设置页没有一条“照抄就能用”的完整 DB 条目；下面每条都是把命中的原则落到当前文件和行号。

## 4. 打磨优化方案

优先级标准：P0 = 可访问性/可用性硬伤；P1 = 明显拉低质感的视觉问题；P2 = 锦上添花。

| 优先级 | 位置（文件:行号） | 现状 | 问题 | 建议做法 | 依据 | 预计改动量 |
|---|---|---|---|---|---|---|
| P0 | `Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:49-55`；`SettingsView+General.swift:38-47`；`SettingsView+Thumbnail.swift:197-203`；`Assets.xcassets/AccentColor.colorset/Contents.json:7-10,24-27` | 主按钮 `.borderedProminent` 自动白字；两个分段控件选中态也是白字。Accent light 为 #B77452（白字 3.73:1），dark 为 #C88764（白字 2.96:1）；字号 13pt。 | 设置页两个最高频的确认控件，在浅色和深色都不达 4.5:1；深色更差。白字不是“略低”，是明显不够。 | 主按钮和分段选中保留原生白字，填色统一压深到 `#8A5A3C`（白字 5.16:1，浅/深一致）；侧栏保持较轻的 `#B77452/#C88764` + 近黑字。已落地，不改原生控件文字色。 | `ui-ux-pro-max` `ux-guidelines` color-contrast（正文 4.5:1）；pro-rules 明暗对比；实测色值 | S，约 2–4 小时；1 个 token + 2 个控件 |
| P0 | `Scenes/Settings/Views/SettingsSidebar.swift:34-38`；`UI/Components/Sidebar/SidebarKeyboardNavigation.swift:13-15`；`UI/Components/Sidebar/SidebarRow.swift:74` | 整列 `.focusable()` + `.focused()` + `.focusEffectDisabled()`；行 `.focusable(false)`。Tab 进入侧栏后 Home/方向键可切分类，但画面没有任何焦点提示。 | 之前为了视觉安静去掉了行焦点环；现在整列可聚焦却没有替代指示，键盘用户不知道焦点在侧栏。 | 已落地：保留整列单一 Tab 停靠；键盘模态下，当前选中行左侧 2pt 竖条（`InkPalette.primary`，浅色近黑/深色近白，与选中 pill 明暗相反），随 Home/方向键移动；鼠标点击后隐藏，窗口失焦时隐藏。深色不能用 link，它与 SidebarAccent 同为 #C88764。 | `ux-guidelines` focus-states（可见焦点）；键盘实测截图 | S，约 2–3 小时 |
| P0 | `Scenes/Settings/Views/SettingsView+Browser.swift:157-189,192-213,216-225` | Safari 启用状态、Chromium “已登记”用 `systemGreen` 作 11pt 文本前景；警告 notice 用 `systemOrange` 作 12pt 文本前景。 | 系统绿/橙在浅色纸面上作为小字前景通常低于 4.5:1；状态虽然有图标和文字，不只靠颜色，但可读性不足。 | 已落地：图标保留语义色，文字改成 `Surface.textPrimary` / `textSecondary`；警告图标用 `Surface.warningOrange`，正文用 primary。状态仍由“图标 + 文字”双通道表达，不只靠颜色。 | `ux-guidelines` color-contrast；color only（图标保留） | S，约 2 小时；只改 Browser 三个状态视图 |
| P1 | `SettingsView+Components+SettingRow.swift:49-55`；`SettingsView+General.swift:43`；`SettingsView+Thumbnail.swift:202`；`UI/Components/Sidebar/SidebarRow.swift:65-72` | 侧栏选中、分段选中、开关 on、主按钮、强调数字都在用同一块暖棕实心。 | 每个层级都在抢同一个重音，用户无法一眼区分“我在哪”“我选了什么”“我要提交什么”。这是质感问题，不是功能错误。 | 只保留侧栏选中为实心棕；分段选中改中性 raised 面 + primary 文字 + 1pt 分隔边；主按钮用更深棕或深墨；开关保留棕但降饱和；强调数字不再新增第二套棕。 | `ux-guidelines` visual hierarchy；pro-rules token-driven / 每屏一个主强调 | M，约 1 天；需要自定义 segmented 样式 |
| P1 | `UI/Components/ChromeSlider.swift:70-80`；`SettingsView+Thumbnail.swift:239-247` | 滑杆轨道已填充段和 12pt 圆点都用 `InkPalette.primary`；查看页两条 220pt 滑杆形成粗黑/白条。 | 看起来像进度条，不像可拖动控制；和棕色开关、棕色分段不是一套语言；圆点与轨道对比过强，抢走标题。 | 轨道用中性分隔线色，已填充段用 accent，thumb 白色 + 1.5pt accent 边；保留现有 2pt 键盘焦点环。也可以先用系统 `Slider` 加 tint 验证，再决定是否保留自绘。 | `ux-guidelines` 控件一致性；pro-rules 非文本 3:1；设计 tokens | M，约 4–6 小时；只动 ChromeSlider |
| P1 | `SettingsView+Library.swift:32-39` 与 `:53-61` | “数据文件夹”的值 `.frame(maxWidth: .infinity, alignment: .leading)`，从标签后一直铺到按钮；“默认导入文件夹”的值 `.frame(maxWidth: 200, alignment: .trailing)`，靠右。同类值落在两条不同列。 | 路径和“未设置”没有共享值列；长路径把按钮推远，视觉上像浮动文本。 | 两种值统一成一条值列：右对齐、`maxWidth: 200`、monospaced 12pt、可选中；或者把路径放到说明文字下方独占一行，trailing 只留按钮。 | `ux-guidelines` form labels / visual hierarchy；实测截图 | S，约 3 小时 |
| P2 | `SettingsView+Components+SettingRow.swift:137-146`；`UI/DesignTokens/Typography.swift:97` 与 `:100` | 分组标题 `Typography.body.weight(.semibold)`（13pt semibold），行标题 `settingsRowTitle`（13pt medium）；只靠字重区分。 | 在 820 宽窗口里，分组标题读起来像加粗的行标题；四个分组把页面切碎。 | 分组标题升到 14pt semibold，或保留 13pt 但加上 8pt/4pt 的上下留白；行标题保持 13pt medium。不要再加装饰线。 | `ux-guidelines` text-styles-system / weight hierarchy；pro-rules 4/8 间距 | S，约 2 小时 |
| P2 | `SettingsView+Components+SettingRow.swift:183-199` | `HStack(alignment: .center)`，trailing 与“标题+说明”整块垂直居中；默认导入文件夹两行说明时，按钮浮在两行中间。 | 同一页控件基线忽高忽低；说明越长越明显。 | trailing 对齐标题首行 baseline/top；行最小高度保持 40pt；或者改成两列 Grid，右列固定 220–240pt。 | `ux-guidelines` form row alignment / visual hierarchy | S–M，约 4 小时 |
| P2 | `SettingsView+Browser.swift:88-104`；`SettingsView+Types.swift:18-22` | 浏览器页内容止于约 330px，下半空白；`SettingsLinks.helpDocs`、`issueTracker` 已定义但全项目无调用。 | 页面像没做完；用户遇到扩展问题没有帮助出口。 | 底部加一条 secondary 链接行：“帮助文档 / 报告问题”，复用现有 token，用 `Link` 打开；不要加卡片或插图填空。 | `ux-guidelines` 帮助发现性；color-contrast；源码未用 token | S，约 2 小时 |
| P2 | `SettingsView+Components+SettingRow.swift:100-119`、`:160-211` | 设置页仍是 `ScrollView + VStack + 手写 SettingsRow`；文件头注释写 “inside a Form”，实际不是。 | 这是右缘、行高、多行说明居中等问题的共同根因；每加一行都要手工对齐。 | 不急着重写。若后续继续加设置项，先抽出固定双列 `SettingsRow`，再评估 `Form { Section }` + `LabeledContent`；不要为了“原生”把当前平面观感改成卡片。 | `ui-ux-pro-max` `--stack swiftui` “Use Form for settings”（Low，iOS 16+）；需在 macOS 实测 | M–L，另开任务 |

## 5. 实施顺序与验收

### P0 实施记录（2026-12-02）

已按本方案落地 P0 三项，P1/P2 未动：

- 对比度：新增 `Surface.controlAccentNSColor` / `controlAccent`（#8A5A3C，白字 5.16:1，浅/深一致）；`SettingsView.swift:50-51` 的 accent/tint 改用它，覆盖主按钮、两个分段、安装 sheet 主按钮。侧栏仍用较轻的 SidebarAccent + 近黑字。
- 侧栏焦点：`SettingsSidebar.swift` 增加键盘/指针模态跟踪；仅在“侧栏聚焦 + 键盘操作 + 窗口 active + 当前选中行”时显示 2pt 竖条（`InkPalette.primary`），鼠标点击或窗口失焦后隐藏。保留整列单一 Tab 停靠，不恢复逐行焦点环。
- 浏览器状态：`SettingsView+Browser.swift` 的 Safari 状态、Chromium 已登记状态、警告 notice 改为“语义色图标 + primary/secondary 文字”，保留 combine 后的可访问标签。

验证与证据：
- `xcodebuild build` EXIT 0；`build-for-testing` EXIT 0。单元测试运行仍被沙箱 PTY 阻断（`Pseudo Terminal Setup Error ... Operation not permitted`，EXIT 65），未取得执行结果。
- 实拍：`docs/evidence/p0-settings-2026-12-02/settings-general-{light,dark}.webp`、`settings-sidebar-keyboard-{light,dark}.webp`、`settings-browser-{light,dark}.webp`；总览 `docs/evidence/p0-settings-2026-12-02/p0-overview.webp`。
- 未实测：窗口失焦时焦点条隐藏（CUA 切换 Finder 后报 `NATIVE_ERROR: Accessibility resolve window ID failed with error -25201`）；安装指引 sheet 内部主按钮未单独截图。
- 代码未提交；工作树保留 P0 改动、本方案与证据目录。

### P1 实施记录（2026-12-02）

已按本方案落地 P1 三项，P2 未动：

- 分段控件：新增 `SettingsSegmentedControl.swift`。选中态改为抬升中性面（浅色白胶囊、深色 white 12%），未选中文字 secondary；整组只占一个 Tab stop，左右方向键循环切换，保留每项 AXButton 与 `.isSelected`。通用页 appearance 与查看页 filmstrip density 已替换。
- 滑杆：`ChromeSlider.swift` 改为“中性灰轨道 + 暖棕已填充 + 白芯/棕描边 thumb”三层；浅色用 #8A5A3C、深色用 #C88764，深色下不再白对白。焦点环仍为 2pt link。
- 图库路径：`SettingsView+Library.swift` 新增 200pt 宽、尾部对齐、middle 截断的 `LibraryPathValue`；数据文件夹只显示主目录名 `Application Support`，导入文件夹显示 `未设置` 或主目录名，hover 显示完整路径。两行按钮宽度不同，路径右缘因此未落在完全相同的 x；已保证各自在 200pt 列内右对齐，长路径不再挤按钮。

验证与证据：
- `xcodebuild -project ImageGallery/ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-p1-dd build CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'` → BUILD SUCCEEDED，EXIT 0。单元测试运行仍被沙箱 PTY 阻断，未取得执行结果。
- 实拍：`docs/evidence/p1-settings-2026-12-02/p1-general-{light,dark}.webp`、`p1-viewing-{light,dark}.webp`、`p1-viewing-bottom-{light,dark}.webp`、`p1-library-{light,dark}.webp`；总览 `docs/evidence/p1-settings-2026-12-02/p1-overview.webp`。
- 行为核对：键盘 Left 在分段内切换且选中面跟随；Tab 后焦点环消失并回到侧栏，确认整组一个停靠点。滑块值保持 8 / 12。
- 代码未提交；工作树保留 P0+P1 改动、本方案与两套证据目录。

### P2 实施记录（2026-12-03）

已按本方案落地 P2 三项：

- 分组标题：`SettingsSection` 的 header 从 `Typography.body.weight(.semibold)`（13pt）改为 `@ScaledMetric` 14pt semibold，行标题保持 13pt；只提一级，不改页面标题。
- 行垂直对齐：`SettingsRow` 的 `HStack` 改为 `.top`（有 description 时）/ `.center`（无 description）；多行说明行的 trailing 控件对齐标题首行，单行行仍居中。
- 浏览器帮助：`SettingsView+Browser.swift` 末尾新增 `SettingsBrowserHelpLinks()`，用 `Link` 渲染 `SettingsLinks.helpDocs` 与 `issueTracker`；`settingsHelpDocsLink` / `settingsIssueTrackerLink` 可被 AX 识别。

验证与证据：
- `xcodebuild -project ImageGallery/ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-p2-dd build CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'` → BUILD SUCCEEDED，exit 0。
- 实拍：`docs/evidence/p2-settings-2026-12-03/p2-general-{light,dark}.webp`、`p2-viewing-{light,dark}.webp`、`p2-viewing-bottom-{light,dark}.webp`、`p2-browser-{light,dark}.webp`。
- 对比：通用/查看的 P2 前同页见 `docs/evidence/p1-settings-2026-12-02/`；浏览器页见 `docs/evidence/p0-settings-2026-12-02/settings-browser-{light,dark}.webp`。
- 未改 `Form` / `Section` 结构；仍保留手写 `VStack` + `SettingsRow`。
- P2 的 Swift/报告改动与证据未提交；当前工作树只剩本轮 P2 改动、报告和证据目录。

### 第一档：P0（先修，客观可验证）
1. 改 Accent 相关的两个文字对比：主按钮 + 分段选中；浅色/深色都截一张对比图。
2. 加侧栏焦点提示：Tab 进侧栏、Home/方向键切换，截一张有焦点的图。
3. 浏览器状态文字改 primary/secondary，保留彩色图标；截启用/未启用/警告三种状态。

验收：
- 主按钮和分段选中文字在浅色/深色都 ≥4.5:1（给出实际色值和比值）。
- 键盘焦点在侧栏可见，且不增加每行 Tab 停靠。
- Browser 状态在浅色/深色都可读，不只靠颜色。

### 第二档：P1（质感）
1. 自定义 segmented 中性选中态，保留侧栏实心棕为唯一“当前位置”。
2. ChromeSlider 改轨道/填充/thumb 三层，保留键盘焦点环。
3. 图库两条路径值统一到同一列，或把路径移到说明下方。

验收：
- 一屏只有一个实心棕色选中块（侧栏）；分段、开关、滑杆不再抢同一重音。
- 滑杆看起来像控制，不像进度条。
- 图库页同类值在同一列，长路径不挤按钮。

### 第三档：P2（锦上添花）
分组标题字级、行垂直对齐、浏览器帮助链接。每档改完停一次，给浅色/深色截图；不一次性堆完。

## 6. 不要做

- 不要加卡片、玻璃拟态、渐变、插图来“提升质感”；这页的问题是层级和对比，不是缺装饰。
- 不要为了统一把所有控件都染成棕色；暖棕越少，越像品牌。
- 不要改 28/24/12 的全局节奏；当前间距是稳的。
- 不要用 tooltip 弥补不可见的焦点或过低的对比。
- 不要把原生 Toggle/Picker 换成自绘控件来“更精致”；只自定义确实需要品牌语言的 segmented 和 slider。

## 7. 已确定的选择与下一步

P0 已确定：
1. **主按钮/分段**：保留原生白字，填色压深到 #8A5A3C；不改成近黑字。侧栏仍是较轻的暖棕 + 近黑字，两套强调分工明确。
2. **侧栏焦点**：当前行左侧 2pt 竖条，不做整列外环；保留整列单一 Tab 停靠，不恢复逐行焦点环。
3. **结构**：本轮保留手写 VStack，只修 SettingsRow；SwiftUI Form/Section 另开任务评估，不在 P0/P1 里夹带重写。

下一步：
- P2 已完成并停档，P0/P1/P2 三档收口。
- 若后续继续加设置项，再评估 `Form`/`Section` 结构或固定双列 `SettingsRow`；另开任务，不夹带进本轮。
- 每档改完停一次，给浅色/深色截图。

## 环境备注

审查中为了验证浅色和键盘焦点，切换过外观并重启过 app。当前机器上有一个旧的 `build/BrowserVerification` 实例占用 `~/Library/Application Support/default.store`，新实例会弹出 `SwiftDataError 错误 1`。这是运行环境冲突，不是本轮代码改动；退出旧实例后重新启动即可。代码工作树没有改动。
