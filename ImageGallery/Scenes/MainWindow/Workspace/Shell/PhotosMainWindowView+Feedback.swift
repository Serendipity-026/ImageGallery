//
//  PhotosMainWindowView+Feedback.swift
//  ImageGallery
//

import SwiftUI

extension PhotosMainWindowView {
    @ViewBuilder
    var statusFeedback: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            // Persistent storage failures take precedence over transient toasts.
            if let storageError = model.storageErrorMessage {
                StorageErrorBanner(
                    message: storageError,
                    onRetry: onRetryStorage,
                    onDismiss: onDismissStorageError
                )
                .transition(MotionTransitions.topStatus)
            } else if let toast = model.toastQueue.first {
                ToastView(
                    message: toast.message,
                    type: toast.type,
                    duration: toast.duration.seconds,
                    onDismiss: { onToastDismiss(toast.id) },
                    undoAction: toast.undoAction,
                    action: toast.action,
                    tracksUndoTarget: toast.usesEditHistory && model.undoManager.undoStack.last != nil,
                    undoInProgress: toast.usesEditHistory && model.undoManager.isPerformingAsyncOperation
                )
                .id(toast.id)
                .transition(MotionTransitions.topStatus)
                if toast.usesEditHistory, let entry = model.undoManager.undoStack.last,
                   !entry.affectedPhotoIDs.isEmpty {
                    Group {
                        if entry.affectedPhotoIDs.count == 1, let id = entry.affectedPhotoIDs.first {
                            if let photo = model.grid.allPhotos.first(where: { $0.id == id }) {
                                FeedbackFilename(name: photo.filename)
                                    .foregroundStyle(Surface.textSecondary)
                            }
                        } else {
                            DisclosureGroup(String(localized: "messageAffectedFiles", defaultValue: "涉及文件")) {
                                BatchFeedbackFiles(model: model, ids: entry.affectedPhotoIDs)
                            }
                            .disclosureGroupStyle(FeedbackDisclosureStyle(identifier: "batchResultDetails"))
                        }
                    }
                    .padding(.leading, FeedbackPresentationMetrics.detailInset)
                    .id(entry.id)
                }
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        // A replacement still gets its own identity for actions and VoiceOver,
        // but only entering or leaving the status slot moves the surface.
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.storageErrorMessage != nil || !model.toastQueue.isEmpty
        )
    }

    @ViewBuilder
    var importSessionFeedback: some View {
        Group {
            if let progress = model.importVM.importProgress {
                ImportProgressBanner(
                    progress: progress,
                    onCancel: { model.importVM.cancelImport() }
                )
                .transition(MotionTransitions.bottomStatus)
            }
        }
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .frame(maxWidth: .infinity)
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.importVM.importProgress != nil
        )
    }

    @ViewBuilder
    var exportFeedback: some View {
        Group {
            if let progress = model.grid.exportProgress {
                ExportProgressBanner(
                    progress: progress,
                    onCancel: { model.grid.cancelExport() }
                )
                .transition(MotionTransitions.bottomStatus)
            }
        }
        .animation(
            Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
            value: model.grid.exportProgress != nil
        )
    }

    var importMessages: some View {
        let state = model.importVM.sessionState
        let hasCurrentStatus = model.storageErrorMessage != nil || !model.toastQueue.isEmpty
            || state.progress != nil || model.grid.exportProgress != nil
        return VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(String(localized: "messageCenterTitle", defaultValue: "消息")).font(Typography.panelTitle)
                Spacer()
                InspectorCloseButton(
                    label: String(localized: "messageClose", defaultValue: "关闭消息"),
                    identifier: "messageCenterClose", action: { showingMessages = false }
                )
            }
            MessageScroll {
                VStack(alignment: .leading, spacing: Spacing.xsPlus) {
                    if hasCurrentStatus {
                        importSessionFeedback
                        exportFeedback
                        statusFeedback
                    }
                    if !state.reports.isEmpty {
                        if hasCurrentStatus { Divider().padding(.top, Spacing.xsPlus) }
                        HStack {
                            Text(String(localized: "messageImportHistory", defaultValue: "导入历史"))
                                .font(Typography.panelGroupTitle)
                                .foregroundStyle(Surface.textSecondary)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            Button {
                                state.reports.removeAll()
                                state.unreadReportIDs.removeAll()
                            } label: {
                                Text(String(localized: "messageClearHistory", defaultValue: "清除历史"))
                                    .font(Typography.supportingText)
                                    .padding(.horizontal, Spacing.xs)
                                    .frame(minHeight: LayoutMetrics.compactControlHeight)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(InspectorButtonStyle(shape: RoundedRectangle(cornerRadius: Radius.sm)))
                            .accessibilityHint(String(localized: "messageClearHistoryHelp", defaultValue: "清除导入历史，不影响当前操作"))
                        }
                        ForEach(state.reports) { report in
                            historyRow(report)
                            if report.id != state.reports.last?.id {
                                Divider().padding(.leading, FeedbackPresentationMetrics.detailInset)
                            }
                        }
                    } else if !hasCurrentStatus {
                        FeedbackPlaceholder(title: String(localized: "messageHistoryEmpty", defaultValue: "暂无历史消息"),
                                            symbol: "tray")
                            .frame(maxWidth: .infinity, minHeight: 70)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.inMessageCenter, true)
            }
        }
        .padding(Spacing.lg).frame(width: 360)
        .background(Surface.chrome.opacity(overlayPreferences.rendering == .material ? FeedbackSurfaceTone.neutralBackingOpacity : 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("messageCenterSurface")
        .focusable()
        .focused($isMessagesFocused)
        .background { MessageEscapeHandler(isPresented: $showingMessages) }
        .onExitCommand { showingMessages = false }
        .onAppear { state.unreadReportIDs.removeAll(); isMessagesFocused = true }
        .onChange(of: state.reports.first?.id) { _, _ in
            if showingMessages { state.unreadReportIDs.removeAll() }
        }
    }

    private func historyRow(_ report: ImportReport) -> some View {
        let state = model.importVM.sessionState
        let type: ToastView.ToastType = report.failedCount > 0
            ? (report.importedCount > 0 ? .warning : .error)
            : (report.importedCount > 0 ? .success : .info)
        let summary = importMessageSummary(report)
        let heading = MessageHeading(type: type, isHistory: true) {
            Text(summary)
                .help(report.failedCount > 0
                    ? String.localizedStringWithFormat(String(localized: "messageFailureDetails", defaultValue: "查看失败详情（%lld）"), report.failedCount)
                    : Copy.importInboxDetails)
        } controls: {
            reportTime(report)
        }
        return HStack(alignment: .top, spacing: Spacing.xs) {
            if report.entries.isEmpty {
                heading
            } else {
                DisclosureGroup {
                    importResultRows(report)
                        .padding(.leading, FeedbackPresentationMetrics.detailInset)
                } label: {
                    heading
                }
                .disclosureGroupStyle(FeedbackDisclosureStyle(
                    identifier: report.failedCount > 0 ? "importFailureDetails" : "importResultDetails",
                    isReport: true
                ))
            }
            // With one report, the section action already clears this exact item.
            if state.reports.count > 1 {
                FeedbackCloseButton(
                    identifier: "importMessageRemove",
                    label: String(localized: "messageRemove", defaultValue: "清除此消息")
                ) {
                    state.reports.removeAll { $0.id == report.id }
                    state.unreadReportIDs.remove(report.id)
                }
            }
        }
    }

    private func reportTime(_ report: ImportReport) -> some View {
        let date = report.finishedAt
        let calendar = Calendar.current
        let style: Date.FormatStyle = calendar.isDateInToday(date)
            ? .dateTime.hour().minute()
            : calendar.isDate(date, equalTo: .now, toGranularity: .year)
                ? .dateTime.month().day().hour().minute()
                : .dateTime.year().month().day().hour().minute()
        let fullDate = date.formatted(date: .long, time: .standard)
        return Text(date, format: style)
            .font(Typography.panelSupporting)
            .monospacedDigit()
            .foregroundStyle(Surface.textSecondary)
            .frame(minHeight: LayoutMetrics.compactControlHeight)
            .accessibilityLabel(fullDate)
            .help(fullDate)
    }

    private func importResultRows(_ report: ImportReport) -> some View {
        let state = model.importVM.sessionState
        return LazyVStack(alignment: .leading, spacing: Spacing.sm) {
            if report.offersFileReselection {
                Button(String(localized: "messageSelectFiles", defaultValue: "重新选择文件导入…")) {
                    showingMessages = false
                    model.importVM.chooseFilesForImport()
                }
                .sheetSecondaryActionStyle()
                .disabled(state.progress != nil || state.duplicateCheck != nil)
                .help(String(localized: "messageSelectFilesHelp", defaultValue: "重新选择需要导入的文件"))
                .accessibilityIdentifier("importMessageSelectFiles")
            }
            if report.failedCount > 0 && (state.progress != nil || state.duplicateCheck != nil) {
                Text(String(localized: "importRetryBusy", defaultValue: "请先完成或取消当前导入，再重试失败的素材。"))
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
            }
            let failures = report.entries.filter { $0.outcome == .failed }
            let remaining = report.entries.filter { $0.outcome != .failed }
            ForEach(failures + remaining) { entry in
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(alignment: .firstTextBaseline) {
                        FeedbackFilename(name: entry.filename)
                        Spacer(minLength: Spacing.sm)
                        Text(entry.outcome.statusLabel)
                            .font(entry.outcome == .failed ? Typography.caption : Typography.panelSupporting)
                            .foregroundStyle(entry.outcome == .failed ? Surface.error : Surface.textSecondary)
                            .fixedSize()
                    }
                    if let reason = entry.detailReason {
                        Text(verbatim: reason)
                            .font(Typography.panelSupporting)
                            .foregroundStyle(Surface.textSecondary)
                            .textSelection(.enabled)
                    }
                    if let request = entry.retryRequest {
                        Button(String(localized: "messageRetryItem", defaultValue: "重试此素材")) {
                            showingMessages = false
                            NotificationCenter.default.post(
                                name: .pendingWebImageImport,
                                object: WebImageImportBatch(requests: [request])
                            )
                        }
                        .sheetSecondaryActionStyle()
                        .disabled(state.progress != nil || state.duplicateCheck != nil)
                        .accessibilityIdentifier("importMessageRetry")
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.top, Spacing.xsPlus)
    }

    func importMessageSummary(_ report: ImportReport) -> String {
        var parts: [String] = []
        if report.importedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "messageImportedMaterials", defaultValue: "已导入 %lld 项"), report.importedCount))
        }
        if report.failedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "messageFailedMaterials", defaultValue: "%lld 项失败"), report.failedCount))
        }
        if report.skippedCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "messageSkippedMaterials", defaultValue: "跳过 %lld 项"), report.skippedCount))
        }
        if report.cancelledCount > 0 {
            parts.append(String.localizedStringWithFormat(String(localized: "messageCancelledMaterials", defaultValue: "取消 %lld 项"), report.cancelledCount))
        }
        return parts.isEmpty ? String(localized: "messageEmptyImportResult", defaultValue: "没有素材需要导入") : parts.joined(separator: " · ")
    }

}

private struct BatchFeedbackFiles: View {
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

private struct FeedbackFilename: View {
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

private extension ImportReport.Outcome {
    var statusLabel: String {
        switch self {
        case .imported: Copy.importInboxImported
        case .skipped: Copy.importInboxSkipped
        case .cancelled: Copy.importInboxCancelled
        case .failed: Copy.importInboxFailed
        }
    }
}

private struct FeedbackDisclosureStyle: DisclosureGroupStyle {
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
            .accessibilityValue(Text(configuration.isExpanded ? Copy.a11ySectionExpanded : Copy.a11ySectionCollapsed))
            if configuration.isExpanded { configuration.content }
        }
    }
}

/// Fit short histories to their contents and scroll longer file lists.
private struct MessageScroll<Content: View>: View {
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
private struct MessageEscapeHandler: NSViewRepresentable {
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
