# DS-05.3 · 图标语义

2026-12-24，macOS，简中。对照 [DS-05.1 清册](../DS-05.1/README.md)与[实窗复测](../DS-05.2/README.md)。

- 查看器菜单和画布菜单同用带放大镜的「适应窗口」。保留返回图库、翻页和关闭的区别。加入项目统一为带加号的项目叠层，保留文件夹图案用于层级容器。搜索条件和筛选条件统一为空心移除图案。消息关闭与单条移除按各自操作名区分。
- [图标定义](../../../../../ImageGallery/UI/DesignTokens/IconNames.swift)按素材类型解析回退图标，音频波形、文档文本和网页地球图案覆盖项目封面与重复组。NativePhotoCellAccessibilityTests 校验五种后缀。图标一致性不改变文件打开方式。
- 运行 `bash scripts/scans/symbol-inventory.sh --check`，SwiftSyntax 扫描 513 个文件、[310 个调用位置](sites.tsv)、[432 个来源](sources.tsv)、[140 个名称](symbols.tsv)。变更后先导出到临时目录逐条比较，再更新基准。历史基线保留。未遍历所有动态菜单组合。

DS-07.2 更新源码行号索引，当前扫描 515 个文件。排除行号后，调用、来源及名称清册均与原基线相同。
