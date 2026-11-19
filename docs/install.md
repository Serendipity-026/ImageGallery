# 安装与首次使用

面向从 GitHub 下载 ImageGallery 的用户。开发者请直接看 [`README.md`](../README.md) 的构建章节。

## 系统要求

| 项目 | 要求 |
|---|---|
| macOS | **15.5 或更高** |
| 处理器 | Apple Silicon 与 Intel 均可（发行包是 universal binary） |
| 磁盘 | 应用本体约 21 MB，另需图库空间 |

低于 macOS 15.5 无法启动，这是 SwiftData 新 API 的下限，不是打包问题。

## 下载哪个文件

在 [Releases](https://github.com/fighter-99/ImageGalleryXcode/releases) 页最新的一个版本下：

| 文件 | 什么时候用 |
|---|---|
| `ImageGallery-x.y.z.dmg` | **推荐**。双击挂载，把图标拖进「应用程序」 |
| `ImageGallery-x.y.z.zip` | 偏好 zip，或要写脚本时 |
| `ImageGallery-Chrome-Extension.zip` | 需要浏览器导入图片时才装，见下文 |

## 安装

1. 双击 `.dmg`，在打开的窗口里把 **ImageGallery** 拖到旁边的 **Applications** 快捷方式上
2. 在「应用程序」里找到它，双击

### 首次打开被拦下

如果应用**已使用 Developer ID 签名并通过 Apple 公证**，双击即可打开，本节可以跳过。

如果没有签名（发行说明的「签名」小节会说明），macOS 会拦住第一次启动。任选一种：

**方式一，右键打开**：在「应用程序」里**右键**点 ImageGallery → **打开** → 对话框里再点一次**打开**。每台机器只需做一次。

**方式二，命令行**（提示「已损坏，无法打开」时用这个）：

```bash
xattr -dr com.apple.quarantine /Applications/ImageGallery.app
```

然后正常双击。这条命令只清除当前用户的下载隔离标记，不改动系统安全设置，也不需要 `sudo`。

> 出现「已损坏」不是文件坏了。没有付费 Apple 开发者账号就无法取得 Developer ID 证书，未经公证的包在下载后都会带上隔离标记。校验完整性可以用发行页给出的 sha256。

## 浏览器扩展（可选）

扩展用于在网页上圈选图片并导入 ImageGallery。不装的话，应用本身完全可用。

### 1. 加载扩展

1. 打开 `chrome://extensions`（Edge 是 `edge://extensions`）
2. 右上角开启 **开发者模式**
3. 点 **加载已解压的扩展程序**
4. 选择 `/Applications/ImageGallery.app/Contents/Resources/Chrome`

扩展目录就在应用包内，所以应用装在哪儿，路径就是那儿的 `Contents/Resources/Chrome`。

按 `⌘ ⇧ G` 可以直接粘贴路径跳转。注意这个面板**无法选中当前正在显示的文件夹本身**，要停在上一级再选 `Chrome`；如果所有条目都发灰，就是这个原因。

加载后扩展卡片显示的 ID 应当是 `hfmapfigicjgmgaahobaiipdmlcdipfl`。manifest 里固定了 `key`，所以这个 ID 与下载路径、应用位置无关，重装也不会变。

### 2. 注册原生宿主

扩展本身不能往磁盘写文件，实际保存由应用完成，中间靠一个原生消息宿主衔接。

1. 打开 ImageGallery → **设置** → **浏览器**
2. 找到已装扩展对应的浏览器，点 **注册**
3. 弹出目录选择面板时，选择 `~/Library/Application Support/Google`（Chrome 的父目录）

应用是沙盒应用，只能在这个面板里被授予一次写权限；授权以安全书签形式保存，之后不再询问。选错目录会被拒绝并提示正确路径 —— 因为它会检查整个路径，而不是只看文件夹名。

注册好后，设置页会显示宿主清单的实际路径。如果显示「需要重新授权」或「已过期」，再点一次注册即可。

## 数据在哪

图库是沙盒应用，所有数据都在自己的容器里：

```
~/Library/Containers/com.iridescent.ImageGallery/Data/Library/Application Support/
├── default.store        # 索引（SwiftData）
└── ImageGallery/        # 导入时复制进来的原片
```

- **备份**：用应用内的备份功能（设置 → 图库维护），它知道该包含哪些文件、该跳过哪些临时文件。直接拷 `default.store` 会漏掉 WAL。
- **迁移到新机器**：先备份，再在新机器上恢复，不要手工搬容器。
- **卸载**：退出应用 → 把 `ImageGallery.app` 拖进废纸篓 → 需要彻底清理时再删上面的容器目录。**删容器等于删图库**，导入的照片也在里面，务必先导出或备份。

## 更新

下载新版本，退出应用，把新的 `ImageGallery.app` 覆盖到「应用程序」。图库不动，SwiftData 会按版本自动迁移。

**不要用旧版本打开新版本的图库。** 数据结构只向前迁移；旧代码读到新库会报「无法打开图库数据库」。要回退请用升级前的备份恢复。

## 常见问题

**打开时提示「无法打开图库数据库」**
几乎都是版本不匹配：用旧版应用打开了新版图库。装回最新版即可；如果必须用旧版，先从备份恢复。

**Chrome 扩展显示「清单文件缺失或无法读取」**
应用被移动或删除了。扩展记住的是绝对路径，把它重新指到当前的 `ImageGallery.app/Contents/Resources/Chrome`。

**扩展能圈选，但保存时报 `hostForbidden`**
原生宿主清单里的 `allowed_origins` 与扩展实际 ID 不一致。到 设置 → 浏览器 重新注册；注册状态会检测到身份不匹配并提示。

**扩展报「未找到原生消息宿主」**
宿主清单没写或写到了浏览器不读的位置。同上，到 设置 → 浏览器 点注册，并确认面板里选的是 `Google`（或对应浏览器）的父目录。

**侧载扩展被自动停用**
Chrome 对非商店扩展的限制，扩展更新或配置文件重载后可能被置灰。到 `chrome://extensions` 重新启用即可。装上 Chrome 应用商店版本后不会有这个问题。
