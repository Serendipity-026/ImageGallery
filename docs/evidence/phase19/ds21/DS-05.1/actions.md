# DS-05.1 · 按动作查图标

[审查结论](README.md) · [调用点及修饰链](sites.tsv) · [符号原始尺寸](symbols.tsv) · [辅助功能实测](accessibility.tsv)

同一个符号可以出现在多种动作中。下表按使用者想完成的事归组。名称列里的“实测”来自简体中文窗口，其余为源码标题、名称来源或用途。系统菜单和继承字体不指定固定字号。工具栏统一指 14 pt regular、16 pt 画布、32 pt 外层操作单元，例外另列。位置和字号均以 pt 计。

## 导航、查看与查找

| 动作与名称 | 符号 | 字重、占位和语义判断 |
|---|---|---|
| 切换侧栏、检查器 | `sidebar.leading`、`sidebar.right` | 主入口用 leading。右侧栏图案见快捷键说明，当前详情按钮用信息圆圈，说明图和实际入口需对照 |
| 返回图库、上一张、下一张 | `chevron.backward`、`chevron.left`、`chevron.right`、`arrow.left`、`arrow.right` | 返回图库实测为工具栏按钮。浮动翻页为 13 semibold、36 圆形底，名称来自 previousPhoto / nextPhoto。箭头用于快捷键说明。返回上级与沿序列移动保留区别 |
| 展开、收起、新建 | `chevron.right`、`plus` | 侧栏分组箭头 9 semibold、宽 10，展开旋转 90°。筛选更多选项为 caption2 semibold。分组新增用 9 semibold、20 方形区，标签和项目工具栏的新建按钮以标题辨义 |
| 网格、列表、排序 | `square.grid.2x2`、`list.bullet`、`arrow.up.arrow.down` | 网格与图库排序用 0.90 倍，列表与项目排序用 1.00 倍。标题和值分别提供动作和当前模式。手动调序共用双箭头，保留明确文字 |
| 搜索、筛选、重置筛选 | `magnifyingglass`、`line.3.horizontal.decrease.circle`、`line.3.horizontal.decrease.circle.fill`、`line.3.horizontal.decrease` | 搜索、筛选实测。输入框内放大镜隐藏于辅助功能树。筛选按条件是否生效切换填充及数字，打开面板另用选中特征。无圆圈图案见快捷键说明 |
| 消息、更多、最近搜索 | `bell`、`ellipsis`、`ellipsis.circle`、`clock.arrow.circlepath` | 消息实测，数值来自未读数量或任务状态。查看器更多使用菜单标题。最近搜索更多为 caption 层级，不能把菜单标题与按钮标签混读 |
| 关闭、移除、清除 | `xmark`、`xmark.circle`、`xmark.circle.fill` | 关闭面板、清除单条消息、删除历史项多用 24 方形区。清词为 28，输入框高 32。搜索条件与筛选条件出现不同填充，后续按作用范围收口 |
| 显示信息、详情、提示 | `info.circle`、`info.circle.fill` | 工具栏“显示信息”和“详情”实测，分别对应批量和当前素材。反馈用填充图案，Toast 采用 callout。详情开合的按钮图案目前相同 |
| 放大、缩小 | `plus`、`minus`、`plus.magnifyingglass`、`minus.magnifyingglass` | 工具栏为加减号，菜单和快捷键用放大镜。图库名称应包含“缩略图”，查看器为“放大／缩小”。旧放大镜工具栏组件未见接线 |
| 适应窗口、实际大小、沉浸 | `arrow.down.right.and.arrow.up.left`、`arrow.up.left.and.down.right.magnifyingglass`、`1.magnifyingglass`、`arrow.up.left.and.arrow.down.right` | 前两者同为 zoomPopoverFit。实际大小使用数字 1；沉浸的对角箭头属于不同动作，避免与适应窗口混淆 |
| 播放、暂停、幻灯片 | `play.fill`、`pause.fill`、`play.rectangle` | 播放控制为 17 semibold、44 方形区，状态变化同时更新名称。幻灯片为菜单命令 |
| 静音、取消静音 | `speaker.slash`、`speaker.wave.2` | 继承字体、24 方形区。静音与音量为零共用图案，名称只取决于静音开关 |
| 已关闭的胶片带 | `rectangle.bottomthird.inset.filled` | 当前功能开关关闭，不列为在用入口。胶片带内部另有左右箭头及关闭符号 |

## 素材、编辑与组织

| 动作与名称 | 符号 | 字重、占位和语义判断 |
|---|---|---|
| 全部素材、图库、堆叠与相册 | `square.stack.3d.up`、`photo.stack`、`rectangle.stack`、`photo.on.rectangle.angled` | 侧栏图标列宽 18，全部素材上移 1。设置图库与项目集合是不同层级。空状态使用系统布局，应用图标替代分支为 64 方形 |
| 图片、视频、音频、文档、网页 | `photo`、`film`、`waveform`、`music.note`、`doc.text`、`globe` | 侧栏宽 18，搜索建议宽 22，列表占位使用 caption，音频画布波形 42。音频空状态使用音符。项目封面和重复项的回退分支需复查网页及文档 |
| 新建文件夹、加入项目、项目管理、在 Finder 中显示 | `folder`、`folder.fill`、`folder.badge.plus`、`rectangle.stack.badge.plus`、`folder.badge.gearshape` | 侧栏与菜单使用对象轮廓或填充。加入项目的菜单父项、批量入口和主菜单分别使用带加号叠片、叠片和文件夹。保留项目名及成员状态 |
| 标签、合并、置顶 | `number`、`tag`、`tag.fill`、`arrow.triangle.merge`、`pin`、`pin.fill`、`pin.slash` | 标签胶囊固定宽 12，caption semibold，井号变勾号后仍读出带井号标签名。置顶状态和取消置顶动作分开 |
| 评级、未评、清除 | `star`、`star.fill`、`star.slash`、`circle.fill` | 素材星 11、点 7，网格与列表横向步距 18，详情 24 × 26。筛选使用空心星及实心星，表达最低门槛。当前星的名称对应清除操作 |
| 选择、部分选择、保留项、色标 | `checkmark`、`checkmark.circle`、`checkmark.circle.fill`、`minus.circle`、`circle`、`minus`、`square.fill` | 成员状态用空圈、减号、勾号，菜单允许用原生勾选。色标菜单入口为实心方块，色块为自绘 14，选中勾号 8 bold，面板操作区 24 |
| 导入、导出、分享 | `square.and.arrow.down`、`square.and.arrow.up` | 导入和导出为标准工具栏倍率，查看器分享为 1.04 倍。导出与分享的符号相同，实测名称不同 |
| 外部打开、重新关联、拷贝、重复项 | `arrow.up.forward.app`、`arrow.triangle.2.circlepath`、`doc.on.doc` | 外部打开和重新关联是菜单动作。路径复制用 panelAction、24 方形区，名称带属性。重复项与拷贝共用叠纸，须结合文字辨义 |
| 删除、永久删除、清空、恢复 | `trash`、`trash.fill`、`trash.slash`、`arrow.uturn.backward` | 实测“移到最近删除”。永久删除与清空的菜单文字必须明确，不能仅靠填充程度区分。恢复和撤销复用回转箭头 |
| 重命名、标注、画笔、荧光笔、橡皮 | `pencil`、`pencil.tip.crop.circle`、`pencil.tip`、`highlighter`、`eraser` | 编辑菜单走系统字号。标注工具继承字体，提供工具名和选中特征，当前工具视觉上依赖前景色 |
| 撤销、重做、旋转、重设封面 | `arrow.uturn.backward`、`arrow.uturn.forward`、`rotate.left`、`rotate.right`、`arrow.counterclockwise` | 工具和菜单按方向配对。重设封面与重新加载语义不同，保留动作文字 |
| 拍摄时间、排序字段、备注及重复项比较 | `calendar.badge.clock`、`camera.aperture`、`doc.badge.clock`、`tray.and.arrow.down`、`camera`、`note.text`、`rectangle`、`sparkles` | 调整日期是菜单动作，其余含字段候选、只读比较信息及推荐提示，不给装饰图标追加按钮语义 |
| 未归档、磁盘、文档查找、任务标记 | `tray`、`externaldrive`、`doc.text.magnifyingglass`、`square`、`checkmark.square.fill` | 文档查找空态用 largeTitle。Markdown 勾选框反映原文，不能据形状推断可编辑 |

## 设置、反馈及候选资源

| 动作与名称 | 符号 | 字重、占位和语义判断 |
|---|---|---|
| 设置、查看、外观 | `gearshape`、`rectangle.grid.3x3`、`circle.lefthalf.filled`、`sun.max`、`moon` | 设置侧栏使用分类标题。外观候选与分段文字结合，需在调用点确定是否可见 |
| 检查、修复、重试 | `stethoscope`、`wrench.and.screwdriver`、`arrow.clockwise` | 修复与警告分支不同。查看失败重试使用 body，存储错误重试使用 caption，操作随文案 |
| 警告、失败、等待授权、未知 | `exclamationmark.triangle`、`exclamationmark.triangle.fill`、`exclamationmark.circle.fill`、`exclamationmark.octagon`、`circle.dotted`、`hand.raised`、`hand.raised.circle`、`questionmark.circle` | 查看失败大图 48 light，存储错误 title3，行内错误 caption，浏览器步骤图标列 16。按是否阻断及能否重试分层 |
| 智能文件夹自选图案 | `star.fill`、`heart.fill`、`flame.fill`、`leaf.fill`、`star.circle.fill`、`heart.circle.fill`、`bookmark.fill`、`tag.fill`、`folder.fill`、`photo.stack.fill`、`sun.max.fill`、`moon.fill`、`sparkles` | 13 个可选值，formTitle、40 × 36，使用 displayName 和选中特征。此处 fill 是图案本身 |
| 缩略图密度候选 | `square.grid.3x3`、`square.grid.3x3.fill`、`square.grid.3x2`、`square.grid.3x2.fill`、`square.grid.2x2`、`square.grid.2x2.fill`、`rectangle.grid.1x2`、`rectangle.grid.1x2.fill`、`square`、`square.fill` | ThumbnailDensity 两组属性，声明存在不能证明当前选择器同时绘制两套 |
| 排序备用和仅见常量的候选 | `arrow.up`、`arrow.down`、`arrow.up.arrow.down`、`clock`、`clock.fill`、`textformat`、`arrow.down.circle.fill`、`arrow.up.circle`、`eye`、`heart` | SortOption 两个图标属性未见生产读取。eye、heart 仅见 IconNames 常量。保留清册，不凭频率删除 |
