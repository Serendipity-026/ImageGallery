# DS-08.3 · 密度取舍

2026-12-24 · 保留现有默认布局，不新增全局密度开关。图库继续使用用户设置的缩略图尺寸、间距、圆角和显示选项。侧栏与详情的行距各自独立，窗口变窄时也不自动切换实验档位。

## 分场景决定

依据[工作流基线](../DS-08.1/README.md)和[六组实窗实验](../DS-08.2/README.md)，按完整可见内容和完成操作所需步骤取舍。[同尺度查看三档](../DS-08.2/index.html)。

| 场景 | 保留方案 | 理由与代价 |
|---|---|---|
| 浏览素材 | 默认缩略图尺寸 175 pt，图间距 4 pt，已有自定义值优先 | 缩小间距后两窗仍分别显示 6 列和 2 列，完整素材仍为 18 张和 2 张。没有多出一行或一列。希望看到更多素材时沿用工具栏缩放。 |
| 整理与筛选 | 侧栏行距 4 pt，保留常驻评分和色标 | 窄窗紧凑档和标准档都完整显示 10 行，宽松档只显示 9 行，需滚动才能找到「重复项」。紧凑档虽能读到「最近删除」，按钮底部仍被裁切。图库改评分用 1 步、改色标用 2 步。 |
| 查看与编辑详情 | 组内行距 8 pt，保持现有控件尺寸与色标换行 | 标准档窄窗能读完日期来源，底部还剩 8 pt。紧凑档多出尺寸与比例，但查看文件夹仍要滚动一次，评分、标色和备注入口也都已可见。宽松档日期来源超出 24 pt。宽窗三档均完整显示 13 项。 |

**保留的限制**　窄窗标准档查看尺寸和比例需要滚动。图库相邻星级的辅助功能边框最多重叠 2 pt，三档均存在。第三与第四星分界两侧各 2 pt 的实点测试通过，无法推断整段边界的误点率。以上判断限定于简体中文、深色、60 张同图 PNG 和两种实测窗口，不推断长文件名或额外元数据的首屏容量。

## 偏好回归

[实窗测试](../../../../../ImageGalleryUITests/Regression/WorkflowBaselineUITest.swift)在独立图库用工具栏从 175 pt 增加一步，再通过设置修改图间距和圆角。沿用同一个隔离偏好域，按下表顺序重启四次。每次先量图库首行前两个单元格的水平间距，再打开设置读取滑杆值。设置窗口中的预设选择器没有参与修改。

| 启动条件 | 工具栏尺寸 | 设置间距 | 设置圆角 | 图库实测间距 |
|---|---:|---:|---:|---:|
| 紧凑 | 176 | 9 | 8 | 1.83 |
| 宽松 | 176 | 9 | 8 | 7.83 |
| 标准 | 176 | 9 | 8 | 9.17 |
| 无密度参数 | 176 | 9 | 8 | 9.17 |

单位为 pt。图库测量按单元格边框计算，允许 0.5 pt 的布局取整误差。紧凑和宽松仅覆盖显示间距。标准档读取用户设置，因此这里的目标为 9 pt。[原始结果](measurements.txt)来自 Debug 隔离测试，未读写个人图库或真实偏好。

[设置单元测试](../../../../../ImageGalleryTests/Presentation/Settings/UserSettingsTests.swift)还验证重新加载后文件名显示、类型徽标开关和图片徽标子选项均保留。预设按钮、连续步进和上下限另由现有界面用例验证。共通过 85 项单元测试、3 项界面测试。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/DensityPreferenceUITest \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_thumbnailSliderStepsOutOfPresetAndStopsAtEndpoints \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_thumbnailZoomButtonsMoveBetweenPresets \
  -only-testing:ImageGalleryTests/UserSettingsTests \
  -only-testing:ImageGalleryTests/SettingsMigrationPolicyTests \
  -only-testing:ImageGalleryTests/ThumbnailDensityTests \
  -only-testing:ImageGalleryTests/ThumbnailSizingPolicyTests \
  -only-testing:ImageGalleryTests/NativePhotoGridColumnPolicyTests
```
