# 03 · 图库与筛选

2026-12-13 · NP-1906 第 1 批 · [打开对照与试用](index.html) · [素材来源](../01/README.md) · [返回证据索引](../README.md)

| 窗口 | 应用初始 | 应用组合条件 | 同条件样稿 |
|---|---|---|---|
| 1440 × 900 浅色 | [初始](03-light-default.png) | [组合](03-light-active.png) | [样稿](03-light-target.png) |
| 1440 × 900 深色 | [初始](03-dark-default.png) | [组合](03-dark-active.png) | [样稿](03-dark-target.png) |
| 690 × 500 浅色 | [初始](03-narrow-light-default.png) | [组合](03-narrow-light-active.png) | [样稿](03-narrow-light-target.png) |
| 690 × 500 深色 | [初始](03-narrow-dark-default.png) | [组合](03-narrow-dark-active.png) | [样稿](03-narrow-dark-target.png) |

## 评审取舍

- 真实窗口在 690 点保留左侧导航，图库只剩一列。样稿沿用 02 的临时收起策略，在默认档位显示两列。关闭后恢复先前导航偏好。代价是筛选时无法直接切换范围，需要在组件接入前验证跨范围工作流。
- 真实应用将条件收进可展开摘要。样稿把“图片或视频，且未评分”放在匹配数下方，分开显示 3 个所选选项和 6 项匹配结果。同类取并集，跨类取交集。标题和摘要常驻，正文独立滚动。中文五项同排，英文长名称分两行。
- 真实应用清除后隐藏保存入口。样稿保留位置并禁用，避免正文高度变化，但会占用短窗空间，最低评分需要滚动。点击一星可看到空结果，清除后恢复选中项。Esc 收起面板并将焦点交还工具栏，保留筛选。
- 应用在筛选时的选择状态以截图为准。样稿保留 01 的选中项用于排版对照。六张图均小于 1 MB、无色标、未评分，命中数只能验证 0 和 6。智能项目仅在当前页面内保存条件，可点击重新应用。未模拟文档格式、相册、日期或真实持久化，未修改应用筛选行为。

## 验证与复跑

隔离工程 ig1903 的 10 项 UI 测试通过。四组摄影窗口覆盖组合、清除、Esc 与窗口尺寸，记录到 288 和 268 点面板宽度。其余用例覆盖面板重开、简中、英文、繁中、短窗滚动和打开智能项目表单。浏览器四组检查覆盖类型换行、空结果、清除、色标、大小、评分互斥、保存回用和焦点返回。深色用例仅将类型名称替换为英文测试换行。

从仓库根目录运行。样稿渲染使用本机 Chrome。

```bash
work=$(mktemp -d)
study=docs/evidence/phase19/03
python3 "$study/capture.py" "$work/app"
(cd "$work/app" && xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO -derivedDataPath "$work/dd" \
  -resultBundlePath "$work/run.xcresult" -only-testing:ImageGalleryUITests/DesignWideLightTest \
  -only-testing:ImageGalleryUITests/DesignWideDarkTest -only-testing:ImageGalleryUITests/DesignNarrowLightTest \
  -only-testing:ImageGalleryUITests/DesignNarrowDarkTest \
  -only-testing:ImageGalleryUITests/FilterPanelUITest -only-testing:ImageGalleryUITests/LocalizedFilterPanelUITest \
  -only-testing:ImageGalleryUITests/ShortWindowFilterUITest) &&
xcrun xcresulttool export attachments --path "$work/run.xcresult" --output-path "$work/windows" &&
python3 "$study/export.py" "$work/windows"
python3 "$study/render.py"
python3 "$study/check.py"
```
