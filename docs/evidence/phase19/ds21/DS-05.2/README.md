# DS-05.2 · 工具状态

2026-12-24，macOS，简中，隔离图库，3 张测试图。运行 SymbolInventoryUITest、DarkSymbolInventoryUITest 与 AudioPlaybackUITest/test_volumeSliderRemainsAdjustable。

- [浅色图库](design-symbols-library-light.png)和[深色图库](design-symbols-library-dark.png)均未复现旧版两按钮同名。按加、减恢复原档，再到两端，核对[44 条窗口快照](accessibility.tsv)。按钮名称分别为放大缩略图和缩小缩略图，禁用方向正确。32 pt 热区与 26 pt 纵向中心不变。保留原名称和精确断言。
- [浅色详情](design-symbols-details-light.png)与[深色详情](design-symbols-details-dark.png)中，选中短线与悬停底色分开。工具栏、标注共用 activeToolMark。筛选条件仍用填充，面板开合用短线。排序按两处相同倍率绘制。见[工具栏](../../../../../ImageGallery/UI/Components/Navigation/ToolbarIconStyle.swift)。
- [音量](design-slider-volume.png)用无声波扬声器表示零音量，斜杠仅表示静音。实测零音量静音再恢复，音量仍为 0，有声状态可切换静音。未单独录制标注工具和系统灰阶。
