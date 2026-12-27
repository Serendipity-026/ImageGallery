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
    let onFileInfoChanged: (PlaybackFileInfo?) -> Void
    let onButtonFocusChanged: ((() -> Void)?) -> Void

    @FocusState private var focusedButton: PlaybackButton?
    @State private var session = MediaPlaybackSession()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var retryID = 0
    @State private var externalOpenError: String?

    private var isWaiting: Bool {
        session.phase == .loading || (session.phase == .ready && session.isWaitingForPlayback)
    }

    private var progress: some View {
        ProgressView()
            .controlSize(.regular)
            .accessibilityLabel(Text(session.phase == .loading
                ? Copy.a11yGridLoading
                : String(localized: "mediaPlaybackBuffering", defaultValue: "正在缓冲…")))
            .accessibilityIdentifier("mediaPlaybackLoading")
            .allowsHitTesting(false)
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                if isVideo {
                    MediaPlayerLayerView(player: session.player)
                        .accessibilityLabel(Text(title))
                } else if session.phase != .failed {
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "waveform")
                            .font(Typography.audioWaveformIcon)
                            .foregroundStyle(Surface.textSecondary)
                            .opacity(isWaiting ? 0 : 1)
                            .overlay { if isWaiting { progress } }
                        Text(verbatim: title)
                            .font(Typography.headline)
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .multilineTextAlignment(.center)
                            .help(title)
                    }
                    .padding(Spacing.lg)
                }
                if isVideo && isWaiting {
                    progress
                } else if session.phase == .failed {
                    failureView
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(
                session.phase == .failed
                    ? Animations.resolved(Animations.transientPresentation, reduceMotion: reduceMotion) : nil,
                value: session.phase == .failed
            )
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
        .onChange(of: session.phase == .ready ? session.fileInfo : nil, initial: true) { _, info in
            onFileInfoChanged(info)
        }
        .onChange(of: focusedButton) { _, focus in
            switch focus {
            case .mute: onButtonFocusChanged { session.toggleMute() }
            case .playback: onButtonFocusChanged { if session.phase == .ready { session.togglePlayback() } }
            case .retry: onButtonFocusChanged { retry() }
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

    private func retry() {
        guard session.beginRetry() else { return }
        focusedButton = nil
        onButtonFocusChanged(nil)
        retryID += 1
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
                Button(String(localized: "mediaPlaybackRetry", defaultValue: "重试")) { retry() }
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
            onButtonFocusChanged { retry() }
        }
    }

    private func openExternally() {
        if case .failure = ExternalMediaOpener().openFile(at: url) {
            externalOpenError = GalleryError.externalMediaOpenFailed(filename: title).userMessage
        }
    }
}
