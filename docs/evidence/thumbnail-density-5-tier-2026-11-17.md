# 缩略图离散预设 3 档 → 5 档（2026-11-17）

## 决策

用户拍板：**坚持离散预设**，110–240pt 区间分 **5 档**（等差 32.5pt 取整）。

| 档位 | pt | 图标（点阵） |
|---|---|---|
| extraSmall | 110 | 3×3 = 9 格 |
| small | 142 | 3×2 = 6 格 |
| medium（默认） | 175 | 2×2 = 4 格 |
| large | 207 | 1×2 = 2 格 |
| extraLarge | 240 | 1×1 = 1 格 |

`defaultSize`（⌘0 重置）由 200 改为 **medium = 175**。

## 改动

**生产代码**
- `ThumbnailDensity.swift`：三档 `small/medium/large` → 五档 `extraSmall/small/medium/large/extraLarge`，label / icon / iconName 同步。
- `ThumbnailSizingPolicy.swift`：`presetSizes` 改五档，`defaultSize` 改 175。
- `Copy+Models.swift` + `Localizable.xcstrings`：新增 `thumbnailDensityExtraSmall/ExtraLarge` 三语键（最小 / 最大）。

**测试**
- `ThumbnailDensityTests`：3→5 档断言、size 数值契约、nearest/larger/smaller 边界与 ⌘± 端点。
- `ThumbnailSizingPolicyTests`、`SettingsMigrationPolicyTests`、`UserSettingsTests`、`ContentViewModelInitTests`、`ContentViewModelSelectionTests`、`Phase6PresentationPolicyTests`：数值同步。
- `SidebarGridResizeTest`：注释改五档梯子。

**文档**
- `ARCHITECTURE.md` §3.3 档位表校正为新五档（消除旧 50/70 档位债）。
- `HANDOFF.md` 新增 3.14 节。
- `docs/reviews/…v1/` 00–04：REQ-02 决策状态更新为「已拍板离散 5 档」，IG-NATIVE-002/003 关闭与校正。

## 迁移兼容

`SettingsMigrationPolicy.normalizedThumbnailSize` 继续走 `clamp`：
- 老用户存量 200 → 吸附到 **207**（最近档）。
- NaN / ±Infinity → 回落 **175**。
- rawValue `small/medium/large` 保持不变，仅新增 `extraSmall/extraLarge`。

## 验证状态

| 项 | 结果 |
|---|---|
| 契约测试（45 项） | ✅ OK |
| 静态分析 gate | ✅ PASS |
| `build-for-testing` | ✅ SUCCEEDED（0 error 0 warning） |
| `git diff --check` | ✅ clean |
| 定向单测运行 | ⚠️ 本机 runner 秒退（已知环境限制，需普通终端） |

## 待办

- 在普通终端跑定向单测 + 完整 `scripts/run-acceptance.sh` 出正式结论。
- 改动未提交（18 文件），未推送远端。
