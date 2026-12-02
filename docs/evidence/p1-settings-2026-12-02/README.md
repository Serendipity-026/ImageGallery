# P1 设置页修复实拍（2026-12-02）

窗口逻辑尺寸 820×600，截图像素 1484×1086，深色/浅色均为应用内切换。测试构建来自 `/tmp/ig-p1-dd`。

| 文件 | 内容 |
| --- | --- |
| `p1-general-light.webp` / `p1-general-dark.webp` | 通用页，外观分段控件的抬升中性选中面 |
| `p1-viewing-light.webp` / `p1-viewing-dark.webp` | 查看页顶部，图片间距/照片圆角滑杆的三层结构 |
| `p1-viewing-bottom-light.webp` / `p1-viewing-bottom-dark.webp` | 查看页底部，胶片带密度分段控件 |
| `p1-library-light.webp` / `p1-library-dark.webp` | 图库页，路径值收进 200pt 尾对齐列 |
| `p1-overview.webp` | 以上四组浅/深对比总览 |

已知取舍：
- 图库两行路径的按钮组宽度不同（数据行一个宽按钮，导入行“选择/清除”），路径右缘未落在完全相同的 x；两行各自在 200pt 列内右对齐。
- 分段控件整组一个 Tab stop，方向键循环；Tab 离开后焦点环回到侧栏竖条。
