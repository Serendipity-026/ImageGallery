# ImageGallery

ImageGallery 是一款 macOS 原生个人照片管理应用。它将导入照片复制到应用托管存储，使用 SwiftData 管理索引，并提供接近 Photos 的侧边栏、网格、Viewer 和工具栏交互。

## 下载与安装

- **下载**：[Releases](https://github.com/fighter-99/ImageGalleryXcode/releases) 里最新的 `ImageGallery-x.y.z.dmg`
- **要求**：macOS 15.5 或更高，Apple Silicon 与 Intel 均可
- **安装**：双击 DMG → 把 ImageGallery 拖进「应用程序」→ 双击启动

首次打开被 macOS 拦下怎么办、浏览器扩展怎么加载、图库数据存在哪里、怎么干净卸载，都在 [`docs/install.md`](docs/install.md)。

## 当前功能

### 图库与整理

- 导入照片或文件夹，原片复制到应用托管存储。
- 相簿、标签、0–5 星评分和基于筛选条件的智能文件夹。
- 网格、列表、时间线三种浏览方式。
- 框选、Command 切换选择、Shift 连续选择和键盘焦点导航。
- 搜索、筛选、排序、批量重命名、分享、导出、复制、标注和旋转。
- 回收站、恢复、清空与可配置保留期。

### Viewer

- 上一张/下一张的按钮、键盘和水平滑动导航。
- 双击以指针为中心缩放，放大后平移、Fit 和 1:1。
- 分享、收藏、旋转、照片信息 inspector 和 Markup。
- 返回图库时保持当前照片定位。

### macOS 集成

- 单主窗口恢复；关闭最后窗口不退出 App。
- Library、Viewer 和 Recycle Bin 使用不同的上下文工具栏。
- 工具栏、菜单和键盘通过 focused actions 共享业务入口。
- 外观可选跟随系统、浅色或深色。
- 英文、简体中文和繁体中文。
- VoiceOver 标签、选择/焦点状态、Reduce Motion 和 Increase Contrast。
- App Sandbox、Hardened Runtime、Privacy Manifest 和公证工作流。

## 缩略图档位

网格只使用 `ThumbnailSizingPolicy` 的五个档位：

| 档位 | 尺寸 |
|---|---:|
| Minimum | 50 pt |
| Compact | 70 pt |
| Small | 110 pt |
| Medium（默认） | 200 pt |
| Large | 240 pt |

`Command +` / `Command -` 在这五个 nominal tier 之间切换。档位用于推导目标列数，实际 cell 宽度由当前可用空间计算；侧边栏显示/隐藏时保留用户目标列数。

## 环境

- macOS 15.5+
- Xcode 16.4+
- Swift / SwiftUI / SwiftData / AppKit
- 零第三方运行时依赖

## 快速构建与测试

以下是常用快速入口。包含 scanner 自测、Release build、result bundle 和差异检查的完整发布矩阵见 [`TESTING.md`](TESTING.md)。

```bash
# Debug build
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  build

# Unit tests
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests \
  test

# UI tests
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests \
  test

# Static and release configuration gates
python3 scripts/run-static-analysis.py
ruby scripts/release-gate.rb
```

UI 测试使用隔离的 SwiftData store、PhotoStorage 根目录和 UserDefaults suite，不读写默认图库。详见 [`TESTING.md`](TESTING.md)。

## 常用快捷键

| 快捷键 | 操作 |
|---|---|
| Command-O | 导入照片 |
| Shift-Command-O | 导入文件夹 |
| Shift-Command-N | 新建相簿 |
| Command-F | 聚焦搜索 |
| Command-D | 取消全选 |
| Command-C | 复制所选照片 |
| Command-E | 导出 |
| Shift-Command-E | 分享 |
| Shift-Command-R | 批量重命名 |
| Command-Delete | 图库中清除评分；删除请使用 Image 菜单/工具栏 |
| Command-Z / Shift-Command-Z | 撤销 / 重做 |
| Command-+ / Command-- | 放大 / 缩小缩略图或 Viewer |
| Command-[ / Command-] | Viewer 上一张 / 下一张 |
| Command-I | Viewer 信息 inspector |
| Control-Command-S | 显示 / 隐藏侧边栏 |
| Option-1 / Option-2 / Option-3 | 网格 / 列表 / 时间线 |
| Command-, | 设置 |

评分快捷键由 Image > Rating 菜单展示，以当前菜单为准。

## 目录导航

```text
ImageGallery/
├─ App/                       Scene、AppDelegate、Commands、运行环境
├─ Core/                      缓存、常量、性能、元数据、Undo、通用策略
├─ Domain/Models/             SwiftData 模型
├─ Features/                  Import、Viewer、Filter、Sheet
├─ Presentation/ViewModels/   Content、Grid、Import、Settings
├─ Scenes/MainWindow/         主窗口 Root 和 Photos-style UI
├─ Scenes/Settings/           设置界面
├─ Services/                  文件、回收站、AppleScript、监控与恢复
└─ UI/                        通用组件、design tokens、Copy/Term
```

更详细的当前边界见 [`ARCHITECTURE.md`](ARCHITECTURE.md)。

## 文档入口

- [`docs/install.md`](docs/install.md)：面向下载用户的安装、首次打开、扩展与数据位置。
- [`ARCHITECTURE.md`](ARCHITECTURE.md)：当前生产架构。
- [`docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md`](docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md)：项目设计总册；产品定位、体验原则、信息架构、数据边界与能力地图。
- [`TESTING.md`](TESTING.md)：测试分层、隔离和常用命令。
- [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md)：当前排障流程。
- [`docs/ROADMAP.md`](docs/ROADMAP.md)：路线入口，任务状态跳转到主计划。
- [`SECURITY.md`](SECURITY.md)：安全边界与报告方式。
- [`CHANGELOG.md`](CHANGELOG.md)：版本历史。

## License

[MIT](LICENSE)
