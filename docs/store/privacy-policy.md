# ImageGallery 网页收集 — 隐私政策 / Privacy Policy

最后更新：2026-11-19 · Last updated: 2026-11-19

> 发布前请把两处 `<待填写>` 换成真实信息：联系邮箱、开发者名称。

## 中文

### 一句话

这个扩展不收集、不上传、不存储你的任何数据。它只把你**主动选中**的图片地址交给同一台 Mac 上的 ImageGallery 应用。

### 扩展会处理什么

- 在你点击工具栏按钮或右键菜单之后，读取**当前标签页**中你选中的那些图片的地址。
- 把这些地址通过浏览器提供的原生消息通道（nativeMessaging）交给本机已安装的 ImageGallery 应用。

除此之外不读取任何内容：不扫描整页、不读取其他标签页、不读取浏览历史、不读取表单或输入内容。

### 扩展不会做什么

- 不向任何服务器发送数据。扩展没有后端，代码中不存在网络请求。
- 不收集个人身份信息、位置、设备标识或使用统计。
- 不使用 Cookie、不嵌入分析或广告 SDK。
- 不存储你的图片或地址：扩展不使用本地存储，进程结束后不保留任何记录。
- 不向第三方出售、共享或转让任何数据。

### 唯一的外部通信

扩展与本机应用之间的通信不经过网络，由操作系统在进程间直接传递。应用收到地址后如何下载与保存，由 ImageGallery 应用自身的隐私说明覆盖。

### 权限为什么需要

| 权限 | 用途 |
|---|---|
| `contextMenus` | 在图片上提供右键保存入口 |
| `activeTab` | 用户点击后才读取当前标签页 |
| `scripting` | 用户触发后在当前页显示选择器 |
| `nativeMessaging` | 把选中的图片地址交给本机应用 |

### 儿童

本扩展不面向 13 岁以下儿童，也不收集任何人的数据。

### 变更

本政策如有变更，将更新本页顶部的日期。由于扩展不收集数据，变更预计仅限于措辞澄清。

### 联系

邮箱：`<待填写>`

---

## English

### In one sentence

This extension does not collect, upload, or store any of your data. It only hands the addresses of images **you explicitly picked** to ImageGallery on the same Mac.

### What it handles

- After you click the toolbar button or the context menu item, it reads the addresses of the images you selected on the **current tab**.
- It passes those addresses to the installed ImageGallery app through the browser's native messaging channel.

Nothing else is read: no page scanning, no other tabs, no browsing history, no forms or input.

### What it does not do

- It sends nothing to any server. There is no backend, and no network request exists in the code.
- It collects no personal data, location, device identifiers, or usage statistics.
- It uses no cookies and embeds no analytics or advertising SDK.
- It stores neither your images nor their addresses: the extension uses no local storage and keeps no record after it exits.
- It sells, shares, or transfers no data to third parties.

### The only external communication

Messages between the extension and the app never touch the network; the operating system delivers them between processes on the same machine. How the app downloads and saves an image afterwards is covered by ImageGallery's own privacy documentation.

### Why each permission is needed

| Permission | Purpose |
|---|---|
| `contextMenus` | Right-click entry for a single image |
| `activeTab` | Read the current tab, only after you click |
| `scripting` | Show the picker on the current page after you trigger it |
| `nativeMessaging` | Hand the picked addresses to the local app |

### Children

This extension is not directed at children under 13 and collects no one's data.

### Changes

Any change will update the date at the top of this page. Since no data is collected, changes are expected to be clarifications of wording only.

### Contact

Email: `<to be filled>`
