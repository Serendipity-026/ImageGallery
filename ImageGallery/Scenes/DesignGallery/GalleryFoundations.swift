#if DEBUG
import SwiftUI

/// Only the comparison column carries experimental values. Nothing here sets preferences.
struct GalleryFoundations: View {
    private enum Section: String, CaseIterable {
        case colors = "色板"
        case type = "字阶与间距"
        case shape = "图标、圆角与阴影"
    }

    @State private var section = Section.colors
    @Environment(\.self) private var environment

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack {
                Text(verbatim: "基础样本").font(Typography.panelHeading)
                Spacer()
                Picker(selection: $section) {
                    ForEach(Section.allCases, id: \.self) { item in
                        Text(verbatim: item.rawValue).tag(item)
                    }
                } label: { Text(verbatim: "样本类别") }
                .labelsHidden().pickerStyle(.segmented).fixedSize()
                .accessibilityIdentifier("galleryFoundationSections")
            }
            switch section {
            case .colors: colors
            case .type: typography
            case .shape: geometry
            }
        }
    }

    private func comparison<Current: View, Candidate: View>(
        _ role: String, @ViewBuilder current: () -> Current, @ViewBuilder candidate: () -> Candidate
    ) -> some View {
        HStack(spacing: Spacing.xl) {
            Text(verbatim: role)
                .font(Typography.panelFieldValue).foregroundStyle(Surface.textSecondary)
                .frame(width: 96, alignment: .leading)
            current().frame(maxWidth: .infinity, alignment: .leading)
            candidate().frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func headings(_ role: String) -> some View {
        comparison(role) {
            Text(verbatim: "生产值").accessibilityIdentifier("foundationCurrent")
        } candidate: {
            Text(verbatim: "候选值 · 2.1").accessibilityIdentifier("foundationCandidate")
        }
        .font(Typography.panelSectionTitle)
    }

    private func note(_ value: String) -> some View {
        Text(verbatim: value).font(Typography.supportingText)
            .foregroundStyle(Surface.textSecondary).fixedSize(horizontal: false, vertical: true)
    }

    private var colors: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            headings("色板 · sRGB")
            Divider()
            swatches("作品画布", Surface.contentCanvas, 0xF2F1EE, 0x222221)
            swatches("主背景", Surface.canvas, 0xF7F6F3, 0x272726)
            swatches("导航与面板", Surface.chrome, 0xF0EFEB, 0x2D2C2B)
            swatches("浮层底色", Surface.elevated, 0xFCFBF9, 0x353432)
            swatches("控件底色", Surface.panel, 0xEAE8E4, 0x3D3C3A)
            swatches("弱边界", Surface.separator, 0xDEDCD6, 0x464441)
            Divider()
            swatches("主要文字", Surface.textPrimary, 0x282724, 0xF0EFEC)
            swatches("次要文字", Surface.textSecondary, 0x66635E, 0xB9B6B1)
            swatches("品牌强调", SidebarAccent.selection, 0xB77750, 0xC98C65)
            note("生产值按当前外观解析，百分比表示不透明度。候选色仅区分明暗。浮层展示基础色，不含材质。")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("foundationColors")
    }

    private func swatches(_ role: String, _ color: Color, _ light: Int, _ dark: Int) -> some View {
        let rgb = environment.colorScheme == .dark ? dark : light
        return comparison(role) {
            swatch(color)
        } candidate: {
            swatch(Color(.sRGB, red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
                         blue: Double(rgb & 255) / 255))
        }
    }

    private func swatch(_ color: Color) -> some View {
        let resolved = color.resolve(in: environment)
        let hex = [resolved.red, resolved.green, resolved.blue].map {
            String(format: "%02X", Int((min(1, max(0, $0)) * 255).rounded()))
        }.joined()
        let opacity = resolved.opacity < 1 ? "  \(Int((resolved.opacity * 100).rounded()))%" : ""
        return HStack(spacing: Spacing.md) {
            RoundedRectangle(cornerRadius: Radius.xs)
                .fill(color).frame(height: LayoutMetrics.controlHeight)
                .overlay { RoundedRectangle(cornerRadius: Radius.xs).strokeBorder(Surface.separator) }
            Text(verbatim: "#" + hex + opacity).font(Typography.bodyMono)
                .frame(width: 106, alignment: .leading)
        }
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            headings("字阶 · pt")
            Divider()
            typeRow("面板标题", "素材详情", Typography.panelTitle, 15, 15, .semibold)
            typeRow("紧凑分组", "拍摄信息", Typography.panelGroupTitle, 11, 13, .semibold)
            typeRow("正文", "保留原始文件", Typography.body, 13, 13, .medium)
            typeRow("属性值", "Alpine Lake", Typography.panelFieldValue, 12, 13, .regular)
            typeRow("辅助说明", "自动保存更改", Typography.panelSupporting, 10, 12, .regular)
            typeRow("列表元数据", "24.6 MB", Typography.tableMetadata, 11, 11, .regular)
            Divider()
            Text(verbatim: "间距 · pt").font(Typography.panelTitle)
            HStack(alignment: .bottom, spacing: Spacing.sm) {
                ForEach([Spacing.xxs, Spacing.xs, Spacing.xsPlus, Spacing.sm, Spacing.md,
                         Spacing.lg, Spacing.xl, Spacing.xxl], id: \.self) { gap in
                    measure(gap)
                }
                Divider().frame(height: 50)
                measure(32)
            }
            note("生产刻度从 2 到 24 pt。32 pt 为页面留白候选。详情行距采用 \(Int(PhotosChromeRhythm.inspectorRowSpacing)) pt，4 与 12 pt 方案见密度对照。")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("foundationType")
    }

    private func measure(_ gap: CGFloat) -> some View {
        VStack(spacing: Spacing.sm) {
            Rectangle().fill(InkPalette.link).frame(width: gap, height: LayoutMetrics.controlHeight)
            Text(verbatim: "\(Int(gap))").font(Typography.bodyMono)
        }
        .frame(maxWidth: .infinity)
    }

    private func typeRow(_ role: String, _ sample: String, _ font: Font,
                         _ size: Int, _ proposed: Int, _ weight: Font.Weight) -> some View {
        // macOS 15 uses the measured default sizes from DS-02.1 and DS-02.3.
        let currentSize: Int
        if #available(macOS 26.0, *) {
            currentSize = Int(font.resolve(in: environment.fontResolutionContext).pointSize.rounded())
        } else {
            currentSize = size
        }
        func specimen(_ face: Font, _ points: Int) -> some View {
            HStack {
                Text(verbatim: sample).font(face)
                Spacer()
                let label = weight == .semibold ? "半粗" : weight == .medium ? "中等" : "常规"
                note("\(points)  \(label)")
            }.frame(minHeight: LayoutMetrics.controlHeight)
        }
        return comparison(role) {
            specimen(font, currentSize)
        } candidate: {
            specimen(currentSize == proposed ? font : .system(size: CGFloat(proposed), weight: weight), proposed)
        }
    }

    private var geometry: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            headings("图标 · pt")
            comparison("工具栏") {
                HStack(spacing: Spacing.sm) {
                    ForEach(["magnifyingglass", IconNames.fitWindow, IconNames.joinAlbum, "waveform"], id: \.self) { name in
                        Image(systemName: name).photosToolbarSymbol().photosToolbarClusterControl()
                            .background(Surface.chrome, in: RoundedRectangle(cornerRadius: Radius.sm))
                    }
                }
            } candidate: {
                note("沿用生产值。符号 \(Int(ToolbarIconStyle.symbolSize))，画布 \(Int(ToolbarIconStyle.canvasSize))，命中区 \(Int(ToolbarIconStyle.clusterControlSize))。")
            }
            Divider()
            headings("圆角 · pt")
            comparison("连续圆角") {
                corners([Radius.xs, Radius.sm, Radius.md, Radius.sheet, Radius.floating])
            } candidate: {
                corners([4, 6, 8, 12, 16])
            }
            note("生产表单圆角 \(Int(Radius.sheet)) pt。16 pt 仅用于大型模态容器试验。")
            Divider()
            Text(verbatim: "阴影 · 生产值").font(Typography.panelTitle)
            HStack(spacing: Spacing.lg) {
                shadow("消息", Elevation.toast(for: environment.colorScheme))
                shadow("拖拽", Elevation.dragging)
                shadow("浮层", Elevation.elevated)
                shadow("详情抽屉", Elevation.inspectorOverlay)
            }
            note("候选沿用生产值。数字依次为模糊半径、水平与垂直偏移（pt），末项为解析后的不透明度。")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("foundationShape")
    }

    private func corners(_ values: [CGFloat]) -> some View {
        HStack(spacing: Spacing.sm) {
            ForEach(values, id: \.self) { value in
                Text(verbatim: "\(Int(value))").font(Typography.bodyMono)
                    .frame(maxWidth: .infinity).frame(height: 42)
                    .background(Surface.chrome, in: RoundedRectangle(cornerRadius: value, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: value, style: .continuous).strokeBorder(Surface.separator) }
            }
        }
    }

    private func shadow(_ name: String, _ style: ElevationStyle) -> some View {
        let opacity = Int((style.color.resolve(in: environment).opacity * 100).rounded())
        return VStack(spacing: Spacing.sm) {
            Text(verbatim: name).font(Typography.panelAction)
            Text(verbatim: "\(Int(style.radius))   \(Int(style.x))   \(Int(style.y))   \(opacity)%")
                .font(Typography.captionMono).foregroundStyle(Surface.textSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, Spacing.lg)
        .background {
            RoundedRectangle(cornerRadius: Radius.md).fill(Surface.chrome)
                .shadow(color: style.color, radius: style.radius, x: style.x, y: style.y)
        }
    }
}
#endif
