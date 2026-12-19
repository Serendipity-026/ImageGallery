import AppKit
import AVFoundation
import Combine
import SwiftUI

/// One viewer-owned player per selected item. SwiftUI owns its lifetime; the
/// AppKit bridge only hosts the video layer and never creates a second player.
struct MediaPlaybackCanvas: View {
    let url: URL
    let title: String
    let isVideo: Bool
    let toggleRequest: Int
    let bottomInset: CGFloat
    let onButtonFocusChanged: ((() -> Void)?) -> Void

    @FocusState private var focusedButton: PlaybackButton?
    @State private var session = MediaPlaybackSession()
    @State private var retryID = 0
    @State private var externalOpenError: String?

    var body: some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                if isVideo {
                    MediaPlayerLayerView(player: session.player)
                        .accessibilityLabel(Text(title))
                } else {
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "waveform")
                            .font(Typography.audioWaveformIcon)
                            .foregroundStyle(Surface.textSecondary)
                        Text(verbatim: title)
                            .font(Typography.headline)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .multilineTextAlignment(.center)
                            .help(title)
                    }
                    .padding(Spacing.lg)
                }
                if session.phase == .loading || (session.phase == .ready && session.isWaitingForPlayback) {
                    ProgressView()
                        .controlSize(.regular)
                        .accessibilityLabel(Text(session.phase == .loading
                            ? Copy.a11yGridLoading
                            : String(localized: "mediaPlaybackBuffering", defaultValue: "正在缓冲…")))
                        .accessibilityIdentifier("mediaPlaybackLoading")
                } else if session.phase == .failed {
                    failureView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            MediaPlaybackControls(session: session, focusedButton: $focusedButton)
        }
        .padding(.horizontal, PhotosChromeRhythm.horizontalInset)
        .padding(.top, Spacing.lg)
        .padding(.bottom, bottomInset)
        .task(id: retryID) {
            externalOpenError = nil
            await session.loadAndMonitor(url: url)
        }
        .onDisappear { session.stop(); onButtonFocusChanged(nil) }
        .onChange(of: focusedButton) { _, focus in
            switch focus {
            case .mute: onButtonFocusChanged { session.toggleMute() }
            case .playback: onButtonFocusChanged { if session.phase == .ready { session.togglePlayback() } }
            case .retry: onButtonFocusChanged { if session.phase == .failed { retryID += 1 } }
            case .external: onButtonFocusChanged { if session.phase == .failed { openExternally() } }
            case nil: onButtonFocusChanged(nil)
            }
        }
        .onChange(of: toggleRequest) { _, _ in
            if session.phase == .ready { session.togglePlayback() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)
            .receive(on: RunLoop.main)) { notification in
            session.handleFailure(notification.object)
        }
        .modifier(PlaybackFailureTestHook(player: session.player))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mediaPlaybackCanvas")
    }

    private var failureView: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: IconNames.exclamationmarkTriangleFill)
                .foregroundStyle(InkPalette.errorInk)
                .font(Typography.title3)
            Text(externalOpenError ?? String(localized: "mediaPlaybackFailed", defaultValue: "无法播放此媒体文件"))
                .multilineTextAlignment(.center)
                .font(Typography.body)
            AppDialogActions {
                Button(String(localized: "mediaPlaybackRetry", defaultValue: "重试")) { retryID += 1 }
                    .sheetPrimaryActionStyle()
                    .focused($focusedButton, equals: .retry)
                Button(Copy.openInDefaultApp, action: openExternally)
                    .sheetSecondaryActionStyle()
                    .focused($focusedButton, equals: .external)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: FeedbackPresentationMetrics.maximumWidth)
        .feedbackSurface(tone: .critical)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mediaPlaybackError")
        .task {
            await Task.yield()
            guard !Task.isCancelled, NSApp.isFullKeyboardAccessEnabled,
                  !MainWindowKeyboardFocusPolicy.isTextInputActive else { return }
            focusedButton = .retry
            // Initial focus may already be installed when SwiftUI begins
            // observing this failure view, before the first Tab transition.
            onButtonFocusChanged { if session.phase == .failed { retryID += 1 } }
        }
    }

    private func openExternally() {
        if case .failure = ExternalMediaOpener().openFile(at: url) {
            externalOpenError = GalleryError.externalMediaOpenFailed(filename: title).userMessage
        }
    }
}
