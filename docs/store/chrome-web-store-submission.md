# Chrome Web Store 提交材料

这份文件只解决一件事：把 `BrowserExtensions/Chrome` 变成一个能过审的列表。所有
文案都可以直接复制进开发者后台，所有校验都可以在本地先跑一遍。

## 0. 先决条件

| 项目 | 状态 | 说明 |
|---|---|---|
| 开发者账号 | 待办 | 一次性 5 USD 注册费，个人账号即可，需能收邮件 |
| 扩展包 | 就绪 | `scripts/package-chrome-extension.sh` |
| 图标（16/32/48/128） | 就绪 | `BrowserExtensions/Chrome/icons/`，尺寸已校验 |
| 截图 | 待补 | 见第 4 节，至少 1 张 |
| 隐私政策 URL | 待办 | 见第 6 节，正文已备好，需要一个公开地址 |
| 商店 ID 与宿主登记一致 | 提交后必查 | 见第 7 节 |

## 1. 打包

```sh
scripts/package-chrome-extension.sh --verify   # 只校验，不产出文件
scripts/package-chrome-extension.sh            # 产出 build/store/ImageGallery-WebCollection-<version>.zip
```

脚本会拦下四类会被商店退回的问题：manifest 不在压缩包根、`manifest_version` 不是 3、
图标声明尺寸与真实像素不符、**`key` 缺失**。最后一条最关键：`key` 决定了扩展 ID，而宿主
清单的 `allowed_origins` 依赖这个 ID，去掉它等于换了一个扩展。

上传前把版本号改在 `BrowserExtensions/Chrome/manifest.json` 的 `version` 上；商店不接受
相同版本号的重复上传。

## 2. 列表信息

**名称**（≤75 字符）

- zh-Hans：`ImageGallery 网页收集`
- en：`ImageGallery Web Collection`

**简短描述**（≤132 字符）

- zh-Hans：`把你在网页上明确选中的图片，一键交给本机的 ImageGallery 应用保存。不自动抓取、不上传服务器。`
- en：`Send the images you explicitly pick on a web page to ImageGallery on your Mac. No scraping, no servers.`

**详细描述**（≤16000 字符）

- zh-Hans：

  > ImageGallery 网页收集把网页上的图片带进你的本机相册。
  >
  > 使用方法：在图片上右键，或在工具栏点开按钮后框选多张图片，确认后这批图片会交给
  > Mac 上运行的 ImageGallery 应用，由应用统一确认并写入图库。
  >
  > 有意为之的限制：
  > - 只处理你主动选择的那几张图片，不会扫描整页、不会后台抓取。
  > - 图片地址直接交给本机的 ImageGallery，扩展本身不发起任何网络请求，也没有服务器。
  > - 只接受 HTTPS 地址，内网与本机地址一律拒绝。
  > - 需要先安装 ImageGallery for Mac，扩展本身不含写入图库的能力。
  >
  > 未安装应用时，扩展会提示你前往应用的「设置 → 浏览器」完成安装。

- en：

  > ImageGallery Web Collection brings images from a web page into your local photo library.
  >
  > Right-click a single image, or open the toolbar button and marquee several, then confirm:
  > the selection is handed to ImageGallery running on your Mac, which confirms and writes it
  > to your library.
  >
  > Deliberate limits:
  > - Only the images you explicitly pick are handled. Nothing scans the page, nothing runs in
  >   the background.
  > - Image addresses go straight to ImageGallery on this Mac. The extension makes no network
  >   requests and has no server.
  > - HTTPS only. Loopback, private-network and metadata addresses are refused.
  > - ImageGallery for Mac must be installed first; the extension cannot write to a library on
  >   its own.
  >
  > Without the app, the extension says so and points at Settings → Browser in ImageGallery.

**类别**：`生产工具` / `Productivity`
**语言**：简体中文、English

## 3. 单一用途声明

后台会要求一句「这个扩展的唯一用途是什么」，直接使用：

> 把用户在当前网页上明确选中的图片交给本机的 ImageGallery 应用保存。

英文：

> Hand the images a person explicitly picks on the current page to ImageGallery on the same Mac.

## 4. 截图

规格：`1280×800` 或 `640×400` PNG/JPEG，最多 5 张。建议拍三张：

1. 工具栏弹出选择器、页面上若干图片处于选中态（体现「只选你点的」）。
2. 应用内确认弹窗（体现「写入前必须确认」）。
3. 应用的「设置 → 浏览器」安装面板（体现「装了扩展但没装应用时有指引」）。

截图必须来自真实运行，不要拼贴或加无关文字。

## 5. 权限说明

后台逐个权限要求填写理由，逐条复制：

| 权限 | 填写内容 |
|---|---|
| `contextMenus` | 在图片上提供「保存图片到 ImageGallery」的右键入口，这是单张保存的唯一触发方式。 |
| `nativeMessaging` | 浏览器不允许扩展直接写入本机图库，必须把选中的图片地址交给本机的 ImageGallery 应用，由应用完成确认与写入。 |
| `activeTab` | 只有用户点击工具栏按钮后，才读取当前标签页以显示选择器；扩展不持有任何站点权限。 |
| `scripting` | 在用户触发后把选择器脚本注入当前标签页，用于框选图片。 |

关键点：清单里**没有 `host_permissions`**，也没有任何常驻的页面访问权。审核若追问
「为什么能读到页面内容」，答案就是 `activeTab` 加用户点击。

## 6. 隐私与数据使用

**数据使用声明**（后台勾选项）建议：

- 不收集个人身份信息
- 不向第三方出售或传输数据
- 不用于广告、信用、借贷评估
- 仅在用户主动触发时读取当前标签页的图片地址
- 图片地址只发送到本机已安装的 ImageGallery，不经过任何服务器

**隐私政策正文**见同目录 `privacy-policy.md`，需要一个公开可访问的 URL。可选托管方式：

1. 仓库公开后，用 `https://raw.githubusercontent.com/<owner>/<repo>/main/docs/store/privacy-policy.md`；
2. GitHub Pages 渲染成 HTML（更符合审核预期）；
3. 任意静态托管。

仓库当前是私有的，所以这一项**必须先解决公开地址**，否则后台无法提交。

## 7. 提交后必须核对的一件事

商店用自己的签名密钥，扩展 ID 由它决定。包里虽然有 `key`，但**不要假设商店一定沿用**：

1. 上传后在开发者后台查看该 item 的 **Extension ID**。
2. 与 `hfmapfigicjgmgaahobaiipdmlcdipfl` 比较。
3. 相同：什么都不用做，宿主已经认这个 ID。
4. 不同：把新 ID 同时填进两处后重新发版——
   - `ImageGallery/Features/BrowserExtension/ChromiumHostInstaller.swift` 的 `storeIdentifier`
   - `scripts/install-chrome-native-host.py` 的 `STORE_EXTENSION_ID`

   契约测试保证两侧一致；重装宿主后，已有的注册会被判为 `.outdated` 并引导重写。

漏掉第 4 步的症状很容易误判：扩展装得上、卡片正常、点保存却失败，宿主侧记录
`hostForbidden`。

## 8. 审核备注

提交时可在给审核员的备注里写：

> 本扩展没有服务器，也不发起网络请求。它读取用户在当前标签页上明确选中的图片地址，
> 通过 nativeMessaging 交给同一台 Mac 上已安装的 ImageGallery 应用。宿主程序随
> ImageGallery.app 分发（`Contents/Helpers/ImageGalleryNativeHost`），扩展本身不含可执行
> 代码。未安装应用时扩展会明确提示安装位置，不会静默失败。仅接受 HTTPS 地址，内网与
> 云元数据地址在扩展和宿主两侧都会被拒绝。

这三条正好对应审核最常问的三件事：要 `nativeMessaging` 干什么、为什么能读页面、有没有
服务器在收数据。
