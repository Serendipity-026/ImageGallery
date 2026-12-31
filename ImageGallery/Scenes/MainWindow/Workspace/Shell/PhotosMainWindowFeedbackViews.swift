//
//  PhotosMainWindowFeedbackViews.swift
//  ImageGallery
//
//  Supporting views for the main window's import messages: file summaries,
//  outcome labels, disclosure styling, scrolling and escape handling.
//

import SwiftUI

struct BatchFeedbackFiles: View {
    let model: ContentViewModel
    let ids: Set<UUID>

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Spacing.xsPlus) {
            ForEach(model.grid.allPhotos.filter { ids.contains($0.id) }, id: \.id) { photo in
                FeedbackFilename(name: photo.filename)
            }
        }
    }
}

struct FeedbackFilename: View {
    let name: String

    var body: some View {
        Text(verbatim: name)
            .font(Typography.supportingText)
            .lineLimit(1)
            .truncationMode(.middle)
            .help(name)
            .textSelection(.enabled)
    }
}

extension ImportReport.Entry {
    /// A filename already shown above the reason need not be repeated.
    var detailReason: String? {
        guard let reason, !filename.isEmpty else { return reason }
        for separator in [": ", "："] {
            let suffix = separator + filename
            if reason.hasSuffix(suffix), reason.count > suffix.count {
                return String(reason.dropLast(suffix.count))
            }
        }
        return reason
    }
}

extension ImportReport.Outcome {
    var statusLabel: String {
        switch self {
        case .imported: Copy.Library.importInboxImported
        case .skipped: Copy.Library.importInboxSkipped
        case .cancelled: Copy.Library.importInboxCancelled
        case .failed: Copy.Library.importInboxFailed
        }
    }
}

struct FeedbackDisclosureStyle: DisclosureGroupStyle {
    let identifier: String
    var isReport = false

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button {
                configuration.isExpanded.toggle()
            } label: {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    let arrow = Image(systemName: configuration.isExpanded ? "chevron.down" : "chevron.right")
                        .font(Typography.caption.weight(.semibold))
                        .frame(width: isReport ? LayoutMetrics.compactControlHeight : Spacing.lg, height: LayoutMetrics.compactControlHeight)
                        .accessibilityHidden(true)
                    if isReport {
                        configuration.label
                        arrow
                    } else {
                        arrow
                        configuration.label
                            .font(Typography.supportingText)
                            .frame(maxWidth: .infinity, minHeight: LayoutMetrics.compactControlHeight, alignment: .leading)
                    }
                }
                .frame(minHeight: LayoutMetrics.compactControlHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.sm)))
            .accessibilityIdentifier(identifier)
            .accessibilityValue(Text(configuration.isExpanded ? Copy.Accessibility.a11ySectionExpanded : Copy.Accessibility.a11ySectionCollapsed))
            if configuration.isExpanded { configuration.content }
        }
    }
}

/// Fit short histories to their contents and scroll longer file lists.
struct MessageScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var height: CGFloat = 248

    var body: some View {
        ScrollView {
            content()
                .onGeometryChange(for: CGFloat.self) { min(360, ceil($0.size.height)) } action: {
                    if $0 > 0 { height = $0 }
                }
        }
        .frame(height: height)
        .scrollBounceBehavior(.basedOnSize)
    }
}


/// Undo can remove the focused control before AppKit routes cancelOperation.
/// Limit the monitor to the lifetime and window of this popover.
struct MessageEscapeHandler: NSViewRepresentable {
    @Binding var isPresented: Bool

    final class Coordinator {
        var monitor: Any?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak view] event in
            guard event.keyCode == 53, event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty,
                  isPresented, let popup = view?.window, popup.isVisible, let target = event.window,
                  target === popup || target === popup.parent else { return event }
            isPresented = false
            return nil
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        if let monitor = coordinator.monitor { NSEvent.removeMonitor(monitor) }
        coordinator.monitor = nil
    }
}
