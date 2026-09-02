# ImageGallery iOS

此目录是 iPhone App 的唯一代码根目录。未来的 iOS App target、iOS 单元/UI 测试、资源与 Share Extension 均放在这里。

现有 `ImageGallery/` 目录只属于 macOS App；不要将 iOS 专属的视图、资源或系统框架依赖放入其中。只有经过双端验证的纯 Swift 契约才可以移入仓库根目录的 `Shared/`。

移动端产品与交互边界见 [`docs/design/IPHONE-APP-DESIGN-PLAN-2026-09-02.md`](../docs/design/IPHONE-APP-DESIGN-PLAN-2026-09-02.md)。
