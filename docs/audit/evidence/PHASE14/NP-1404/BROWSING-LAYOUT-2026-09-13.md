# NP-1404 浏览与整理页面布局统一验收

日期：2026-09-13

## 交付内容

- 相簿与标签总览共用页面边距、区块节奏、搜索控件、卡片栅格宽度和间距。
- 窗口标题作为唯一主标题；页面区域仅承载说明、搜索和创建/管理动作，避免重复大标题。
- 相簿支持跨文件夹搜索；相簿和标签搜索无结果时均采用原生 macOS 空状态。
- 页面头部可在空间不足时从横排切换为上下排；相簿与标签总览入口拥有稳定的辅助功能标识并可从侧栏滚动到达。

## 验证

- `CollectionOverviewLayoutUITest/test_albumAndTagOverviewsShareSearchAndEmptyStateContracts`：通过。验证相簿/标签总览入口、共享搜索与创建入口、搜索空状态、标题去重，以及窄窗口下的侧栏可达性。
- Debug 构建：通过。
- `python3 scripts/run-static-analysis.py`：通过。
