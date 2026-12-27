# DS-09.2 · 空状态与引导

2026-12-24 · 图库沿用原生空状态布局。标题说明当前结果，副文案说明可做的调整。只有图库本身没有素材且没有搜索、筛选或其他范围限制时，才引导导入。

| 场景与实窗 | 主操作 | 点击后的状态 |
|---|---|---|
| [图库中还没有素材](empty-zh-Hans.png) | 导入媒体 | 无默认导入目录时打开文件选择器，取消后入口仍可点击 |
| [没有搜索结果](guidance-search.png) | 清除搜索 | 仅移除搜索词，保留侧栏范围 |
| [没有符合筛选条件的素材](guidance-filter.png) | 清除筛选 | 仅移除筛选，保留侧栏范围 |
| [搜索和筛选叠加](guidance-combined.png) | 清除搜索或清除筛选 | 清除一项保留另一项，根据剩余条件重新判断结果 |

## 恢复路径

用一张未评分图片，在 690 × 500 pt 窗口的「图片」范围内操作。先选最低一星，再搜索不存在的名称。清除筛选后仍显示搜索无结果，清除搜索后原素材重新出现。反向操作时先搜索再设评分，[清除搜索](guidance-combined-reverse.png)后仍有[评分限制](guidance-filter-retained.png)。清除筛选后核对[原素材与侧栏选中项](guidance-restored.png)，素材可点击。

项目和标签总览在搜索无结果时也提供「清除搜索」。无搜索词且集合为空时保留新建入口。创建测试项目和标签后，分别提交无匹配搜索，再清除搜索，核对各自的卡片重新出现。

## 复测范围

16 项单元测试、5 项界面测试分轮通过。首轮按标识直接查找单元格时，XCTest 返回空矩形。窄窗用例改为同时匹配原标识和非空标签，测得单元格高 470 pt，滚动视口高 448 pt。点击两者交集中心后核对选中状态，定向复测通过。

- [简中](empty-zh-Hans.png)、[繁中](empty-zh-Hant.png)和[英文](empty-en.png)实窗检查空图库导入说明和入口。11 个核心文案键逐一核对三语目录与编译资源。
- 搜索、筛选、总览及文件选择器点击以简中测试。文件选择器只验证打开与取消，未选择个人文件。其他路径使用隔离图库中的测试数据。
- [测试记录](checks.txt) · [图库用例](../../../../../ImageGalleryUITests/Library/EmptyGuidanceUITest.swift) · [状态解析](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/LibraryEmptyStatePresentation.swift)

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/LibraryEmptyStatePresentationTests \
  -only-testing:ImageGalleryTests/EmptyStateTests \
  -only-testing:ImageGalleryUITests/EmptyImportGuidanceUITest \
  -only-testing:ImageGalleryUITests/EmptyResultsGuidanceUITest \
  -only-testing:ImageGalleryUITests/Phase6LocalizationSmokeTest \
  -only-testing:ImageGalleryUITests/FolderTest/test_projectOverviewUsesSidebarSearchAndSharedToolbar \
  -only-testing:ImageGalleryUITests/TagTest/test_tagOverviewToolbarSearchAndNavigation
```
