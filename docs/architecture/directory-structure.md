# 工程目录地图

唯一开发根包含 ImageGallery.xcodeproj、ImageGallery.xctestplan 和 .git。外层工作区仅承载项目、本机工作记忆与私有恢复资料。提交或打包只从 Git 根选择文件。

|位置|职责与放置规则|
|---|---|
|ImageGallery/App|启动、应用生命周期、运行环境。测试启动辅助在 Testing|
|Scenes/MainWindow|Root 组合主窗口。Workspace 组织 Shell、Sidebar、Toolbar、Grid。Grid/Cell 负责素材单元；Shell/PhotosMainContent 的主 View 片段按 Content（网格/列表/空状态）、Search、Session 分组。PhotosStyle 为历史名|
|Features|Filter 持有筛选页与字段。PhotoViewer/Playback 负责播放会话及控件，Views 下按 Inspector、Documents、Navigation、Zoomable、Detail 分类|
|Presentation/ViewModels|Grid 下分 Collaboration、Data、Editing、Navigation、Organization、Removal，Content 下分 Collaboration、FileAvailability、Navigation、Organization。Grid/Collaboration 持有网格协作对象（导出会话、滚动锚点、搜索呈现、缩略图刷新、语音播报、网格布局状态）；Grid/Data 承载照片派生、选择派生与库存统计，Editing 承载元数据/文件编辑，Organization 承载相簿操作，Removal 承载删除流程。新增逻辑优先沿用既有状态所有者|
|UI|Components 按 Dialogs、Feedback、EmptyState、Selection、Navigation、Sidebar 分组。DesignTokens 下的 Colors 和 Metrics 管理色板与尺寸。Models 只剩偏好/色标模型的 SwiftUI/AppKit 映射与显示标签；错误、Toast、色标名称等模型在 Domain，UI 只保留视图与样式映射|
|Services|Library 下区分 Backup 与 Restore，文件身份与恢复日志归 FileOperations，编辑归 Editing。保持事务和原片保护边界|
|Core、Domain、Data|技术工具、业务模型、持久化定义各自独立。Domain/Localization 收纳 Copy（按产品域分为 13 个嵌套命名空间，如 Copy.Panel/Copy.Settings/Copy.Feedback，见 Copy.swift）、Term、Language 和错误操作标签，Domain/Preferences 收纳 AppearanceMode、FontScale、AccentColor、ExportFormat、TrashRetentionDays、ViewMode 等纯偏好枚举，Domain/Feedback 收纳 AppError/GalleryError/ErrorRecovery、ToastType/ToastInfo/ToastSink、ExportProgress 与操作反馈策略，Domain/Selection 收纳 PhotoColorLabelPresentation 的名称与顺序，Domain/Models/IconNames 提供共享图标名；新增域模型不 import SwiftUI。通用文件尺寸与日期格式化归 Core/Formatting，AppVersion 归 Core/Utilities。迁移策略见[架构](../../ARCHITECTURE.md)|
|ImageGalleryTests、ImageGalleryUITests|单元测试按领域，UI 测试按场景。基类及隔离工具在 Support，媒体放 Resources/test-fixtures，按 Bundle 查找|
|ImageGallerySafariExtension、BrowserExtensions、NativeHost、Shared|保留 Xcode 目标与打包约定。Safari 共享资源是 Chrome 镜像来源|
|[工具](../../scripts/README.md)、[文档](../README.md)|保留 CI 固定入口。长期设计、审核记录、证据、历史资料分区维护|

表中未带顶层前缀的生产路径均相对 ImageGallery/。文件名采用主要类型名，同类型扩展使用 Type+Responsibility.swift。一个文件夹只承担一种可解释的职责。按业务复用范围选择功能模块或公共组件。避免只为满足数量添加空目录。

## 修改检查

1. 在文件系统同步组内按职责移动，跨组时单独核对所在目标、Build Settings、Bundle 和测试计划。不得顺带更改 schema、偏好键与签名配置。
2. 搜索旧路径，检查脚本、CI、Xcode、测试断言和现行文档。保留历史叙述中的原名。移动和行为改动分开验证，比较文件内容与可执行位。
3. 运行 `python3 scripts/check-project-layout.py`。旧目录回流、UI 测试散落根目录或缺失工作区及夹具目录会失败。直接子文件超过 15 或单文件超过 400 行只提示复查。
4. 运行 `scripts/run-acceptance.sh --static-only` 与受影响目标测试。跨目录批量变更按[测试指南](../../TESTING.md)执行全量验证，确认所有新增文件与旧路径成对进入后续版本。
