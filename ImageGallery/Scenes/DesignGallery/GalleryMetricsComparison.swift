#if DEBUG
import SwiftUI

/// Deliberately isolated from preferences. Only the middle sample follows production spacing.
struct GalleryMetricsComparison: View {
    @Environment(\.colorScheme) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xl) {
            Text(verbatim: "详情面板 · 相同内容与控件高度，仅改变组内间距")
                .font(Typography.panelTitle)
            HStack(alignment: .top, spacing: Spacing.md) {
                sample("紧凑 · 候选", gap: Spacing.xs)
                sample("标准 · 当前", gap: PhotosChromeRhythm.inspectorRowSpacing)
                sample("宽松 · 候选", gap: Spacing.md)
            }
            Divider()
            Text(verbatim: "当前规格 · 轮廓与工具状态").font(Typography.panelTitle)
            HStack(spacing: Spacing.xl) {
                ForEach([Radius.sm, Radius.md, Radius.sheet, Radius.floating], id: \.self) { radius in
                    Text(verbatim: "\(Int(radius)) pt")
                        .font(Typography.captionMono)
                        .frame(width: 60, height: 40)
                        .background(Surface.chrome, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Surface.separator) }
                }
                Spacer()
                ForEach(["magnifyingglass", IconNames.fitWindow, IconNames.joinAlbum, "waveform"], id: \.self) { name in
                    Image(systemName: name).photosToolbarSymbol().photosToolbarClusterControl()
                        .activeToolMark(name == IconNames.fitWindow)
                }
            }
            Text(verbatim: "图标 \(Int(ToolbarIconStyle.symbolSize)) pt   /   画布 \(Int(ToolbarIconStyle.canvasSize)) pt   /   命中区域 \(Int(ToolbarIconStyle.clusterControlSize)) pt")
                .font(Typography.captionMono).foregroundStyle(Surface.textSecondary)
            HStack(spacing: Spacing.xl) {
                shadowSample("消息", Elevation.toast(for: appearance))
                shadowSample("浮层", Elevation.elevated)
                shadowSample("详情", Elevation.inspectorOverlay)
            }
        }
    }

    private func shadowSample(_ title: String, _ style: ElevationStyle) -> some View {
        Text(verbatim: "\(title) · \(Int(style.radius)) pt")
            .font(Typography.panelFieldLabel)
            .padding(Spacing.md)
            .frame(maxWidth: .infinity)
            .background {
                RoundedRectangle(cornerRadius: Radius.popover, style: .continuous)
                    .fill(Surface.chrome)
                    .shadow(color: style.color, radius: style.radius, x: style.x, y: style.y)
            }
    }

    private func sample(_ title: String, gap: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: gap) {
            Text(verbatim: title).font(Typography.panelGroupTitle)
            Text(verbatim: "间距 \(Int(gap)) pt").font(Typography.captionMono).foregroundStyle(Surface.textSecondary)
            ForEach(["曝光时间", "焦距", "感光度", "尺寸", "文件大小"], id: \.self) { name in
                HStack(spacing: Spacing.xs) {
                    Text(verbatim: name).font(Typography.panelFieldLabel).foregroundStyle(Surface.textSecondary)
                    InspectorReadout(value: values[name] ?? "—")
                }
                .frame(minHeight: LayoutMetrics.compactControlHeight)
            }
            FormActionButton(Copy.LocalVision.visionStart, emphasis: .secondary) { }
                .disabled(true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Surface.chrome, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("galleryDensity-\(Int(gap))")
    }

    private let values = ["曝光时间": "1/250 s", "焦距": "35 mm", "感光度": "ISO 400",
                          "尺寸": "6000 × 4000", "文件大小": "24.6 MB"]
}
#endif
