# AI-02 · 本地视觉分析

2026-12-24 · macOS 27.3 · [主计划](../../../plans/master-plan.md#ai) · [设计](../../../design/ai-assistance.md)

## 实现与边界

[单张详情](../../../../ImageGallery/Features/PhotoViewer/Views/Inspector/LocalVisionSection.swift)仅在用户点击后请求分析，排除回收站和非图片类型。传递不可变标识、文件 URL 与已有哈希，不将 SwiftData 对象交给后台任务。不调用外部引擎，不写入图库。显示的是分析时的快照，外部改写文件后需要再次请求。

[本机服务](../../../../ImageGallery/Services/Intelligence/LocalVisionCache.swift)按 ImageIO 图像索引 0 和文件方向解码，长边上限 512 px，不放大小图。Vision 输出特征和原始审美分，特征留作组内比较。灰度使用 gamma 2.2，透明部分以中灰衬底。边缘对比为水平与垂直相邻灰度差绝对值的均值除以 255。近黑和近白分别统计灰度 ≤5、≥250 的比例。纹理、噪声和画面风格均会影响这些值，不能据此自动判定失焦或曝光错误。

单个详情会话内存最多存 32 条，命中后移动至队尾。缓存没有预览图和原始像素。尺寸及算法在会话内固定。输入标识、路径、已有哈希、文件编号、修改时间或大小变化会导致未命中。写入前再核对文件版本。未重新计算整文件哈希，无法识别刻意保持全部属性不变的原地改写。清除操作递增代次，阻止在途旧结果重新入缓存。关闭面板释放会话。

分析采用 utility 优先级。切换图片、离开页面或点击取消会停止等待旧结果。同步 ImageIO 解码期间无法抢占，返回后检查取消。图片过小会提示谨慎比较。此轮未包含批量调度、真实相机 RAW 覆盖、分组阈值标定或自动评分。

## 定向验证

- [LocalVisionTests](../../../../ImageGalleryTests/Services/Imaging/LocalVisionTests.swift)和 AIEngineDetectionTests 共 6 项通过。用方向为 6 的 800 × 400 JPEG 验证输出 256 × 512，复用同一特征 UUID，清除和损坏文件替换后不命中。校验纯色、棋盘像素与已取消的任务。
- [LocalVisionUITest](../../../../ImageGalleryUITests/Inspector/LocalVisionUITest.swift)在隔离图库打开查看器，确认点击前无分数、分析后出现读数、清除后恢复入口。PhotoColorLabelUITest 的查看器评分与色标往返测试通过。未运行完整 UI 矩阵或 Release。
- 编译期间修复测试模块缺少 Vision 导入的问题。定向构建仍报告既有 ViewerToolbar.swift 第 102 行 Sendable 转换警告。
- Standard 验收 accept-20261224-014603 通过。静态分析、扫描器自测、测试构建通过，单元与集成测试 1,342 通过、1 跳过、0 失败。
