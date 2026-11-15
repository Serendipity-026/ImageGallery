# 第二批：开发签名产物与沙箱启动诊断

日期：2026-10-21。状态：开发签名构建/签名完整性通过，沙箱实际运行未通过；第二批仍进行中。浏览器扩展功能开发保持暂停。

## 本轮范围

没有修改产品源码、签名工程配置、钥匙串授权、系统信任或隐私设置。所有构建和辅助启动文件均在项目外 `/private/tmp/ImageGallery-panel-review-20261021.778Hoo/`。仅使用现有开发证书和项目现有 entitlements；不将开发签名当作 Developer ID 分发或公证。

最初尝试补紧凑窗口独立详情面板：启动 UUID 5A33DDDA-A4D9-4831-A23F-7A16A4390FF9 隔离图库，原生缩放生效，但边缘拖动未可靠缩窄；一次拖动落到图片触发第 2 张，后续菜单导航尝试使其到第 3 张，均仅夹具数据。窗口菜单子项连续返回 -10005 失效元素；键盘事件实际仍进入 Viewer，不能把 AX 子菜单列表当作已打开的真实菜单。未看到紧凑独立面板，故该项未验收。该实例经正常退出清理测试图库。

## 已验证证据

1. 旧未签名 Debug 检查显示 linker-signed adhoc、Info.plist 未绑定、没有资源封印；它不能证明应用沙箱权限在运行时生效。
2. 本机存在可用 Apple Development 身份。读取证书团队后，仅通过构建命令覆盖签名身份/团队，使用独立 SignedDerivedData，不修改项目。
3. `development-signed-debug.log`：当前源码开发签名 Debug 构建 BUILD SUCCEEDED，exit 0，主应用与既有嵌套依赖完成签名。扩展仅属于既有构建依赖，不是恢复扩展功能开发。
4. `development-signature-verify.log`：在可访问系统信任服务的正常权限下，codesign deep/strict 验证通过；另一次独立验证收回 exit 0。受限工具沙箱中的相同检查返回 CSSMERR_TP_NOT_TRUSTED，正常权限复核通过，故不将受限环境结果直接认作产物损坏。
5. `development-signature-details.log`：实际主产物有开发团队标识、runtime 标志及嵌入的 app-sandbox、bookmarks.app-scope、user-selected.read-write、network.client 权限；与项目声明一致。没有补授额外权限。

## 沙箱运行：尚未通过

使用已验证签名产物，通过 Launch Services 启动，明确传入 -isolated-review、容器内独立 UUID 图库和专用 defaults suite。源代码确认无效隔离参数会在普通图库启动前拒绝，绝不回退默认图库。UUID：738F7ECC-9AAE-415C-915F-A8EDC06D1A71，位于应用容器 Data/Library/Application Support/ImageGallery/UITestRuns 下。

- `development-signed-launch.log`：open 返回 0，但这只证明启动请求接受，不证明界面或初始化成功。
- CUA 读取同一个已确认存活进程两次 timeoutReached；没有因此重复启动或误连普通实例。
- PID 8522 的 `signed-startup.sample.txt`：主线程在 dyld/libSystem 初始化→_libsecinit_appsandbox→XPC mach_msg 等待，采样尚未进入应用入口。不能据此断言应用业务逻辑死锁，也未证明是系统授权弹窗。
- `signed-startup-system.log` 只见该进程 AppSandbox 初始化事件，没有足够错误信息确定原因。
- 隔离 SQLite 查询无法打开文件；没有取得成功建库/导入证据，不能记录沙箱导入通过。
- 在核对精确签名应用路径和 PID 后发送 TERM，结束本轮测试进程；后续 ps 确认无该进程。未修改系统服务或绕过安全保护。这里不是正常应用退出验收。

## 下一步

继续定位本机容器/沙箱初始化等待，必要时由用户检查系统提示或协助运行同一隔离产物；不得靠关闭 Sandbox/Hardened Runtime 换取通过。紧凑窗口独立面板仍需可用的实际窗口调整/观察路径。签名沙箱、VoiceOver、真实导入面板、恢复界面和三语言验收未齐，第二批不关闭，第三批仍待进入。

本轮采用 macOS 签名规范区分未签名构建、开发签名和运行验收；按 AppKit 面板规范保留现有窗口所有权，没有为迁就自动化工具改动 UI。没有测量性能，不声称动画或滚动达标。项目内仅保留结果记录，没有增加永久测试 target/源码。
