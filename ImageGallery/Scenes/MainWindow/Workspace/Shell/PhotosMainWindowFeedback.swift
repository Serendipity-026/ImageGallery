//
//  PhotosMainWindowFeedback.swift
//  ImageGallery
//
//  Status banners, the message center popover, and the import report summary
//  displayed by the main window toolbar and popover.
//

import SwiftUI

/// One-line summary of an import report shared by the message center and toolbar.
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

/// Persistent storage failure or the current transient toast for the status slot.
struct PhotosStatusFeedbackView: View {
    let model: ContentViewModel
    let reduceMotion: Bool
    let onToastDismiss: (UUID) -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    @ViewBuilder
    var body: some View {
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
}

/// Import progress banner mounted above the page while an import runs.
struct PhotosImportSessionFeedbackView: View {
    let model: ContentViewModel
    let reduceMotion: Bool

    @ViewBuilder
    var body: some View {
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
}

/// Export progress banner mounted above the page while an export runs.
struct PhotosExportFeedbackView: View {
    let model: ContentViewModel
    let reduceMotion: Bool

    @ViewBuilder
    var body: some View {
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
}

/// Popover listing current status and recent import history.
struct PhotosMessagesCenter: View {
    let model: ContentViewModel
    @Binding var showingMessages: Bool
    let reduceMotion: Bool
    let overlayPreferences: OverlayPreferences
    let onToastDismiss: (UUID) -> Void
    let onRetryStorage: () -> Void
    let onDismissStorageError: () -> Void

    @FocusState private var isMessagesFocused: Bool

    var body: some View {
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
                        PhotosImportSessionFeedbackView(model: model, reduceMotion: reduceMotion)
                        PhotosExportFeedbackView(model: model, reduceMotion: reduceMotion)
                        PhotosStatusFeedbackView(
                            model: model,
                            reduceMotion: reduceMotion,
                            onToastDismiss: onToastDismiss,
                            onRetryStorage: onRetryStorage,
                            onDismissStorageError: onDismissStorageError
                        )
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
        let type: ToastType = report.failedCount > 0
            ? (report.importedCount > 0 ? .warning : .error)
            : (report.importedCount > 0 ? .success : .info)
        let summary = importMessageSummary(report)
        let heading = MessageHeading(type: type, isHistory: true) {
            Text(summary)
                .help(report.failedCount > 0
                    ? String.localizedStringWithFormat(String(localized: "messageFailureDetails", defaultValue: "查看失败详情（%lld）"), report.failedCount)
                    : Copy.Library.importInboxDetails)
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
}
