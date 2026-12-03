# P1 / P2 Popup 证据（2026-12-03）

源文件：`/tmp/popup-harness/popup.html`、`/tmp/popup-harness/popup.css`，内容与 Chrome / Safari 扩展 popup 同步。

截图：本地 Chrome headless（CDP，980×1400 viewport），`prefers-color-scheme` 分别强制 light / dark，2× DPR。

- `popup-light.png`：760×1240，浅色。主按钮 `#8A5A3C` 白字，对比度 5.82:1。
- `popup-dark.png`：760×1240，深色。主按钮 `#C88764` 近黑字 `#1C1C1B`，对比度 5.77:1；旧版白字为 2.96:1，已修复。
- 两张图都已裁掉页面底部空白；popup 实际宽度 380px，截图是 2×。

关键修复：
- Chrome / Safari `popup.css` 使用 `color-scheme: light dark` + `prefers-color-scheme: dark` token。
- 深色 `--on-accent: #1c1c1b`；选中角标 `.image[aria-pressed=true] .mark` 同用该 token。
- `保存当前网页` 使用 `.save-secondary` 描边次要按钮；只有 `保存到 ImageGallery` 是 filled 主操作。
- Safari popup 的 HTML/CSS 已与 Chrome 对齐。
