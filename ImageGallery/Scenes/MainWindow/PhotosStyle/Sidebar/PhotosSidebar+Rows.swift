import SwiftUI

/// Row content, selection treatment, and organization drop targets for the
/// photos sidebar.
extension PhotosSidebar {
    func organizationDropRow<Content: View>(
        _ content: Content,
        target: DropTarget,
        previewCount: @escaping () -> Int,
        onDrop: @escaping ([URL]) -> Bool
    ) -> some View {
        content
            .dropDestination(for: URL.self) { urls, _ in
                let accepted = onDrop(urls)
                activeDropTarget = nil
                return accepted
            } isTargeted: { isTargeted in
                activeDropTarget = isTargeted ? target : nil
            }
            .background {
                if activeDropTarget == target {
                    RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                        .fill(.tint.opacity(0.16))
                        .overlay {
                            RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                                .strokeBorder(.tint, lineWidth: 1)
                        }
                        .padding(.horizontal, Spacing.xxs)
                }
            }
            .overlay(alignment: .trailing) {
                if activeDropTarget == target {
                    organizationDropPreview(previewCount())
                        .padding(.trailing, Spacing.sm)
                }
            }
            .animation(
                Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
                value: activeDropTarget
            )
    }

    @ViewBuilder
    func organizationDropPreview(_ count: Int) -> some View {
        if count > 0 {
            Text(Copy.dropPreviewApply(count))
                .font(Typography.caption)
                .foregroundStyle(.tint)
                .lineLimit(1)
                .accessibilityHidden(true)
        } else {
            Text(Copy.dropPreviewNoChange)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityHidden(true)
        }
    }

    func row(
        _ title: String,
        systemImage: String,
        count: Int?,
        subtitle: String? = nil,
        tag: SidebarSelection
    ) -> some View {
        NavigationLink(value: tag) {
            rowContent(
                title,
                systemImage: systemImage,
                count: count,
                subtitle: subtitle,
                isSelected: selection == tag
            )
            .background {
                if selection == tag {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(SidebarAccent.selection)
                        .padding(.horizontal, -8)
                        .padding(.vertical, -5)
                }
            }
        }
    }

    func rowContent(
        _ title: String,
        systemImage: String,
        count: Int?,
        subtitle: String?,
        isSelected: Bool
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            Label {
                sidebarRowTitle(title, subtitle: subtitle)
            } icon: {
                Image(systemName: systemImage)
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
                    .imageScale(.medium)
                    .frame(width: 18)
            }
            .labelStyle(.titleAndIcon)

            Spacer(minLength: Spacing.sm)

            if let count {
                Text(count, format: .number)
                    .font(Typography.sidebarCount)
                    .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Surface.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .font(Typography.callout)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .lineLimit(1)
        .frame(minHeight: LayoutMetrics.sidebarRowMinHeight, alignment: .center)
    }

    @ViewBuilder
    func sidebarRowTitle(_ title: String, subtitle: String?) -> some View {
        if let subtitle {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(title)
                    .lineLimit(1)

                Text(subtitle)
                    .font(Typography.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } else {
            Text(title)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(title)
        }
    }
}
