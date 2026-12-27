# DS-06 · 边框与层次

2026-12-24，macOS，简中，隔离图库。LightMaterialFallbackUITest、DarkContrastFallbackUITest、FilterPanelUITest、ShortWindowFilterUITest、FormDialogUITest 的批量改名用例及网格定向测试通过。

1. [筛选面板](design-filter-default.png)保留固定头部边界，素材类型与标签间移除孤立分隔线。消息只在相邻记录间绘制分隔线，[末尾不再画线](design-dark-contrast-messages.png)。
2. [缩略图几何](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/NativePhotoGridLayout.swift)按最短边约束内圈，通常内收 3 pt，极薄图片保留至少 1 pt。选中变化时重排已有键盘环。横竖两个方向覆盖 1、2、4、6、7、32、240 pt。输入框 6 pt、按钮 8 pt、浮层 12 pt，避免强制同半径。
3. [浅色搜索](design-light-material-search.png)覆盖彩色底图，[深色增强对比查看器](design-dark-contrast-viewer.png)与[确认弹窗](design-dark-contrast-dialog.png)检查背景避让。增强对比保留实线，普通材质保留投影。此处弹窗截图早于文案修订。
4. [输入错误](design-rename-invalid.png)保留文字说明与错误边线，焦点增加线宽，内描边不推动表单。参见 [FieldSurface](../../../../../ImageGallery/UI/Components/FormField.swift)。增强对比由测试参数驱动，未改变系统全局显示选项。

[SidebarStyleTests](../../../../../ImageGalleryTests/UI/SidebarStyleTests.swift) 的 textRolesRemainReadableOnChromeAndCanvas 对浅色、深色及两种对比度下的界面与画布底色计算对比度。输入焦点使用 link，错误使用 replacement 对应的 errorInk，两者在这两类底色上均要求至少 4.5∶1。该数值来自配色计算，实际材质合成后的细线仍以实窗为准。
