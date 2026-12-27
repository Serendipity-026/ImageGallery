# AI-01 · 引擎与能力检测

2026-12-24 · macOS 27.3 · 简体中文 · [主计划](../../../plans/master-plan.md#ai) · [设计边界](../../../design/ai-assistance.md)

## 验证范围

[检测服务](../../../../ImageGallery/Services/Intelligence/AIEngineDetection.swift)按引擎独立查询。Apple Vision 在内存测试图上实际执行特征提取与审美评分，两者均成功才报告本机可用。第三方仅按三个应用标识读系统注册信息，不扫描目录、查阅凭据或启动进程。未验证的授权、图片输入和处理位置保持未知。未探测独立安装的命令行程序。

[设置页](../../../../ImageGallery/Scenes/Settings/Views/SettingsView+Intelligence.swift)进入及主动刷新时检测，每项最多等待 8 秒。页面离开时取消等待。同步系统查询可能继续至系统返回，迟到的结果不能更新已取消的页面。结果仅在当前页使用。失败后保留手动选片，不触发外部服务。

## 验收

- 改动前新增的分类数量和入口断言按预期失败。改动后 SettingsCategoryTests 8 项通过，浏览器仍在末位。
- AIEngineDetectionTests 3 项通过。覆盖独立运行、发现应用不能推断授权、Vision 失败、缺失、拒绝和超时。
- AISettingsUITest 和 SettingsWindowIsolationTest 通过。使用隔离图库打开设置、确认本机可用及三个外部状态行、刷新、切换分类，复测主窗口关闭与重开。测试不要求安装第三方应用。
- 未调用外部模型，未对用户照片进行分析。外部应用安装状态不代表模型可用。此轮未测真实图库分析、聚类或自动评分。

Standard 验收 accept-20261224-013437 通过，静态检查、扫描器自测、测试构建通过，单元及集成测试 1,339 通过、1 跳过、0 失败。另跑上述两项 UI 测试，未跑完整 UI 矩阵和 Release。
