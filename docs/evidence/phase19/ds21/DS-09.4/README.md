# DS-09.4 · 本地化复核

2026-12-25 · macOS 隔离图库。[检查记录](checks.txt)包含 48 项单元测试、5 项界面测试、60 项脚本测试及三语编译结果。

## 实窗对照

| 语言 | 空图库与 ⌘O | 选中两项与保留期限 |
|---|---|---|
| 简体中文 | [导入媒体](empty-zh-Hans.png) | [将 2 项移到「最近删除」](confirmation-zh-Hans.png) |
| 繁體中文 | [匯入媒體](empty-zh-Hant.png) | [將 2 項移到「最近刪除」](confirmation-zh-Hant.png) |
| English | [Import Media](empty-en.png) | [Move 2 items to Recently Deleted](confirmation-en.png) |

- 分别启动三语界面，检查文件菜单、引导和按钮。⌘O 打开系统文件选择器，Esc 取消。截图仅保留应用窗口。
- 在两项测试素材中先选一项，Delete 后核对单项标题，再按 Esc、⌘A、Delete 核对复数、30 天说明及操作按钮。每次取消后仍有两项。英文说明和空状态引导均分两行完整显示，操作按钮未截断。
- 数量测试覆盖 0、1、2、100。保留期限覆盖 1、7、30、90 天，确认、清理提示与设置使用相同期限。网页导入另外用 23 和 images.example.com 验证三语数字与来源顺序。
- 实窗抽查上述主窗口路径，沿用测试环境的地区设置。没有遍历全部窗口、地区和字号组合。

## 资源复核

原检查只查 Swift 直接引用的本地化键。补齐目录中的缺项，包括旧设置文案、缩略图提示和格式字面量。修正 268 个未进入编译产物的简中值的翻译状态。除空字符串键外，1,338 个键在三种语言下的编译值均与目录一致。核对参数位置、类型、转义百分号及术语表。新增检查支持当前目录的 %@、%ld、%lld、位置参数与 %% 。遇到新格式需扩展检查。

## 复测

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-design-next -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/WebImportLocalizationTests \
  -only-testing:ImageGalleryTests/WorkspaceSubtitlePolicyTests \
  -only-testing:ImageGalleryTests/ContentViewModelRecycleBinTests \
  -only-testing:ImageGalleryTests/ContentViewModelImportTests \
  -only-testing:ImageGalleryUITests/Phase6LocalizationSmokeTest \
  -only-testing:ImageGalleryUITests/FailedImportRecoveryUITest
app=/tmp/ig-design-next/Build/Products/Debug/ImageGallery.app
python3 scripts/localization-catalog-audit.py --check --app "$app"
python3 scripts/terminology-audit.py --app "$app"
python3 -m unittest scripts.tests.test_static_scan_contracts scripts.tests.test_localized_format_contracts
```
