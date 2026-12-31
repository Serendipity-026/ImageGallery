# ImageGallery

专注于本地文件查看、整理与管理的 macOS 原生应用。导入时将支持的文件复制到应用托管的图库，整理图库不会同步重排来源目录。索引由 SwiftData 管理，界面采用 SwiftUI 与 AppKit，延续暖灰画布、暖棕导航和深墨文字的设计语言。

[设计系统与采用记录](docs/design/design-system.md) · [Design System 2.1 开发计划](docs/plans/master-plan.md#ds21) · [正式窗口验收](docs/evidence/phase19/README.md)

[![Tests](https://github.com/fighter-99/ImageGalleryXcode/actions/workflows/test.yml/badge.svg)](https://github.com/fighter-99/ImageGalleryXcode/actions/workflows/test.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

## 下载

到 [Releases](https://github.com/fighter-99/ImageGalleryXcode/releases) 下载最新的 `ImageGallery-x.y.z.dmg`，双击挂载、拖进「应用程序」即可。

要求 **macOS 15.5 或更高**，Apple Silicon 与 Intel 均可用（发行包是 universal binary）。

首次打开被系统拦下、浏览器扩展怎么装、数据存在哪里，见 [安装与运行](docs/install.md)。

## 功能

| 能力 | 说明 |
|---|---|
| 导入 | 拖入图片、音视频、支持的文档或文件夹，文件复制进托管图库；按文件 hash 跳过重复；可选读取 EXIF |
| 整理 | 项目、标签、0–5 星评分、色标、智能项目、批量评分、批量改标签与重命名 |
| 浏览 | 网格与列表两种视图，五档缩略图尺寸（110–240 pt） |
| 选择 | 框选、⌘ 点选、⇧ 连选、键盘焦点导航 |
| 大图 | 双击以指针为中心缩放，平移、适应窗口、1:1 |
| 媒体预览（开发版） | 查看器内预览文档、播放本地音视频。播放失败时可选择用默认应用打开 |
| 图片操作 | 旋转、系统标注（Markup） |
| 清理 | 重复照片分组与合并、图库健康检查、最近删除与保留期 |
| 输出 | 导出、分享、复制到剪贴板、拖到其他 app |
| 浏览器 | Chrome / Edge / Brave 扩展 + 原生消息宿主，网页圈选导入 |
| 系统 | 中英繁三语、浅色/深色/跟随系统、VoiceOver、减少动态效果 |

逐项细节见 [功能说明](docs/features.md)。

## 从源码构建

需要 Xcode 26 或更高（工程文件 `objectVersion = 77`，只有 Xcode 26 及以上的工具链能打开），项目零第三方运行时依赖。

```bash
git clone https://github.com/fighter-99/ImageGalleryXcode.git
cd ImageGalleryXcode

# 构建
xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery \
  -configuration Debug -destination 'platform=macOS' build

# 单元测试
xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination 'platform=macOS' -only-testing:ImageGalleryTests test

# 静态与发布配置门禁
python3 scripts/run-static-analysis.py
ruby scripts/release-gate.rb
```

完整的测试矩阵、隔离存储和结果包说明见 [TESTING.md](TESTING.md)。

## 文档

| 文档 | 内容 |
|---|---|
| [docs/README.md](docs/README.md) | 文档索引与目录结构 |
| [docs/install.md](docs/install.md) | 安装、首次打开、浏览器扩展、数据位置 |
| [docs/features.md](docs/features.md) | 功能说明 |
| [docs/usage.md](docs/usage.md) | 使用示例与快捷键 |
| [docs/configuration.md](docs/configuration.md) | 设置项与配置说明 |
| [docs/faq.md](docs/faq.md) | 常见问题 |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | 排障流程 |
| [ARCHITECTURE.md](ARCHITECTURE.md) | 分层、数据边界与关键决策 |
| [CONTRIBUTING.md](CONTRIBUTING.md) | 贡献指南、代码规范、发布流程 |
| [CHANGELOG.md](CHANGELOG.md) | 更新日志 |
| [SECURITY.md](SECURITY.md) | 安全边界与漏洞报告 |

## 项目结构

```text
ImageGallery/
├─ ImageGallery/              应用源码
│  ├─ App/                    Scene、AppDelegate、Commands
│  ├─ Core/                   缓存、常量、性能、元数据、Undo
│  ├─ Domain/Models/          SwiftData 模型与 schema 版本
│  ├─ Features/               Import、Viewer、Sheet、BrowserExtension
│  ├─ Presentation/           ViewModel
│  ├─ Scenes/                 主窗口、设置
│  ├─ Services/               文件、回收站、监控、恢复
│  └─ UI/                     通用组件、设计 token、文案
├─ ImageGalleryTests/         单元测试
├─ ImageGalleryUITests/       UI 测试
├─ ImageGallerySafariExtension/ Safari 扩展
├─ BrowserExtensions/         Chrome 扩展源码
├─ NativeHost/                原生消息宿主
├─ scripts/                   门禁与工具脚本
└─ docs/                      文档
```

## 许可证

[MIT](LICENSE)，可以自由使用、修改、再分发（含商用）；分发时需保留版权声明与许可全文。软件按「现状」提供，不含任何担保。
