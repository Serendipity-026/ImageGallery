//
//  PhotosMainWindowView+Feedback.swift
//  ImageGallery
//

import SwiftUI

extension PhotosMainWindowView {
    @ViewBuilder
    var statusFeedback: some View {
        VStack(spacing: Spacing.sm) {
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
                    action: toast.action
                )
                .id(toast.id)
                .transition(MotionTransitions.topStatus)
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
            if mode.contentMode == .library {
                if let progress = model.importVM.importProgress {
                    ImportProgressBanner(
                        progress: progress,
                        onCancel: { model.importVM.cancelImport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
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
        // The `Group` is load-bearing: modifiers cannot be chained onto a bare
        // `if` statement inside a ViewBuilder — `.animation` attached to one has
        // no contextual type and fails to compile.
        Group {
            if mode.contentMode == .library {
                if let progress = model.grid.exportProgress {
                    ExportProgressBanner(
                        progress: progress,
                        onCancel: { model.grid.cancelExport() }
                    )
                    .transition(MotionTransitions.bottomStatus)
                }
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
            || (mode.contentMode == .library && (model.importVM.importProgress != nil || model.grid.exportProgress != nil))
        return VStack(alignment: .leading, spacing: Spacing.md) {
            HStack {
                Text(String(localized: "messageCenterTitle", defaultValue: "消息")).font(Typography.panelHeading)
                Spacer()
                InspectorCloseButton(
                    label: String(localized: "messageClose", defaultValue: "关闭消息"),
                    identifier: "messageCenterClose", action: { showingMessages = false }
                )
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    if hasCurrentStatus {
                        Text(String(localized: "messageCurrentStatus", defaultValue: "当前状态"))
                            .font(Typography.panelGroupTitle)
                            .foregroundStyle(Surface.textSecondary)
                            .accessibilityAddTraits(.isHeader)
                        statusFeedback
                        importSessionFeedback
                        exportFeedback
                    }
                    HStack {
                        Text(String(localized: "messageImportHistory", defaultValue: "导入历史"))
                            .font(Typography.panelGroupTitle)
                            .foregroundStyle(Surface.textSecondary)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button(String(localized: "messageClearHistory", defaultValue: "清除历史")) { state.reports.removeAll(); state.unreadReportIDs.removeAll() }
                            .buttonStyle(FormActionButtonStyle(emphasis: .secondary))
                            .disabled(state.reports.isEmpty)
                            .help(String(localized: "messageClearHistoryHelp", defaultValue: "清除导入历史，不影响当前操作"))
                    }
                    if state.reports.isEmpty {
                        FeedbackPlaceholder(title: String(localized: "messageHistoryEmpty", defaultValue: "暂无历史消息"),
                                            symbol: "tray")
                            .frame(maxWidth: .infinity, minHeight: 70)
                    } else {
                        LazyVStack(alignment: .leading, spacing: Spacing.md) {
                            ForEach(state.reports) { report in
                                VStack(alignment: .leading, spacing: Spacing.xsPlus) {
                                    HStack {
                                        Text(importMessageSummary(report))
                                            .accessibilityIdentifier("importMessageSummary")
                                        Spacer()
                                        Button {
                                            state.reports.removeAll { $0.id == report.id }
                                            state.unreadReportIDs.remove(report.id)
                                        } label: {
                                            Image(systemName: IconNames.xmark)
                                                .frame(width: LayoutMetrics.compactControlHeight, height: LayoutMetrics.compactControlHeight)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(InspectorButtonStyle(shape: Circle()))
                                        .help(String(localized: "messageRemove", defaultValue: "清除此消息"))
                                        .accessibilityLabel(String(localized: "messageRemove", defaultValue: "清除此消息"))
                                    }
                                    Text(report.finishedAt, format: .dateTime.year().month().day().hour().minute())
                                        .font(Typography.caption).foregroundStyle(Surface.textSecondary)
                                    if report.failedCount > 0 {
                                        DisclosureGroup(String.localizedStringWithFormat(String(localized: "messageFailureDetails", defaultValue: "查看失败详情（%lld）"), report.failedCount)) {
                                            VStack(alignment: .leading, spacing: Spacing.sm) {
                                                ForEach(report.entries.filter { $0.outcome == .failed }) { entry in
                                                    VStack(alignment: .leading, spacing: Spacing.xs) {
                                                        Text(entry.filename).font(Typography.caption.weight(.medium)).textSelection(.enabled)
                                                        Text(entry.reason ?? String(localized: "messageImportFailed", defaultValue: "导入失败")).font(Typography.caption).foregroundStyle(Surface.textSecondary).textSelection(.enabled)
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
                                                if state.progress != nil || state.duplicateCheck != nil {
                                                    Text(String(localized: "importRetryBusy", defaultValue: "请先完成或取消当前导入，再重试失败的素材。"))
                                                        .font(Typography.caption)
                                                        .foregroundStyle(Surface.textSecondary)
                                                }
                                            }.padding(.top, Spacing.xsPlus)
                                        }
                                        .disclosureGroupStyle(ImportFailureDisclosureStyle())
                                    }
                                }
                                if report.id != state.reports.last?.id {
                                    Divider()
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion),
                           value: hasCurrentStatus)
            }
            // The popover measures collapsed rows at presentation. Reserve
            // room for the first failed filename, reason and recovery action.
            .frame(minHeight: (state.reports.first?.failedCount ?? 0) > 0 ? 248 : nil, maxHeight: 360)
        }
        .padding(Spacing.lg).frame(width: 360)
        .background(overlayPreferences.rendering == .material ? Color.clear : Surface.chrome)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("messageCenterSurface")
        .focusable()
        .focused($isMessagesFocused)
        .onExitCommand { showingMessages = false }
        .onAppear { state.unreadReportIDs.removeAll(); isMessagesFocused = true }
        .onChange(of: state.reports.first?.id) { _, _ in
            if showingMessages { state.unreadReportIDs.removeAll() }
        }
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

private struct ImportFailureDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button {
                configuration.isExpanded.toggle()
            } label: {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: configuration.isExpanded ? "chevron.down" : "chevron.right")
                        .font(Typography.caption)
                        .accessibilityHidden(true)
                    configuration.label
                    Spacer(minLength: 0)
                }
                .frame(minHeight: LayoutMetrics.compactControlHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("importFailureDetails")
            .accessibilityValue(Text(configuration.isExpanded ? Copy.a11ySectionExpanded : Copy.a11ySectionCollapsed))
            if configuration.isExpanded { configuration.content }
        }
    }
}
