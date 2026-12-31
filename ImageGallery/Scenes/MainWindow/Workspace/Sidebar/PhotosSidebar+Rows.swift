import SwiftUI

/// Section chrome, row construction, and organization drop targets for the
/// custom photos sidebar.
extension PhotosSidebar {
    @ViewBuilder
    func sidebarSection<Content: View>(
        title: String,
        isExpanded: Binding<Bool>? = nil,
        roleHint: String? = nil,
        help: String? = nil,
        createAccessibilityIdentifier: String? = nil,
        alwaysShowCreate: Bool = false,
        onCreate: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let toggle: (() -> Void)? = isExpanded.map { binding in
            {
                withAnimation(Animations.resolved(Animations.sidebarTransition, reduceMotion: reduceMotion)) {
                    binding.wrappedValue.toggle()
                }
            }
        }

        let gap = AppRuntimeEnvironment.densitySample?.browser ?? LayoutMetrics.sidebarRowSpacing
        VStack(alignment: .leading, spacing: gap) {
            PhotosSidebarSectionHeader(
                title,
                roleHint: roleHint,
                help: help,
                createAccessibilityIdentifier: createAccessibilityIdentifier,
                alwaysShowCreate: alwaysShowCreate,
                action: onCreate,
                isExpanded: isExpanded?.wrappedValue,
                onToggle: toggle
            )

            if isExpanded?.wrappedValue ?? true {
                VStack(alignment: .leading, spacing: gap) {
                    content()
                }
            }
        }
    }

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
                    RoundedRectangle(cornerRadius: SidebarStyle.cornerRadius, style: .continuous)
                        .fill(SidebarAccent.selection.opacity(0.16))
                        .overlay {
                            RoundedRectangle(cornerRadius: SidebarStyle.cornerRadius, style: .continuous)
                                .strokeBorder(SidebarAccent.selection, lineWidth: 1)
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
            Text(Copy.Batch.dropPreviewApply(count))
                .font(Typography.caption)
                .foregroundStyle(InkPalette.link)
                .lineLimit(1)
                .accessibilityHidden(true)
        } else {
            Text(Copy.Batch.dropPreviewNoChange)
                .font(Typography.caption)
                .foregroundStyle(Surface.textSecondary)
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
        SidebarSelectableRow(
            systemImage: systemImage,
            title: title,
            subtitle: subtitle,
            count: count,
            isSelected: selection == tag,
            minHeight: LayoutMetrics.sidebarRowMinHeight,
            titleFont: selection == tag ? Typography.callout.weight(.semibold) : Typography.callout
        ) {
            selectSidebar(tag)
        }
        .id(tag)
    }
}
